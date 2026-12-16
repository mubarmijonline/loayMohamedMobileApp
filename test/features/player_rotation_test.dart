// Turning the phone or pressing full screen must never restart the video: one
// native player from start to finish, its place kept, and full screen reached
// in one step rather than flickering in and out on the way.
import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/env/app_env.dart';
import 'package:loay_mohamed_elearning/core/error/failures.dart';
import 'package:loay_mohamed_elearning/core/providers.dart';
import 'package:loay_mohamed_elearning/core/security/playback_gate.dart';
import 'package:loay_mohamed_elearning/core/storage/secure_token_store.dart';
import 'package:loay_mohamed_elearning/features/_shared/models.dart';
import 'package:loay_mohamed_elearning/features/content_player/content_player_screen.dart';
import 'package:loay_mohamed_elearning/features/content_player/qr_clip_player_screen.dart';
import 'package:loay_mohamed_elearning/features/content_player/report_clip.dart';
import 'package:loay_mohamed_elearning/features/content_player/secure_native_player.dart';
import 'package:loay_mohamed_elearning/features/providers.dart';
import 'package:loay_mohamed_elearning/features/student_repository.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';
// ignore: depend_on_referenced_packages
import 'package:video_player_platform_interface/video_player_platform_interface.dart';

const _portrait = Size(400, 860);
const _landscape = Size(860, 400);

class _Platform extends VideoPlayerPlatform {
  var opened = 0;
  final closed = <int>[];
  final seeks = <Duration>[];

  @override
  Future<void> init() async {}
  @override
  Future<int?> createWithOptions(VideoCreationOptions options) async =>
      ++opened;
  @override
  Stream<VideoEvent> videoEventsFor(int playerId) => Stream.fromFuture(
        Future.delayed(
          const Duration(milliseconds: 10),
          () => VideoEvent(
            eventType: VideoEventType.initialized,
            duration: const Duration(minutes: 90),
            size: const Size(1280, 720),
          ),
        ),
      );
  @override
  Future<void> dispose(int playerId) async => closed.add(playerId);
  @override
  Future<void> setLooping(int playerId, bool looping) async {}
  @override
  Future<void> play(int playerId) async {}
  @override
  Future<void> pause(int playerId) async {}
  @override
  Future<void> setVolume(int playerId, double volume) async {}
  @override
  Future<void> setPlaybackSpeed(int playerId, double speed) async {}
  @override
  Future<void> seekTo(int playerId, Duration position) async =>
      seeks.add(position);
  @override
  Future<Duration> getPosition(int playerId) async => Duration.zero;
  @override
  Widget buildViewWithOptions(VideoViewOptions options) => const SizedBox();
  @override
  Future<void> setMixWithOthers(bool mixWithOthers) async {}
}

class _Tokens implements SecureTokenStore {
  @override
  bool get isEphemeral => false;
  @override
  Future<TokenBundle?> read() async =>
      const TokenBundle(accessToken: 'a', refreshToken: 'r');
  @override
  Future<void> save(TokenBundle b) async {}
  @override
  Future<void> clear() async {}
}

class _Repo extends Mock implements StudentRepository {}

