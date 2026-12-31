// The native player plays a lesson from a signed R2 link when the server
// offers one (backend milestone 75), never sends the Bearer token to R2, swaps
// to a fresh link before the hour is up at the same place, and falls back to
// our own proxy, marked `?proxy=1&why=`, only after R2 fails three times
// (owner, 2026-12-17: the proxy costs money).
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/security/screen_guard.dart';
import 'package:loay_mohamed_elearning/features/_shared/models.dart';
import 'package:loay_mohamed_elearning/features/content_player/content_player_screen.dart';
import 'package:loay_mohamed_elearning/features/content_player/line_watch.dart';
import 'package:loay_mohamed_elearning/features/content_player/player_seek.dart';
import 'package:loay_mohamed_elearning/features/content_player/qr_clip_player_screen.dart';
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
  double speed = 1;

  void opens() => events.add(
        VideoEvent(
          eventType: VideoEventType.initialized,
          duration: const Duration(minutes: 90),
          size: const Size(1280, 720),
        ),
      );
}

/// Records every player the widget opens, and lets a test fail one.
class _FakePlatform extends VideoPlayerPlatform {
  final players = <int, _Player>{};
  final Set<String> refuse = {};

  /// Videos that have not opened yet; a test opens them with [_Player.opens].
  final Set<String> slow = {};

