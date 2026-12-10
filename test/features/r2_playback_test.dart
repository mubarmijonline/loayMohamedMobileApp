// The native player plays a lesson from a signed R2 link when the server
// offers one (backend milestone 75), never sends the Bearer token to R2, swaps
// to a fresh link before the hour is up at the same place, and falls back to
// our own proxy, marked `?proxy=1&why=`, when R2 errors.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/security/screen_guard.dart';
import 'package:loay_mohamed_elearning/features/_shared/models.dart';
import 'package:loay_mohamed_elearning/features/content_player/r2_playback.dart';
import 'package:loay_mohamed_elearning/features/content_player/secure_native_player.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

const _origin = 'https://example.test';
const _proxy = '$_origin/api/v1/student/content/c1/drive-stream';

class _Player {
  _Player(this.uri, this.headers);
  final String uri;
  final Map<String, String> headers;
  final events = StreamController<VideoEvent>.broadcast();
  Duration position = Duration.zero;
  bool playing = false;
}

/// Records every player the widget opens, and lets a test fail one.
class _FakePlatform extends VideoPlayerPlatform {
  final players = <int, _Player>{};
  final Set<String> refuse = {};

  @override
  Future<void> init() async {}

  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async {
    final id = players.length + 1;
    final p = _Player(
      options.dataSource.uri ?? '',
      options.dataSource.httpHeaders,
    );
    players[id] = p;
    // After the controller has subscribed, as a real platform would.
    Timer(const Duration(milliseconds: 10), () {
      if (refuse.any(p.uri.startsWith)) {
        p.events.addError(
          PlatformException(code: 'VideoError', message: 'HTTP 403'),
        );
      } else {
        p.events.add(
          VideoEvent(
            eventType: VideoEventType.initialized,
            duration: const Duration(minutes: 90),
            size: const Size(1280, 720),
          ),
        );
      }
    });
    return id;
  }

  @override
  Stream<VideoEvent> videoEventsFor(int playerId) =>
      players[playerId]!.events.stream;

  @override
  Future<void> dispose(int playerId) async {}
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> play(int playerId) async => players[playerId]!.playing = true;
  @override
  Future<void> pause(int playerId) async => players[playerId]!.playing = false;
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      players[playerId]!.position = position;
  @override
  Future<Duration> getPosition(int playerId) async =>
      players[playerId]!.position;
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
}