void main() {
  late _Platform platform;

  /// What the screen asked the phone for: ('orientations' | 'bars', value).
  late List<(String, String)> asked;

  TestWidgetsFlutterBinding.ensureInitialized();
  setUpAll(() => AppEnv.load(Flavor.dev));

  setUp(() {
    platform = _Platform();
    VideoPlayerPlatform.instance = platform;
    asked = [];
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
    messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
      if (call.method == 'SystemChrome.setPreferredOrientations') {
        asked.add(('orientations', '${call.arguments}'));
      } else if (call.method.startsWith('SystemChrome.setEnabledSystemUI')) {
        asked.add(('bars', '${call.arguments}'));
      }
      return null;
    });
  });

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  Future<void> open(
    WidgetTester tester,
    Widget screen, {
    SendClipReport? report,
  }) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = _portrait;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    final repo = _Repo();
    when(() => repo.videoLink(any())).thenAnswer((_) async => null);
    when(
      () => repo.sendHeartbeat(
        contentId: any(named: 'contentId'),
        deltaSeconds: any(named: 'deltaSeconds'),
        currentPositionSeconds: any(named: 'currentPositionSeconds'),
        tabVisible: any(named: 'tabVisible'),
      ),
    ).thenAnswer((_) async => null);
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          tokenStoreProvider.overrideWithValue(_Tokens()),
          studentRepositoryProvider.overrideWithValue(repo),
          if (report != null) sendClipReportProvider.overrideWithValue(report),
          playbackPermissionProvider.overrideWith(
            (ref) async => const PlaybackPermission.allowed(),
          ),
          contentEmbedProvider.overrideWith(
            (ref, id) async => const ContentEmbed(
              embedUrl: '',
              provider: VideoProvider.drive,
              streamUrl: 'https://example.test/stream',
              apiOrigin: 'https://example.test',
            ),
          ),
          contentResumeProvider.overrideWith(
            (ref, id) async => throw StateError('none'),
          ),
          contentThumbnailProvider.overrideWith((ref, id) async => null),
          lessonExtrasProvider.overrideWith((ref, id) async => null),
          qrClipProvider.overrideWith(
            (ref, code) async => const QrClip(
              code: 'c',
              stream: '/q/c/stream',
              title: 'Q1',
              paperLine: 'Paper 1H',
              heading: 'Question 1',
              session: 'June 2024',
              topic: 'Algebra',
            ),
          ),
        ],
        child: MaterialApp(home: screen),
      ),
    );
    await settle(tester);
    expect(platform.opened, 1, reason: 'the video opened');
  }

  final screens = <String, Widget Function()>{
    'lesson': () => const ContentPlayerScreen(
          contentId: 'c1',
          subjectId: 's1',
          title: 'Surds',
        ),
    'question clip': () => const QrClipPlayerScreen(code: 'c'),
  };

  testWidgets('a tablet goes full screen where it stands', (tester) async {
    await open(tester, const QrClipPlayerScreen(code: 'c'));
    tester.view.physicalSize = const Size(800, 1280);
    await settle(tester);
    final box = find.byType(SecureNativePlayer);
    asked.clear();
    await tester.tap(find.byIcon(Icons.fullscreen_rounded));
    await settle(tester);
    expect(tester.getSize(box), const Size(800, 1280));
    expect(asked.map((a) => a.$1), ['bars'], reason: 'it is not turned');
    await tester.tap(find.byIcon(Icons.fullscreen_exit_rounded));
    await settle(tester);
    expect(tester.getSize(box), const Size(800, 450));
    expect(platform.opened, 1);
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
  });

  testWidgets('a question video can be reported, once confirmed',
      (tester) async {
    final sent = <(String, ClipPlace?, String, String)>[];
    var refuse = true;
    await open(
      tester,
      const QrClipPlayerScreen(
        code: 'c',
        place: ClipPlace(book: 'ol', chapter: 1, topic: 2, question: 3),
      ),
      report: (code, place, reason, note) async {
        if (refuse) throw const ValidationFailure('Refresh and try again.');
        sent.add((code, place, reason, note));
      },
    );
    await tester.tap(find.text('Report'));
    await settle(tester);
    FilledButton send() => tester.widget<FilledButton>(
          find.widgetWithText(FilledButton, 'Send report'),
        );
    expect(send().onPressed, isNull, reason: 'nothing chosen');
    await tester.tap(find.text('Something else'));
    await tester.pump();
    expect(send().onPressed, isNull, reason: 'it needs a note');
    await tester.enterText(find.byType(TextField), ' no sound ');
    await tester.pump();
    await tester.tap(find.text('Send report'));
    await settle(tester);
    expect(find.textContaining('"no sound"'), findsOneWidget);
    expect(sent, isEmpty, reason: 'not before the yes');

    await tester.tap(find.text('Yes, send report'));
    await settle(tester);
    expect(find.text('Refresh and try again.'), findsOneWidget);

    refuse = false;
    await tester.tap(find.text('Send report'));
    await settle(tester);
    await tester.tap(find.text('Yes, send report'));
    await settle(tester);
    expect(sent.single.$1, 'c');
    expect(sent.single.$2!.toJson(), {
      'book': 'ol',
      'chapter': 1,
      'topic': 2,
      'question': 3,
    });
    expect(sent.single.$3, 'other');
    expect(sent.single.$4, 'no sound');
    expect(find.text('Report sent'), findsOneWidget);
    expect(platform.opened, 1, reason: 'the video is left alone');
    await tester.pumpWidget(const SizedBox.shrink());
    await settle(tester);
  });

  for (final MapEntry(key: name, value: screen) in screens.entries) {
    testWidgets('$name: turning the phone keeps the same player',
        (tester) async {
      await open(tester, screen());
      final state = tester.state(find.byType(SecureNativePlayer));
      for (final size in [_landscape, _portrait, _landscape]) {
        tester.view.physicalSize = size;
        await settle(tester);
        expect(tester.state(find.byType(SecureNativePlayer)), same(state));
      }
      expect(platform.opened, 1, reason: 'it was opened again');
      expect(platform.closed, isEmpty);
      expect(tester.getSize(find.byType(SecureNativePlayer)), _landscape);
      expect(tester.takeException(), isNull);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    });

    testWidgets('$name: the button goes full screen in one step and back',
        (tester) async {
      await open(tester, screen());
      final box = find.byType(SecureNativePlayer);
      final inline = tester.getSize(box);
      asked.clear();

      await tester.tap(find.byIcon(Icons.fullscreen_rounded));
      await tester.pump();
      await tester.pump();
      // The phone has not turned yet: nothing may move until it does.
      expect(tester.getSize(box), inline);
      expect(asked.single.$1, 'orientations');
      expect(asked.single.$2, isNot(contains('portrait')));
      tester.view.physicalSize = _landscape;
      await tester.pump();
      expect(asked.last.$1, 'bars');
      expect(asked.last.$2, contains('immersive'));
      expect(tester.getSize(box), _landscape, reason: 'in the same frame');
      await settle(tester);

      asked.clear();
      await tester.tap(find.byIcon(Icons.fullscreen_exit_rounded));
      await tester.pump();
      await tester.pump();
      expect(tester.getSize(box), _landscape);
      expect(asked.map((a) => a.$1), ['bars', 'orientations']);
      tester.view.physicalSize = _portrait;
      await tester.pump();
      expect(tester.getSize(box), inline);
      expect(platform.opened, 1);
      expect(platform.closed, isEmpty);
      await settle(tester);
      await tester.pumpWidget(const SizedBox.shrink());
      await settle(tester);
    });
  }
}
