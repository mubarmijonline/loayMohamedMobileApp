import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../../core/logging/app_logger.dart';
import '../../core/network/web_api.dart';
import '../../core/providers.dart';
import '../../core/security/playback_gate.dart';
import '../../core/storage/kv_cache.dart';
import '../_shared/models.dart';
import '../auth/presentation/auth_controller.dart';
import '../providers.dart';
import '../student_repository.dart';
import 'fullscreen_turn.dart';
import 'player_seek.dart';
import 'qr_clip_player_screen.dart';
import 'r2_playback.dart';
import 'secure_native_player.dart';
import 'secure_web_player.dart';
import '../../core/design/brand_loader.dart';

/// What the website's own player knows about a lesson and the app API does
/// not: its course and topic (the cover) and, for a past paper video, where
/// each question starts (`chapters`) and the questions another recording
/// solves (`elsewhere`). From the website's embed through the
/// bridge; null when that fails, which only costs those extras.
class LessonExtras {
  const LessonExtras({
    this.className,
    this.groupTitle,
    this.chapters = const [],
    this.elsewhere = const [],
  });

  final String? className;
  final String? groupTitle;
  final List<VideoChapter> chapters;
  final List<ElsewhereQuestion> elsewhere;

  static LessonExtras fromJson(Object? data) {
    final j = data is Map ? data : const {};
    String? text(Object? v) {
      final s = (v ?? '').toString().trim();
      return s.isEmpty ? null : s;
    }

    return LessonExtras(
      className: text(j['class_name']),
      groupTitle: text(j['group_title']),
      chapters: VideoChapter.listFrom(j['chapters']),
      elsewhere: ElsewhereQuestion.listFrom(j['elsewhere']),
    );
  }
}

final lessonExtrasProvider =
    FutureProvider.autoDispose.family<LessonExtras?, String>((ref, id) async {
  try {
    return await ref
        .read(webApiProvider)
        .get('content/$id/embed', LessonExtras.fromJson);
  } catch (_) {
    return null;
  }
});

/// Plays remote video via the secure embed URL.
/// - Uses the embed's own player UI (best UX with cross-origin iframes).
/// - Minimal Flutter chrome: back, fullscreen, watermark.
/// - Auto-rotates to landscape, restores on exit.
/// - Screenshot/recording protection via SecureApplication (Android FLAG_SECURE)
///   plus a user watermark to deter sharing on iOS where blocking isn't possible.
class ContentPlayerScreen extends ConsumerStatefulWidget {
  const ContentPlayerScreen({
    super.key,
    required this.contentId,
    required this.subjectId,
    this.lessonId,
    this.title,
    this.startAt,
  });

  final String contentId;
  final String subjectId;
  final String? lessonId;
  final String? title;

  /// Opens at this second instead of where the student stopped ("Find a
  /// question" opens a recording at its question).
  final int? startAt;

  @override
  ConsumerState<ContentPlayerScreen> createState() =>
      _ContentPlayerScreenState();
}