ContentEmbed _embed() => const ContentEmbed(
      embedUrl: '',
      provider: VideoProvider.drive,
      streamUrl: _proxy,
      apiOrigin: _origin,
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late _FakePlatform platform;

  setUp(() {
    platform = _FakePlatform();
    VideoPlayerPlatform.instance = platform;
    final messenger =
        TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
    for (final name in [
      'app/playback_security',
      'app/playback_security/events',
    ]) {
      messenger.setMockMethodCallHandler(
        MethodChannel(name),
        (_) async => null,
      );
    }
  });

  Future<void> pumpPlayer(
    WidgetTester tester,
    Future<VideoLink?> Function() linkSource, {
    int startAt = 0,
  }) async {
    await tester.pumpWidget(
      MaterialApp(
        home: SecureNativePlayer(
          embed: _embed(),
          watermark: 'Student',
          authHeader: 'Bearer secret',
          screenGuard: ScreenGuard(),
          startAtSeconds: startAt,
          linkSource: linkSource,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 6; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  test('the rules: refresh before expiry, fallback keeps the proxy query', () {
    final exp = DateTime(2026, 12, 10, 12);
    expect(
      R2Playback.needsRefresh(exp, DateTime(2026, 12, 10, 11, 50)),
      isFalse,
    );
    expect(
      R2Playback.needsRefresh(exp, DateTime(2026, 12, 10, 11, 57)),
      isTrue,
    );
    final u =
        R2Playback.proxyFallback(Uri.parse('$_proxy?quality=phone'), 'stall');
    expect(
      u.queryParameters,
      {'quality': 'phone', 'proxy': '1', 'why': 'stall'},
    );
    expect(u.path, '/api/v1/student/content/c1/drive-stream');
  });

  test('a link is used only when it is a real URL with a lifetime', () {
    final now = DateTime(2026, 12, 10, 12);
    final l = VideoLink.fromJson(
      {'url': 'https://r2.test/a.mp4?X-Amz-Signature=x', 'expires_in': 3600},
      now: now,
    )!;
    expect(l.expiresAt, now.add(const Duration(hours: 1)));
    expect(VideoLink.fromJson({'url': null, 'expires_in': 0}), isNull);
    expect(
      VideoLink.fromJson({'url': '/relative', 'expires_in': 3600}),
      isNull,
    );
    expect(
      VideoLink.fromJson({'url': 'https://r2.test/a.mp4', 'expires_in': 0}),
      isNull,
    );
  });

  testWidgets('plays R2 without the token; no link plays the proxy with it',
      (tester) async {
    await pumpPlayer(
      tester,
      () async => VideoLink(
        url: 'https://r2.test/a.mp4?sig=1',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      ),
    );
    await settle(tester);
    expect(platform.players[1]!.uri, 'https://r2.test/a.mp4?sig=1');
    expect(
      platform.players[1]!.headers,
      isEmpty,
      reason: 'the Bearer token never goes to R2',
    );
    expect(platform.players[1]!.playing, isTrue);
    await tester.pumpWidget(const SizedBox());

    platform = _FakePlatform();
    VideoPlayerPlatform.instance = platform;
    await pumpPlayer(tester, () async => null);
    await settle(tester);
    expect(platform.players[1]!.uri, _proxy);
    expect(platform.players[1]!.headers['Authorization'], 'Bearer secret');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'R2 refusing at start falls back to the proxy, counted, at the resume point',
      (tester) async {
    platform.refuse.add('https://r2.test/');
    await pumpPlayer(
      tester,
      () async => VideoLink(
        url: 'https://r2.test/a.mp4?sig=1',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      ),
      startAt: 120,
    );
    await settle(tester);
    final last = platform.players[platform.players.length]!;
    final u = Uri.parse(last.uri);
    expect(u.path, '/api/v1/student/content/c1/drive-stream');
    expect(u.queryParameters['proxy'], '1');
    expect(u.queryParameters['why'], 'e_init');
    expect(last.headers['Authorization'], 'Bearer secret');
    expect(last.position, const Duration(seconds: 120));
    expect(last.playing, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'a link near its expiry is swapped for a fresh one at the same place',
      (tester) async {
    var asked = 0;
    await pumpPlayer(tester, () async {
      asked++;
      return VideoLink(
        url: 'https://r2.test/a.mp4?sig=$asked',
        // The first link is already inside the refresh margin.
        expiresAt: DateTime.now().add(
          asked == 1 ? const Duration(minutes: 1) : const Duration(hours: 1),
        ),
      );
    });
    await settle(tester);
    platform.players[1]!.position = const Duration(minutes: 42);
    await tester.pump(const Duration(milliseconds: 600));
    await settle(tester);
    expect(asked, 2);
    final fresh = platform.players[2]!;
    expect(fresh.uri, 'https://r2.test/a.mp4?sig=2');
    expect(fresh.headers, isEmpty);
    expect(fresh.position, const Duration(minutes: 42));
    expect(fresh.playing, isTrue);
    expect(
      platform.players[1]!.playing,
      isFalse,
      reason: 'the old player stops',
    );
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'an error mid-lesson on R2 falls back to the proxy at the same place',
      (tester) async {
    await pumpPlayer(
      tester,
      () async => VideoLink(
        url: 'https://r2.test/a.mp4?sig=1',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      ),
    );
    await settle(tester);
    platform.players[1]!.position = const Duration(minutes: 10);
    await tester.pump(const Duration(milliseconds: 600));
    platform.players[1]!.events
        .addError(PlatformException(code: 'VideoError', message: 'HTTP 403'));
    await settle(tester);
    final last = platform.players[2]!;
    expect(Uri.parse(last.uri).queryParameters['why'], 'error');
    expect(last.headers['Authorization'], 'Bearer secret');
    expect(last.position, const Duration(minutes: 10));
    expect(find.text('Try again'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'an error mid-lesson on the proxy shows the error view, not a black screen',
      (tester) async {
    var errors = 0;
    await tester.pumpWidget(
      MaterialApp(
        home: SecureNativePlayer(
          embed: _embed(),
          watermark: 'Student',
          authHeader: 'Bearer secret',
          screenGuard: ScreenGuard(),
          linkSource: () async => null,
          onError: () => errors++,
        ),
      ),
    );
    await settle(tester);
    expect(find.text('This video could not be played.'), findsNothing);
    platform.players[1]!.events
        .addError(PlatformException(code: 'VideoError', message: 'HTTP 502'));
    await settle(tester);
    expect(find.text('This video could not be played.'), findsOneWidget);
    expect(errors, 1);
    expect(
      platform.players.length,
      1,
      reason: 'no R2 link, nothing to fall back from',
    );
    await tester.pumpWidget(const SizedBox());
  });
}