  /// Videos this phone cannot decode: ExoPlayer's own words for it.
  final Set<String> tooBig = {};
  static const decoderError =
      'Video player had error androidx.media3.exoplayer.ExoPlaybackException: '
      'MediaCodecVideoRenderer error, index=0, format=Format(1, null, null, '
      'video/avc, avc1.640033, 1500000, null, [2736, 1824, 25.0, null], '
      '[-1, -1]), format_supported=NO_EXCEEDS_CAPABILITIES';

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
      if (tooBig.any(p.uri.startsWith)) {
        p.events.addError(
          PlatformException(code: 'VideoError', message: decoderError),
        );
      } else if (refuse.any(p.uri.startsWith)) {
        p.events.addError(
          PlatformException(code: 'VideoError', message: 'HTTP 403'),
        );
      } else if (!slow.any(p.uri.startsWith)) {
        p.opens();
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
  Future<void> setPlaybackSpeed(int playerId, double speed) async =>
      players[playerId]!.speed = speed;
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
    double speed = 1,
    PlayerCover? cover,
    PlayerHandle? handle,
    Future<VideoLink?> Function()? phoneLinkSource,
    bool phoneCopy = false,
    VoidCallback? onPhoneCopy,
    Future<VideoLink?> Function()? lightLinkSource,
    bool lightCopy = false,
    ValueChanged<bool>? onWeakLine,
    Future<String?> Function()? freshAuth,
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
          phoneLinkSource: phoneLinkSource,
          phoneCopy: phoneCopy,
          onPhoneCopy: onPhoneCopy,
          lightLinkSource: lightLinkSource,
          lightCopy: lightCopy,
          onWeakLine: onWeakLine,
          freshAuth: freshAuth,
          initialSpeed: speed,
          cover: cover,
          handle: handle,
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 20; i++) {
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
      'an error mid-lesson on R2 gets a fresh R2 link at the same place, not the proxy',
      (tester) async {
    // Owner, 2026-12-17: our own server costs money; one error is not R2 failing.
    var asked = 0;
    await pumpPlayer(tester, () async {
      asked++;
      return VideoLink(
        url: 'https://r2.test/a.mp4?sig=$asked',
        expiresAt: DateTime.now().add(const Duration(hours: 1)),
      );
    });
    await settle(tester);
    platform.players[1]!.position = const Duration(minutes: 10);
    await tester.pump(const Duration(milliseconds: 600));
    // Android first waits for data, and says it is not playing.
    platform.players[1]!.events
      ..add(VideoEvent(eventType: VideoEventType.bufferingStart))
      ..add(
        VideoEvent(
          eventType: VideoEventType.isPlayingStateUpdate,
          isPlaying: false,
        ),
      );
    await tester.pump(const Duration(milliseconds: 600));
    platform.players[1]!.events
        .addError(PlatformException(code: 'VideoError', message: 'HTTP 403'));
    await settle(tester);
    final last = platform.players[2]!;
    expect(last.uri, 'https://r2.test/a.mp4?sig=2');
    expect(last.headers, isEmpty);
    expect(last.position, const Duration(minutes: 10));
    expect(last.playing, isTrue, reason: 'the student never paused it');
    expect(find.text('Try again'), findsNothing);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets(
      'R2 failing three times falls back to the proxy at the same place, named after the first failure',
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
    platform.refuse.add('https://r2.test/');
    platform.players[1]!.events
        .addError(PlatformException(code: 'VideoError', message: 'HTTP 403'));
    await settle(tester);
    final last = platform.players[platform.players.length]!;
    final u = Uri.parse(last.uri);
    expect(u.queryParameters['proxy'], '1');
    expect(u.queryParameters['why'], 'error');
    expect(last.headers['Authorization'], 'Bearer secret');
    expect(last.position, const Duration(minutes: 10));
    expect(
      platform.players.values
          .where((p) => p.uri.startsWith('https://r2.test/'))
          .length,
      3,
      reason: 'the first link and two fresh ones before the proxy',
    );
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

  // 2026-12-30: 14 students' phones could not decode a full-size recording.
  // The app took that for a failed R2 link and asked our server for the same
  // file, which could not open either.
  group('a phone that cannot decode the full size', () {
    VideoLink link(String url) => VideoLink(
          url: url,
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        );

    test('is told from a link or a line that failed', () {
      final decoder = PlatformException(
        code: 'VideoError',
        message: _FakePlatform.decoderError,
      );
      const source =
          'Video player had error androidx.media3.exoplayer.ExoPlaybackException: '
          'Source error';
      const busy =
          'MediaCodecVideoRenderer error, index=0, format_supported=YES';
      expect(R2Playback.cannotDecode(decoder), isTrue);
      expect(R2Playback.neverDecodes(decoder), isTrue);
      expect(R2Playback.cannotDecode(busy), isTrue);
      expect(R2Playback.neverDecodes(busy), isFalse);
      expect(R2Playback.cannotDecode(source), isFalse);
      expect(R2Playback.cannotDecode(null), isFalse);
    });

    testWidgets('gets the phone copy from R2, and is remembered',
        (tester) async {
      platform.tooBig.add('https://r2.test/full.mp4');
      var remembered = 0;
      await pumpPlayer(
        tester,
        () async => link('https://r2.test/full.mp4?sig=1'),
        phoneLinkSource: () async => link('https://r2.test/phone.mp4?sig=1'),
        onPhoneCopy: () => remembered++,
        startAt: 120,
      );
      await settle(tester);
      expect(
        platform.players.values.map((p) => p.uri),
        ['https://r2.test/full.mp4?sig=1', 'https://r2.test/phone.mp4?sig=1'],
        reason: 'straight to the copy, our server is never asked',
      );
      expect(platform.players[2]!.position, const Duration(seconds: 120));
      expect(platform.players[2]!.playing, isTrue);
      expect(platform.players[2]!.headers, isEmpty);
      expect(remembered, 1);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('starts on the copy the next time', (tester) async {
      await pumpPlayer(
        tester,
        () async => link('https://r2.test/full.mp4?sig=1'),
        phoneLinkSource: () async => link('https://r2.test/phone.mp4?sig=1'),
        phoneCopy: true,
      );
      await settle(tester);
      expect(platform.players.length, 1);
      expect(platform.players[1]!.uri, 'https://r2.test/phone.mp4?sig=1');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('that stops mid-lesson carries on at the same place',
        (tester) async {
      var remembered = 0;
      await pumpPlayer(
        tester,
        () async => link('https://r2.test/full.mp4?sig=1'),
        phoneLinkSource: () async => link('https://r2.test/phone.mp4?sig=1'),
        onPhoneCopy: () => remembered++,
      );
      await settle(tester);
      platform.players[1]!.position = const Duration(minutes: 10);
      await tester.pump(const Duration(milliseconds: 600));
      platform.players[1]!.events.addError(
        PlatformException(
          code: 'VideoError',
          message: 'MediaCodecVideoRenderer error, format_supported=YES',
        ),
      );
      await settle(tester);
      expect(platform.players[2]!.uri, 'https://r2.test/phone.mp4?sig=1');
      expect(platform.players[2]!.position, const Duration(minutes: 10));
      expect(remembered, 0, reason: 'the decoder may only have been busy');
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('is told to wait while its copy is being made', (tester) async {
      platform.tooBig.add('https://r2.test/full.mp4');
      platform.refuse.add(_proxy); // 503 until the copy is there
      await pumpPlayer(
        tester,
        () async => link('https://r2.test/full.mp4?sig=1'),
        phoneLinkSource: () async => null,
      );
      await settle(tester);
      final last = Uri.parse(platform.players[2]!.uri);
      expect(last.queryParameters, {'quality': 'phone'});
      expect(platform.players.length, 2);
      expect(find.textContaining('prepared for your phone'), findsOneWidget);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('gets the copy from our server when R2 is off', (tester) async {
      platform.tooBig.add(_proxy);
      await pumpPlayer(
        tester,
        () async => null,
        phoneLinkSource: () async => link('https://r2.test/phone.mp4?sig=1'),
      );
      await settle(tester);
      expect(platform.players[2]!.uri, 'https://r2.test/phone.mp4?sig=1');
      await tester.pumpWidget(const SizedBox());
    });
  });

  // Owner, 2026-12-31: quality "depending on whether they can support it or
  // not, like their connection is stable or not". When is line_watch_test.dart;
  // this is what the player then does.
  for (final android in [true, false]) {
    group('a line that cannot keep up (${android ? 'Android' : 'iPhone'})', () {
      VideoLink link(String url) => VideoLink(
            url: url,
            expiresAt: DateTime.now().add(const Duration(hours: 1)),
          );
      var now = DateTime.now();
      setUp(() => LineWatch.clock = () => now);
      tearDown(() => LineWatch.clock = DateTime.now);

      /// [seconds] on this player: playing on, or standing still. It says it
      /// buffers when it stands still, or when a test wants it to.
      Future<void> pass(
        WidgetTester tester,
        _Player p,
        int seconds, {
        bool frozen = false,
        bool? buffers,
      }) async {
        p.events.add(
          VideoEvent(
            eventType: buffers ?? frozen
                ? VideoEventType.bufferingStart
                : VideoEventType.bufferingEnd,
          ),
        );
        if (android) {
          p.events.add(
            VideoEvent(
              eventType: VideoEventType.isPlayingStateUpdate,
              isPlaying: p.playing && !frozen,
            ),
          );
        }
        for (var i = 0; i < seconds * 10; i++) {
          now = now.add(const Duration(milliseconds: 100));
          if (!frozen) p.position += const Duration(milliseconds: 100);
          await tester.pump(const Duration(milliseconds: 100));
        }
      }

      List<String> opened() => [
            for (final p in platform.players.values)
              Uri.parse(p.uri).pathSegments.last,
          ];

      testWidgets(
          'goes on with the light copy at the same place and speed, and is '
          'remembered', (tester) async {
        final weak = <bool>[];
        await pumpPlayer(
          tester,
          () async => link('https://r2.test/full.mp4?sig=1'),
          phoneLinkSource: () async => link('https://r2.test/phone.mp4?sig=1'),
          lightLinkSource: () async => link('https://r2.test/light.mp4?sig=1'),
          onWeakLine: weak.add,
          startAt: 120,
          speed: 1.5,
        );
        await settle(tester);
        final full = platform.players[1]!;
        await pass(tester, full, 5);
        await pass(tester, full, 4, frozen: true);
        expect(opened(), ['full.mp4'], reason: 'once can happen to any line');
        await pass(tester, full, 20);
        final place = full.position;
        await pass(tester, full, 5, frozen: true);
        expect(opened(), ['full.mp4', 'light.mp4']);
        final light = platform.players[2]!;
        expect(light.position, place);
        expect(light.speed, 1.5);
        expect(light.playing, isTrue);
        expect(light.headers, isEmpty);
        expect(
          full.events.hasListener,
          isFalse,
          reason: 'let go: it would take half of the line',
        );
        expect(weak, [true]);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets(
          'only a picture that stands still with nothing arriving gets a fresh '
          'link', (tester) async {
        await pumpPlayer(
          tester,
          () async => link('https://r2.test/full.mp4?sig=1'),
        );
        await settle(tester);
        final p = platform.players[1]!;
        // An iPhone may say it buffers while it plays on.
        await pass(tester, p, 40, buffers: true);
        expect(platform.players.length, 1);
        // A slow line: a second player would take half of what still comes.
        for (var s = 0; s < 40; s++) {
          p.events.add(
            VideoEvent(
              eventType: VideoEventType.bufferingUpdate,
              buffered: [
                DurationRange(
                  Duration.zero,
                  p.position + Duration(milliseconds: 10 * s),
                ),
              ],
            ),
          );
          await pass(tester, p, 1, frozen: true);
        }
        expect(platform.players.length, 1);
        await pass(tester, p, 27, frozen: true);
        expect(opened(), ['full.mp4', 'full.mp4']);
        expect(platform.players[2]!.position, p.position);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('gets the full size back as soon as it is good again',
          (tester) async {
        final weak = <bool>[];
        await pumpPlayer(
          tester,
          () async => link('https://r2.test/full.mp4?sig=1'),
          lightLinkSource: () async => link('https://r2.test/light.mp4?sig=1'),
          lightCopy: true,
          onWeakLine: weak.add,
          startAt: 120,
        );
        await settle(tester);
        expect(opened(), ['light.mp4']);
        final light = platform.players[1]!;
        light.events.add(
          VideoEvent(
            eventType: VideoEventType.bufferingUpdate,
            buffered: [
              DurationRange(Duration.zero, const Duration(seconds: 165)),
            ],
          ),
        );
        await pass(tester, light, 2);
        expect(opened(), ['light.mp4', 'full.mp4']);
        expect(
          platform.players[2]!.position,
          greaterThanOrEqualTo(const Duration(seconds: 120)),
        );
        expect(platform.players[2]!.playing, isTrue);
        expect(weak, [false]);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets(
          'a lesson that has not opened after ten seconds goes there too',
          (tester) async {
        platform.slow.add('https://r2.test/full.mp4');
        await pumpPlayer(
          tester,
          () async => link('https://r2.test/full.mp4?sig=1'),
          lightLinkSource: () async => link('https://r2.test/light.mp4?sig=1'),
          startAt: 120,
        );
        final full = platform.players[1]!;
        await pass(tester, full, 9, frozen: true);
        expect(opened(), ['full.mp4']);
        await pass(tester, full, 4, frozen: true);
        expect(opened(), ['full.mp4', 'light.mp4']);
        final light = platform.players[2]!;
        expect(light.position, const Duration(seconds: 120));
        expect(light.playing, isTrue);
        full.opens(); // too late
        await settle(tester);
        expect(full.playing, isFalse);
        expect(platform.players.length, 2);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('Play pressed while the full size comes is kept',
          (tester) async {
        platform.slow.add('https://r2.test/full.mp4');
        await pumpPlayer(
          tester,
          () async => link('https://r2.test/full.mp4?sig=1'),
          lightLinkSource: () async => link('https://r2.test/light.mp4?sig=1'),
          lightCopy: true,
          cover: const PlayerCover(title: 'Circles'),
        );
        await settle(tester);
        platform.players[1]!.events.add(
          VideoEvent(
            eventType: VideoEventType.bufferingUpdate,
            buffered: [
              DurationRange(Duration.zero, const Duration(seconds: 45)),
            ],
          ),
        );
        now = now.add(const Duration(seconds: 1));
        await tester.pump(const Duration(seconds: 1));
        await tester.pump();
        expect(opened(), ['light.mp4', 'full.mp4']);
        expect(
          platform.players[1]!.playing,
          isFalse,
          reason: 'behind the cover',
        );
        await tester.tap(find.byIcon(Icons.play_arrow_rounded));
        await tester.pump();
        expect(platform.players[1]!.playing, isTrue);
        platform.players[2]!.opens();
        await settle(tester);
        expect(platform.players[2]!.playing, isTrue);
        expect(platform.players[1]!.playing, isFalse);
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets('goes on as it is while there is no light copy yet',
          (tester) async {
        var asked = 0;
        final weak = <bool>[];
        await pumpPlayer(
          tester,
          () async => link('https://r2.test/full.mp4?sig=1'),
          lightLinkSource: () async {
            asked++;
            return null;
          },
          lightCopy: true, // this line was weak lately
          onWeakLine: weak.add,
        );
        await settle(tester);
        expect(opened(), ['full.mp4'], reason: 'not our server');
        expect(asked, 1, reason: 'the server makes it now');
        await pass(tester, platform.players[1]!, 5);
        await pass(tester, platform.players[1]!, 12, frozen: true);
        expect(asked, 2);
        expect(opened(), ['full.mp4']);
        expect(platform.players[1]!.playing, isTrue);
        expect(weak, [true], reason: 'the next lesson asks at once');
        await tester.pumpWidget(const SizedBox());
      });

      testWidgets(
          'no answer when the line is good again: stays light, asks once',
          (tester) async {
        var asked = 0;
        await pumpPlayer(
          tester,
          () async {
            asked++;
            return null;
          },
          lightLinkSource: () async => link('https://r2.test/light.mp4?sig=1'),
          lightCopy: true,
        );
        await settle(tester);
        final light = platform.players[1]!;
        light.events.add(
          VideoEvent(
            eventType: VideoEventType.bufferingUpdate,
            buffered: [
              DurationRange(Duration.zero, const Duration(seconds: 45)),
            ],
          ),
        );
        await pass(tester, light, 5);
        expect(opened(), ['light.mp4']);
        expect(asked, 1);
        expect(light.playing, isTrue);
        await tester.pumpWidget(const SizedBox());
      });
    });
  }

  testWidgets(
      'the fallback logs in as the student is now, and stops when that fails',
      (tester) async {
    // 2026-12-24: the token had run out during the lesson, and the player asked
    // our server 106 times in four minutes with the old one.
    platform.refuse.addAll(['https://r2.test/', _proxy]);
    await pumpPlayer(
      tester,
      () async => VideoLink(
        url: 'https://r2.test/a.mp4?sig=1',
        expiresAt: DateTime.now().add(const Duration(minutes: 1)),
      ),
      freshAuth: () async => 'Bearer renewed',
    );
    await settle(tester);
    final last = platform.players[platform.players.length]!;
    expect(Uri.parse(last.uri).path, Uri.parse(_proxy).path);
    expect(last.headers['Authorization'], 'Bearer renewed');
    expect(find.text('This video could not be played.'), findsOneWidget);
    final opened = platform.players.length;
    await tester.pump(const Duration(minutes: 2));
    await settle(tester);
    expect(platform.players.length, opened, reason: 'the student decides');
    await tester.pumpWidget(const SizedBox());
  });

  group('speed, skip, cover and question jumps', () {
    test('watch credit follows the website: clock times speed, at most 60', () {
      expect(
        PlayerSpeed.credit(advancedSeconds: 30, wallSeconds: 15, speed: 2),
        30,
      );
      expect(
        PlayerSpeed.credit(advancedSeconds: 30, wallSeconds: 15, speed: 1),
        15,
        reason: 'a forward jump is not watching',
      );
      expect(
        PlayerSpeed.credit(advancedSeconds: 200, wallSeconds: 50, speed: 2),
        60,
      );
      expect(
        PlayerSpeed.credit(advancedSeconds: -5, wallSeconds: 15, speed: 1),
        0,
      );
      expect(PlayerSpeed.valid(1.75), 1, reason: "not one of the website's");
      expect(PlayerSpeed.label(1.25), '1.25x');
      expect(PlayerSpeed.label(2), '2x');
    });

    test('chapters parse, and the one playing is found', () {
      final c = VideoChapter.listFrom([
        {'label': 'Q1', 'start': 0, 'end': 95.5, 'topic': 'Ratio'},
        {'label': 'Q2', 'start': 95.5, 'end': 300},
        {'label': '', 'start': 1},
      ]);
      expect(c.map((x) => x.label), ['Q1', 'Q2']);
      expect(VideoChapter.playing(c, const Duration(seconds: 10)), 0);
      expect(VideoChapter.playing(c, const Duration(seconds: 100)), 1);
      expect(VideoChapter.playing(c, const Duration(seconds: 400)), -1);
      final x = LessonExtras.fromJson({
        'class_name': 'IGCSE A',
        'group_title': ' ',
        'chapters': [
          {'label': 'Q1', 'start': 0, 'end': 10},
        ],
      });
      expect(x.className, 'IGCSE A');
      expect(x.groupTitle, isNull);
      expect(x.chapters.single.label, 'Q1');
      expect(x.elsewhere, isEmpty, reason: 'an older server says nothing');
      final y = LessonExtras.fromJson({
        'elsewhere': [
          {'label': 'Q13', 'topic': 'Rates', 'code': '3060_s17_02_Q13'},
          {'label': 'Q14'},
        ],
      });
      expect(y.elsewhere.single.code, '3060_s17_02_Q13');
    });

    testWidgets(
        'a question another recording solves is offered apart, '
        'also when nothing can be jumped to', (tester) async {
      final handle = PlayerHandle();
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: QuestionJumps(
              chapters: const [],
              elsewhere: const [ElsewhereQuestion(label: 'Q13', code: 'X')],
              handle: handle,
            ),
          ),
        ),
      );
      expect(find.text('Solved in another video'), findsOneWidget);
      expect(find.text('Q13'), findsOneWidget);
      expect(find.text('Whole video'), findsNothing);
      await tester.pumpWidget(const SizedBox());
      handle.dispose();
    });

    test('a QR clip reads the /q description and its R2 link', () {
      final clip = QrClip.fromJson({
        'code': '1Jan23RB06',
        'title': 'Unit 1H, Jan 2023 R, Q6',
        'question': {
          'paper_line': '4MA1 · Paper 1H',
          'heading': 'Question 6',
          'session': 'January 2023',
          'topic': 'Ratio',
          'partial_note': 'This video solves part (a) only.',
        },
        'url': 'https://r2.test/c.mp4?sig=1',
        'expires_in': 3600,
        'stream': '/api/v1/student/qr/1Jan23RB06/stream',
      });
      expect(clip.heading, 'Question 6');
      expect(clip.paperLine, '4MA1 · Paper 1H');
      expect(clip.link?.url, 'https://r2.test/c.mp4?sig=1');
      expect(clip.partialNote, 'This video solves part (a) only.');
      final bare = QrClip.fromJson({
        'title': 'Some clip',
        'url': null,
        'expires_in': 0,
        'stream': '/s',
      });
      expect(bare.heading, 'Some clip');
      expect(bare.link, isNull);
      expect(bare.partialNote, '');
    });

    testWidgets('the speed carries over a fresh R2 link', (tester) async {
      var asked = 0;
      await pumpPlayer(
        tester,
        () async {
          asked++;
          return VideoLink(
            url: 'https://r2.test/a.mp4?sig=$asked',
            expiresAt: DateTime.now().add(
              asked == 1
                  ? const Duration(minutes: 1)
                  : const Duration(hours: 1),
            ),
          );
        },
        speed: 1.5,
      );
      await settle(tester);
      expect(platform.players[1]!.speed, 1.5);
      platform.players[1]!.position = const Duration(minutes: 3);
      await tester.pump(const Duration(milliseconds: 600));
      await settle(tester);
      expect(platform.players[2]!.playing, isTrue);
      expect(
        platform.players[2]!.speed,
        1.5,
        reason: 'a new player starts at 1x',
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('the speed carries over a fallback to our server',
        (tester) async {
      await pumpPlayer(
        tester,
        () async => VideoLink(
          url: 'https://r2.test/a.mp4?sig=1',
          expiresAt: DateTime.now().add(const Duration(hours: 1)),
        ),
        speed: 2,
      );
      await settle(tester);
      platform.refuse.add('https://r2.test/');
      platform.players[1]!.events.addError(
        PlatformException(code: 'VideoError', message: 'HTTP 403'),
      );
      await settle(tester);
      final last = platform.players[platform.players.length]!;
      expect(Uri.parse(last.uri).queryParameters['proxy'], '1');
      expect(last.speed, 2);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('skip buttons move 10 s and stop at the ends', (tester) async {
      await pumpPlayer(tester, () async => null, startAt: 0);
      await settle(tester);
      final p = platform.players[1]!;
      p.position = const Duration(seconds: 5);
      await tester.pump(const Duration(milliseconds: 600));
      // The controls' bottom row stays at the bottom: nothing in it may
      // stretch and lift the seek bar over the buttons.
      final seekTop = tester
          .getTopLeft(
            find.byWidgetPredicate(
              (w) => w is Semantics && w.properties.slider == true,
            ),
          )
          .dy;
      expect(
        seekTop,
        greaterThan(
          tester.getBottomLeft(find.byIcon(Icons.replay_10_rounded)).dy,
        ),
      );
      await tester.tap(find.byIcon(Icons.replay_10_rounded));
      await settle(tester);
      expect(p.position, Duration.zero, reason: 'not before the start');
      p.position = const Duration(minutes: 89, seconds: 55);
      await tester.pump(const Duration(milliseconds: 600));
      await tester.tap(find.byIcon(Icons.forward_10_rounded));
      await settle(tester);
      expect(
        p.position,
        const Duration(minutes: 90),
        reason: 'not past the end',
      );
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('behind a cover it waits for Play', (tester) async {
      await pumpPlayer(
        tester,
        () async => null,
        cover: const PlayerCover(title: 'Circles', eyebrow: 'IGCSE A'),
      );
      await settle(tester);
      final p = platform.players[1]!;
      expect(p.playing, isFalse);
      expect(find.text('Circles'), findsOneWidget);
      await tester.tap(find.byIcon(Icons.play_arrow_rounded));
      await settle(tester);
      expect(p.playing, isTrue);
      await tester.pumpWidget(const SizedBox());
    });

    testWidgets('a question chip jumps there and is lit', (tester) async {
      final handle = PlayerHandle();
      const chapters = [
        VideoChapter(label: 'Q1', start: 0, end: 120),
        VideoChapter(label: 'Q2', start: 120, end: 300),
      ];
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Column(
              children: [
                SizedBox(
                  height: 220,
                  child: SecureNativePlayer(
                    embed: _embed(),
                    watermark: 'Student',
                    authHeader: 'Bearer secret',
                    screenGuard: ScreenGuard(),
                    linkSource: () async => null,
                    handle: handle,
                  ),
                ),
                QuestionJumps(chapters: chapters, handle: handle),
              ],
            ),
          ),
        ),
      );
      await settle(tester);
      await tester.tap(find.text('Q2'));
      await settle(tester);
      expect(platform.players[1]!.position, const Duration(seconds: 120));
      expect(handle.position, const Duration(seconds: 120));
      final lit = tester.widget<Semantics>(
        find
            .ancestor(
              of: find.text('Q2'),
              matching: find.byWidgetPredicate(
                (w) => w is Semantics && w.properties.selected != null,
              ),
            )
            .first,
      );
      expect(lit.properties.selected, isTrue);
      await tester.pumpWidget(const SizedBox());
      handle.dispose();
    });
  });
}