class _ContentPlayerScreenState extends ConsumerState<ContentPlayerScreen>
    with WidgetsBindingObserver, FullscreenTurn {
  Timer? _showChromeTimer;
  bool _chromeVisible = true;

  // ── Resume / heartbeat state ─────────────────────────────────────────────
  int _positionSeconds = 0;
  int _durationSeconds = 0;
  Timer? _heartbeatTimer;
  // Watched-time tracking: backend wants `delta = seconds watched since last
  // heartbeat` (clamped 0–60), not a position delta.
  bool _playing = false;
  DateTime _lastTick = DateTime.now();
  // Playhead position at the previous heartbeat. We derive watched `delta`
  // from how far the playhead actually advanced — this is robust even when
  // the embed's play/pause events never reach us (the `timeupdate` events
  // still do), so the backend keeps advancing the resume point.
  int _lastHeartbeatPosition = 0;

  // Cached repository so dispose-time flushes don't touch `ref` after the
  // widget has been unmounted (Riverpod throws if you do).
  StudentRepository? _repo;

  /// Captured while mounted so dispose() can refresh providers without
  /// `ref`, which Riverpod forbids once the widget is unmounting.
  ProviderContainer? _container;

  /// Set once the backend has marked this lesson seen, so the counters on
  /// the screens behind this one are out of date.
  bool _countersStale = false;

  // Local resume cache. The backend resume point isn't always reliable, so we
  // also persist the last position on-device keyed by user + content. This
  // guarantees resume works on the same device for the same user, while
  // staying per-user isolated (User B never inherits User A's position).
  KvCache? _kv;
  String? _resumeKey;

  /// `Bearer <access_token>`, for the Drive proxy only.
  ///
  /// Loaded once into state because the player is built synchronously and the
  /// token store is async. Never passed to a WebView — the proxy is on our own
  /// origin, a third-party iframe is not.
  String? _authHeader;

  /// The student's speed, remembered on this device (any video).
  double _speed = 1;

  /// Drives the player from the question chips.
  final _handle = PlayerHandle();

  /// One player through a rotation: the same key in the portrait layout and
  /// full screen, so turning the phone moves it rather than reloading it.
  final _playerKey = GlobalKey();

  String? _buildResumeKey() {
    final uid = ref.read(authControllerProvider).user?.id ?? 'anon';
    return 'resume.$uid.${widget.contentId}';
  }

  void _saveLocalResume(int seconds) {
    final kv = _kv;
    final key = _resumeKey;
    if (kv == null || key == null || seconds <= 0) return;
    // Don't persist a position essentially at the start.
    if (seconds <= 3) return;
    kv.setInt(key, seconds);
  }

  int _readLocalResume() {
    final kv = _kv;
    final key = _resumeKey;
    if (kv == null || key == null) return 0;
    return kv.getInt(key) ?? 0;
  }

  @override
  void initState() {
    super.initState();
    // Cache the repository immediately so dispose() can still flush the
    // final position even after the ConsumerElement has been torn down.
    _repo = ref.read(studentRepositoryProvider);
    _kv = ref.read(kvCacheProvider);
    _resumeKey = _buildResumeKey();
    _speed = PlayerSpeed.valid(
      double.tryParse(_kv?.getString(PlayerSpeed.storageKey) ?? ''),
    );
    WidgetsBinding.instance.addObserver(this);
    _loadAuthHeader();
    WidgetsBinding.instance.addPostFrameCallback((_) => _enableProtection());
    _scheduleChromeHide();
    // Mark as seen the moment the player opens — we don't track minutes.
    WidgetsBinding.instance.addPostFrameCallback((_) => _markSeen());
    // Periodic upload of current position to backend (every 15s, per spec).
    _heartbeatTimer = Timer.periodic(
      const Duration(seconds: 15),
      (_) => _sendHeartbeat(),
    );
  }

  Future<void> _loadAuthHeader() async {
    final tokens = await ref.read(tokenStoreProvider).read();
    if (!mounted || tokens == null) return;
    setState(() => _authHeader = 'Bearer ${tokens.accessToken}');
  }

  Future<void> _markSeen() async {
    final StudentRepository repo = _repo ?? ref.read(studentRepositoryProvider);
    _repo ??= repo;
    _container ??= ProviderScope.containerOf(context, listen: false);
    try {
      // A 1-second heartbeat is enough for the backend to flag this content
      // as watched. We don't actually care about minute totals.
      await repo.sendHeartbeat(
        contentId: widget.contentId,
        deltaSeconds: 1,
        currentPositionSeconds: 1,
        tabVisible: true,
      );
      // The "Videos seen" counters behind this screen are now stale. Refreshing
      // them here fired six or so API calls at the moment the video was
      // fetching its first bytes, competing with it on the student's
      // connection — and nobody can see those counters until they leave the
      // player. So the refresh waits for dispose().
      _countersStale = true;
    } catch (_) {
      // Best-effort — next heartbeat tick will retry.
    }
  }

  @override
  void dispose() {
    // Persist the last position locally + flush to backend so the next
    // session (even after a full app restart) can resume.
    _saveLocalResume(_positionSeconds);
    _sendHeartbeat(force: true);
    _heartbeatTimer?.cancel();
    _handle.dispose();
    // Deferred from _markSeen: refresh the counters now the student is heading
    // back to the screens that show them. Scheduled rather than inline,
    // because providers must not be invalidated mid-teardown.
    final container = _container;
    final contentId = widget.contentId;
    if (_countersStale && container != null) {
      Future.microtask(() {
        container
          ..invalidate(contentsProvider)
          ..invalidate(contentProvider(contentId))
          ..invalidate(dashboardProvider)
          ..invalidate(subjectWorkloadProvider);
      });
    }
    // The WebView is owned by SecureWebPlayer, which tears the page down in
    // its own dispose() — no audio survives the route pop.
    WidgetsBinding.instance.removeObserver(this);
    _showChromeTimer?.cancel();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.paused ||
        state == AppLifecycleState.inactive) {
      _saveLocalResume(_positionSeconds);
      _sendHeartbeat(force: true);
    }
  }

  Future<void> _sendHeartbeat({bool force = false}) async {
    // Backend semantics: `delta` = seconds **watched** since the last
    // heartbeat (clamped 0–60). We derive it from how far the playhead
    // actually advanced rather than relying on the embed's play/pause
    // events (which don't always reach us). The `timeupdate` position events
    // do arrive, so position-advance is the reliable signal that the user is
    // genuinely watching — and it keeps the backend's resume point moving.
    final now = DateTime.now();
    final wall = now.difference(_lastTick).inSeconds.clamp(0, 60);
    _lastTick = now;
    final advanced = _positionSeconds - _lastHeartbeatPosition;
    int delta;
    if (advanced > 0) {
      // The website's rule: how far the playhead moved, capped by the clock
      // times the speed (a forward jump is not watching, and 2x must not
      // halve the student's progress) and at 60.
      delta = PlayerSpeed.credit(
        advancedSeconds: advanced,
        wallSeconds: wall,
        speed: _speed,
      );
    } else if ((_playing || force) && advanced == 0 && _positionSeconds > 0) {
      // Playhead didn't report movement but we believe we're playing — fall
      // back to wall-clock so a stalled `timeupdate` doesn't zero out watch
      // time.
      delta = wall;
    } else {
      // Paused, seeked backward, or not started: no watched time.
      delta = 0;
    }
    _lastHeartbeatPosition = _positionSeconds;
    if (!force && delta == 0 && _positionSeconds <= 0) return;
    // Use cached repo if available (e.g. during dispose) — `ref.read` throws
    // once the ConsumerStatefulElement has been disposed.
    final repo = _repo;
    if (repo == null) return;
    try {
      await repo.sendHeartbeat(
        contentId: widget.contentId,
        deltaSeconds: delta,
        currentPositionSeconds: _positionSeconds,
        tabVisible: !force,
      );
    } catch (_) {
      // Silent — next tick will retry.
    }
  }

  /// Arms capture protection for this screen.
  ///
  /// Android's FLAG_SECURE is already applied app-wide in MainActivity.onCreate
  /// and is not toggled here — a per-screen toggle leaves a window where the
  /// flag is off, and that window is exactly when someone screenshots. This
  /// starts the observers and confirms protection is genuinely live; the
  /// player will not render if it is not (see playbackPermissionProvider).
  void _enableProtection() {
    ref.read(screenGuardProvider).enable();
  }

  void _scheduleChromeHide() {
    _showChromeTimer?.cancel();
    // Give the user enough time to find the exit button.
    _showChromeTimer = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _chromeVisible = false);
    });
  }

  void _toggleChrome() {
    setState(() => _chromeVisible = !_chromeVisible);
    if (_chromeVisible) _scheduleChromeHide();
  }

  void _toggleFullscreen() {
    if (fullscreen) _sendHeartbeat(force: true);
    _chromeVisible = true;
    _scheduleChromeHide();
    toggleFullscreen();
  }

  /// Re-mints the embed and rebuilds the player.
  ///
  /// The WebView itself is owned by [SecureWebPlayer]; invalidating the embed
  /// provider gives it a fresh URL and a new widget key, which is what
  /// actually reloads the page. There is deliberately no second WebView
  /// construction path in this file — one locked-down configuration, one
  /// navigation allowlist, no way to accidentally render an unhardened player.
  Future<void> _reload() async {
    ref.invalidate(contentEmbedProvider(widget.contentId));
  }

  static String _fmt(int sec) {
    final h = sec ~/ 3600;
    final m = (sec % 3600) ~/ 60;
    final s = sec % 60;
    String two(int n) => n.toString().padLeft(2, '0');
    return h > 0 ? '${two(h)}:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final embed = ref.watch(contentEmbedProvider(widget.contentId));
    return PopScope(
      canPop: !fullscreen,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && fullscreen) _toggleFullscreen();
      },
      child: Scaffold(
        backgroundColor: Colors.black,
        body: SafeArea(
          top: !fullscreen,
          // The bars come back a moment after the turn; keep their room.
          minimum: EdgeInsets.only(top: fullscreen ? 0 : topInset),
          left: !fullscreen,
          right: !fullscreen,
          // Respect the bottom inset in portrait so the embedded player's
          // timeline / play / fullscreen controls don't sit under the home
          // indicator. In fullscreen we want true full-bleed video.
          bottom: !fullscreen,
          child: embed.when(
            loading: () => const _Loading(),
            error: (e, _) => _ErrorView(
              message: e is AppFailure ? e.message : e.toString(),
              onRetry: () =>
                  ref.invalidate(contentEmbedProvider(widget.contentId)),
            ),
            data: (data) {
              if (!data.hasVideo) {
                return const _ErrorView(
                  message: 'Video unavailable for this lesson.',
                );
              }

              // Runtime protection gate. Video is not rendered at all unless
              // the platform confirms capture protection is genuinely active
              // and the device is not rooted/jailbroken. Showing video under
              // a protection that silently failed is the failure mode this
              // whole subsystem exists to prevent.
              final permission = ref.watch(playbackPermissionProvider);
              return permission.when(
                loading: () => const _Loading(),
                error: (e, _) => const _ErrorView(
                  message: 'Could not verify screen protection on this device.',
                ),
                data: (perm) {
                  if (!perm.isAllowed) {
                    return _BlockedView(permission: perm);
                  }

                  // Prefer whichever resume source has progressed further. The
                  // local value covers cases where the backend has not
                  // persisted the position yet.
                  final resume = ref
                      .watch(contentResumeProvider(widget.contentId))
                      .valueOrNull;
                  final startAt = widget.startAt;
                  final resumeFrom = startAt != null
                      ? (_positionSeconds > 0 ? _positionSeconds : startAt)
                      : math.max(
                          resume?.resumeFromSeconds ?? 0,
                          _readLocalResume(),
                        );

                  // Tag any capture event with the lesson being watched, so a
                  // queued screenshot is attributable to content rather than
                  // just a timestamp.
                  ref.read(screenGuardProvider).bindContent(widget.contentId);

                  return _stage(
                    embed: data,
                    watermark: _watermarkFor(data),
                    resumeFrom: resumeFrom,
                  );
                },
              );
            },
          ),
        ),
      ),
    );
  }

  /// The identity string drawn over every frame.
  ///
  /// The backend only returns `watermark` for Bunny (API_BRIEF §6), so for
  /// Drive and Cloudflare the client builds the same `full name · phone ·
  /// user id` string itself from the signed-in user. Falling back to a brand
  /// string would defeat the point — an unattributable watermark deters
  /// nobody.
  String _watermarkFor(ContentEmbed embed) {
    final serverSide = embed.watermark;
    if (serverSide != null && serverSide.trim().isNotEmpty) return serverSide;
    final u = ref.read(authControllerProvider).user;
    if (u == null) return '';
    return SecureWebPlayer.buildWatermark(
      fullName: u.name,
      phone: u.phone,
      userId: u.id,
    );
  }

  /// Position/playback callbacks shared by both player implementations.
  void _onPlayingChanged(bool playing) {
    _playing = playing;
    if (playing) {
      _lastTick = DateTime.now();
    } else {
      _sendHeartbeat(force: true);
    }
  }

  void _onPositionChanged(int pos, int? dur) {
    if (pos > 0) {
      _positionSeconds = pos;
      _saveLocalResume(pos);
    }
    if (dur != null && dur > 0) _durationSeconds = dur;
  }

  /// The lesson's thumbnail, usually already fetched by the list the student
  /// tapped from, shown while the video loads.
  ImageProvider? _poster() {
    final bytes = ref
        .watch(contentThumbnailProvider((widget.contentId, null)))
        .valueOrNull;
    return bytes == null ? null : MemoryImage(bytes);
  }

  Widget _buildPlayer({
    required ContentEmbed embed,
    required String watermark,
    required int resumeFrom,
    LessonExtras? extras,
  }) {
    final guard = ref.read(screenGuardProvider);

    // Diagnostic only. Never logs the URL itself — that is a video credential
    // — but records which branch was taken and whether the backend supplied a
    // stream_url, which is the difference between the native proxy player and
    // the legacy iframe.
    AppLogger.I.i(
      'Player: provider=${embed.provider.name} '
      'hasStreamUrl=${embed.streamUrl != null} '
      'path=${embed.needsWebView ? "webview" : "native"} '
      'auth=${_authHeader != null} '
      'watermark=${watermark.isNotEmpty}',
    );

    if (!embed.needsWebView) {
      // The proxy 401s without the bearer token, and the token store is async.
      // Hold the loader rather than starting a request that is certain to
      // fail and then showing the user a spurious error.
      if (_authHeader == null) {
        return const ColoredBox(
          color: Colors.black,
          child: Center(
            child: BrandLoader(color: Colors.white),
          ),
        );
      }
      return SecureNativePlayer(
        key: ValueKey(embed.playbackUrl),
        embed: embed,
        watermark: watermark,
        // The proxy is on our own origin and requires the bearer token. A
        // third-party iframe must never receive this, which is why it is
        // passed only on this branch.
        authHeader: _authHeader,
        screenGuard: guard,
        startAtSeconds: resumeFrom,
        title: widget.title,
        poster: _poster(),
        onRetry: _reload,
        initialSpeed: _speed,
        onSpeedChanged: (s) {
          _speed = s;
          _kv?.setString(PlayerSpeed.storageKey, '$s');
        },
        handle: _handle,
        turning: turning,
        // Behind a cover until Play, with the course and topic, as the
        // website's player.
        cover: PlayerCover(
          title: widget.title ?? 'Lesson',
          eyebrow: extras?.className,
          subtitle: extras?.groupTitle,
        ),
        // R2 first when the server offers it (milestone 75).
        linkSource: () {
          final StudentRepository repo =
              _repo ?? ref.read(studentRepositoryProvider);
          return repo.videoLink(widget.contentId);
        },
        // A phone that cannot decode the full size gets the phone copy, and
        // starts on it next time.
        phoneLinkSource: () {
          final StudentRepository repo =
              _repo ?? ref.read(studentRepositoryProvider);
          return repo.videoLink(widget.contentId, quality: 'phone');
        },
        phoneCopy: _kv?.getBool(R2Playback.phoneCopyKey) ?? false,
        onPhoneCopy: () => _kv?.setBool(R2Playback.phoneCopyKey, true),
        // A line that cannot keep up gets the light copy, and the full size
        // back once it can.
        lightLinkSource: () {
          final StudentRepository repo =
              _repo ?? ref.read(studentRepositoryProvider);
          return repo.videoLink(widget.contentId, quality: 'light');
        },
        lightCopy: R2Playback.weakLine(
          _kv?.getInt(R2Playback.weakLineKey),
          DateTime.now(),
        ),
        onWeakLine: (weak) => weak
            ? _kv?.setInt(
                R2Playback.weakLineKey,
                DateTime.now().millisecondsSinceEpoch,
              )
            : _kv?.remove(R2Playback.weakLineKey),
        freshAuth: () async {
          final tokens = await ref.read(tokenStoreProvider).read();
          return tokens == null ? null : 'Bearer ${tokens.accessToken}';
        },
        onPlayingChanged: _onPlayingChanged,
        onPositionChanged: _onPositionChanged,
        onEnded: () {
          _playing = false;
          _sendHeartbeat(force: true);
        },
      );
    }

    return SecureWebPlayer(
      // Rebuild from scratch when a signed URL is re-minted.
      key: ValueKey(embed.playbackUrl),
      embed: embed,
      watermark: watermark,
      screenGuard: guard,
      startAtSeconds: resumeFrom,
      onPlayingChanged: _onPlayingChanged,
      onPositionChanged: _onPositionChanged,
      onEnded: () {
        _playing = false;
        _sendHeartbeat(force: true);
      },
      // A Bunny embed is signed and expires; re-fetch rather than let the
      // iframe start refusing mid-lesson.
      onExpired: () => ref.invalidate(contentEmbedProvider(widget.contentId)),
    );
  }

  Widget _stage({
    required ContentEmbed embed,
    required String watermark,
    required int resumeFrom,
  }) {
    final extras =
        ref.watch(lessonExtrasProvider(widget.contentId)).valueOrNull;
    final video = _videoBox(
      embed: embed,
      watermark: watermark,
      resumeFrom: resumeFrom,
      extras: extras,
    );
    // Full screen, and the old embedded players: the video alone.
    if (fullscreen || embed.needsWebView) return video;
    // Portrait: the video, then the lesson under it as the website lays it
    // out (title, course and topic, the past paper's questions).
    return ColoredBox(
      color: AppTokens.dark.bg,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          AspectRatio(aspectRatio: 16 / 9, child: video),
          Expanded(
            child: EaseIn(
              child: _LessonPanel(
                title: widget.title ?? 'Lesson',
                extras: extras,
                handle: _handle,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _videoBox({
    required ContentEmbed embed,
    required String watermark,
    required int resumeFrom,
    LessonExtras? extras,
  }) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggleChrome,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // The player, chosen by provider.
          //
          // Drive now streams through our own origin, so it plays natively —
          // no WebView, and therefore no Google chrome to lock down. Bunny and
          // Cloudflare are still iframes and get the full navigation
          // allowlist, injected hardening and control-strip overlay.
          KeyedSubtree(
            key: _playerKey,
            child: _buildPlayer(
              embed: embed,
              watermark: watermark,
              resumeFrom: resumeFrom,
              extras: extras,
            ),
          ),

          // Persistent fullscreen toggle, mirroring the back button.
          //
          // It used to live only in the auto-hiding control strip, so on a
          // letterboxed lesson — most of them are 16:9 screen recordings shown
          // in a portrait window — the video was a thin band with black above
          // and below, and the one control that fixes that had already faded
          // out. "No fullscreen" was really "the button is invisible".
          Positioned(
            top: 12,
            right: 12,
            child: SafeArea(
              child: TurnFade(
                turning: turning,
                child: _RoundIcon(
                  icon: fullscreen
                      ? Icons.fullscreen_exit_rounded
                      : Icons.fullscreen_rounded,
                  onTap: _toggleFullscreen,
                ),
              ),
            ),
          ),

          // Persistent close/back button (never auto-hides) so the user can
          // always exit the player even when the chrome has faded out.
          Positioned(
            top: 12,
            left: 12,
            child: SafeArea(
              child: TurnFade(
                turning: turning,
                child: _RoundIcon(
                  icon: fullscreen
                      ? Icons.close_rounded
                      : Icons.arrow_back_ios_new_rounded,
                  onTap: () async {
                    if (fullscreen) {
                      _toggleFullscreen();
                    } else {
                      await _sendHeartbeat(force: true);
                      if (mounted) {
                        Navigator.of(context).maybePop();
                      }
                    }
                  },
                ),
              ),
            ),
          ),

          // Title bar for the iframe providers only (auto-hides). The native
          // player draws its own title, clock and controls; two layers there
          // meant two clocks, and two sets of buttons hiding on separate
          // timers.
          if (embed.needsWebView)
            AnimatedOpacity(
              opacity: _chromeVisible ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              child: IgnorePointer(
                ignoring: !_chromeVisible,
                child: Stack(
                  children: [
                    // Top bar
                    Positioned(
                      top: 0,
                      left: 0,
                      right: 0,
                      child: Container(
                        decoration: const BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.black87, Colors.transparent],
                          ),
                        ),
                        padding: const EdgeInsets.fromLTRB(8, 8, 8, 24),
                        child: Row(
                          children: [
                            // Spacer matching the persistent close button so the
                            // title doesn't collide with it.
                            const SizedBox(width: 44),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                widget.title ?? 'Lesson',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (_positionSeconds > 0) ...[
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: Colors.black.withValues(alpha: 0.45),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  _durationSeconds > 0
                                      ? '${_fmt(_positionSeconds)} / ${_fmt(_durationSeconds)}'
                                      : _fmt(_positionSeconds),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                            ],
                            _RoundIcon(
                              icon: Icons.refresh_rounded,
                              onTap: _reload,
                            ),
                            // Room for the persistent fullscreen button, which
                            // sits here permanently. A second one in this bar
                            // used to overlap it.
                            const SizedBox(width: 52),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Under the video in portrait: who teaches it, the lesson, its course and
/// topic, and for a past paper video the questions to jump to, the one
/// playing lit (website `QuestionJumps`).
class _LessonPanel extends StatelessWidget {
  const _LessonPanel({
    required this.title,
    required this.extras,
    required this.handle,
  });

  final String title;
  final LessonExtras? extras;
  final PlayerHandle handle;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.dark;
    final meta =
        [extras?.className, extras?.groupTitle].whereType<String>().join(' · ');
    final chapters = extras?.chapters ?? const <VideoChapter>[];
    final elsewhere = extras?.elsewhere ?? const <ElsewhereQuestion>[];
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [t.surface, t.bg],
        ),
        border: Border(top: BorderSide(color: t.border)),
      ),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 18, 20, 28),
        children: [
          Row(
            children: [
              Image.asset(
                'assets/images/loay-logo-128-dark.webp',
                height: 26,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 10),
              Text(
                'Mr. Loay Motawie',
                style: TextStyle(
                  color: t.textSecondary,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: TextStyle(
              color: t.text,
              fontSize: 21,
              fontWeight: FontWeight.w600,
              height: 1.25,
            ),
          ),
          if (meta.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(meta, style: TextStyle(color: t.textSecondary, fontSize: 14)),
          ],
          if (chapters.isNotEmpty || elsewhere.isNotEmpty) ...[
            const SizedBox(height: 22),
            QuestionJumps(
              chapters: chapters,
              elsewhere: elsewhere,
              handle: handle,
            ),
          ],
        ],
      ),
    );
  }
}

/// "Whole video", "Q1 0:00", "Q2 3:20" ...: tap to jump there and play; the
/// question playing is lit. A question another recording solves opens its own
/// clip on top, this video paused.
class QuestionJumps extends StatelessWidget {
  const QuestionJumps({
    super.key,
    required this.chapters,
    required this.handle,
    this.elsewhere = const [],
  });

  final List<VideoChapter> chapters;
  final List<ElsewhereQuestion> elsewhere;
  final PlayerHandle handle;

  static String _at(double seconds) {
    final s = seconds.floor();
    final m = s ~/ 60;
    return '$m:${(s % 60).toString().padLeft(2, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.dark;
    return ListenableBuilder(
      listenable: handle,
      builder: (context, _) {
        final at = VideoChapter.playing(chapters, handle.position);
        Widget chip({
          required String label,
          String? time,
          IconData? icon,
          required bool lit,
          required VoidCallback onTap,
          String? semantics,
        }) =>
            Semantics(
              button: true,
              selected: lit,
              label: semantics,
              child: Material(
                color: lit ? Brand.blue : t.surface2,
                shape: StadiumBorder(
                  side: BorderSide(color: lit ? Brand.blue : t.border),
                ),
                child: InkWell(
                  customBorder: const StadiumBorder(),
                  onTap: onTap,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(minHeight: 44),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (icon != null) ...[
                            Icon(icon, size: 18, color: t.textSecondary),
                            const SizedBox(width: 6),
                          ],
                          Text(
                            label,
                            style: TextStyle(
                              color: lit ? Colors.white : t.text,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          if (time != null) ...[
                            const SizedBox(width: 6),
                            Text(
                              time,
                              style: TextStyle(
                                color: lit
                                    ? Colors.white.withValues(alpha: 0.8)
                                    : t.textSecondary,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            );
        Widget heading(String text) => Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Text(
                text,
                style: TextStyle(
                  color: t.text,
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
            );
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (chapters.isNotEmpty) heading('Questions in this video'),
            if (chapters.isNotEmpty)
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  chip(
                    label: 'Whole video',
                    lit: at < 0,
                    onTap: () => handle.seekTo(Duration.zero),
                  ),
                  for (final (i, c) in chapters.indexed)
                    chip(
                      label: c.label,
                      time: _at(c.start),
                      lit: i == at,
                      semantics:
                          '${c.label}${c.topic.isEmpty ? '' : ', ${c.topic}'}, at ${_at(c.start)}',
                      onTap: () => handle.seekTo(
                        Duration(milliseconds: (c.start * 1000).round()),
                      ),
                    ),
                ],
              ),
            if (elsewhere.isNotEmpty) ...[
              if (chapters.isNotEmpty) const SizedBox(height: 22),
              heading('Solved in another video'),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final q in elsewhere)
                    chip(
                      label: q.label,
                      icon: Icons.play_circle_outline_rounded,
                      lit: false,
                      semantics:
                          '${q.label}${q.topic.isEmpty ? '' : ', ${q.topic}'}, opens another video',
                      onTap: () {
                        handle.pause();
                        Navigator.of(context).push(
                          MaterialPageRoute<void>(
                            builder: (_) => QrClipPlayerScreen(
                              code: q.code,
                              title: q.label,
                            ),
                          ),
                        );
                      },
                    ),
                ],
              ),
            ],
          ],
        );
      },
    );
  }
}

class _Loading extends StatelessWidget {
  const _Loading();
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      child: const Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 38,
            height: 38,
            child: BrandLoader(color: Colors.white),
          ),
          SizedBox(height: 14),
          Text(
            'Loading video…',
            style: TextStyle(color: Colors.white70, fontSize: 13),
          ),
        ],
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, this.onRetry});
  final String message;
  final VoidCallback? onRetry;
  @override
  Widget build(BuildContext context) {
    return Container(
      color: Colors.black,
      alignment: Alignment.center,
      padding: const EdgeInsets.all(24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.videocam_off_rounded,
            color: Colors.white54,
            size: 48,
          ),
          const SizedBox(height: 12),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.white70, fontSize: 14),
          ),
          if (onRetry != null) ...[
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onRetry,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Try again'),
            ),
          ],
        ],
      ),
    );
  }
}

class _RoundIcon extends StatelessWidget {
  const _RoundIcon({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;
  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.black.withValues(alpha: 0.45),
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(9),
          child: Icon(icon, color: Colors.white, size: 18),
        ),
      ),
    );
  }
}

/// Subtle, repeating user watermark. Helps trace shared screenshots/recordings.

/// Shown instead of the player when this device may not play video.
///
/// Deliberately explains the reason and what still works, rather than showing
/// a generic error — a student on a rooted phone is not doing anything wrong
/// and should not be left guessing why one screen is broken.
class _BlockedView extends StatelessWidget {
  const _BlockedView({required this.permission});

  final PlaybackPermission permission;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Colors.black,
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(
                Icons.gpp_maybe_outlined,
                color: Colors.white70,
                size: 44,
              ),
              const SizedBox(height: 16),
              Text(
                permission.title,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                permission.message,
                textAlign: TextAlign.center,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),
              TextButton(
                onPressed: () => Navigator.of(context).maybePop(),
                child: const Text('Go back'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
