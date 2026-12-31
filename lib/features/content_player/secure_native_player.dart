import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:video_player/video_player.dart';

import '../../core/design/tokens.dart';
import '../../core/logging/app_logger.dart';
import '../../core/security/capture_event.dart';
import '../../core/security/screen_guard.dart';
import '../_shared/models.dart';
import 'fullscreen_turn.dart';
import 'line_watch.dart';
import 'player_seek.dart';
import 'r2_playback.dart';
import 'watermark_layer.dart';
import '../../core/design/brand_loader.dart';

/// Native player for Drive content.
///
/// The backend now proxies Drive bytes through
/// `/api/v1/student/content/<id>/drive-stream` on our own origin, serving raw
/// `video/mp4` with `Accept-Ranges: bytes` and forwarding the client's `Range`
/// header (API_BRIEF §6). That changes the security story completely:
///
///   * There is no Google player, so there is no share button, no pop-out and
///     no download item — nothing to hide, rather than something hidden.
///   * The Drive file id never reaches the device.
///   * The URL is useless without an `Authorization` header, unlike the old
///     unsigned `/preview` link which anyone could open in a browser.
///   * Seeking works, because Range is forwarded end to end.
///
/// So this widget deliberately does NOT use a WebView. Everything in
/// `SecureWebPlayer` about navigation lockdown and hiding Drive's chrome
/// exists only for the two remaining iframe providers.
///
/// SECURITY: the stream URL is session-scoped but still a video. It must never
/// be logged, copied, or handed to anything outside this widget.
class SecureNativePlayer extends StatefulWidget {
  const SecureNativePlayer({
    super.key,
    required this.embed,
    required this.watermark,
    required this.authHeader,
    required this.screenGuard,
    this.startAtSeconds = 0,
    this.title,
    this.poster,
    this.onRetry,
    this.onPositionChanged,
    this.onPlayingChanged,
    this.onEnded,
    this.onError,
    this.linkSource,
    this.phoneLinkSource,
    this.phoneCopy = false,
    this.onPhoneCopy,
    this.lightLinkSource,
    this.lightCopy = false,
    this.onWeakLine,
    this.freshAuth,
    this.initialSpeed = 1,
    this.onSpeedChanged,
    this.cover,
    this.handle,
    this.turning = false,
  });

  final ContentEmbed embed;

  /// The screen is turning: the picture alone, no controls ([TurnFade]).
  final bool turning;

  /// The speed to start at (the student's last choice, [PlayerSpeed]).
  final double initialSpeed;
  final ValueChanged<double>? onSpeedChanged;

  /// When set, the player waits behind this cover until Play, as the
  /// website's player does; without it, it starts at once.
  final PlayerCover? cover;

  /// Lets the screen around the player jump to a question and follow the
  /// place (past paper question chips).
  final PlayerHandle? handle;

  /// Asks the server for a signed R2 link for this lesson; null means play
  /// the proxy. See [R2Playback]. Without it the proxy is always used.
  final Future<VideoLink?> Function()? linkSource;

  /// The same, for the copy every phone can open. With it, a phone that
  /// cannot decode the full size moves over at the same place
  /// ([R2Playback.cannotDecode]) and [onPhoneCopy] lets the screen remember
  /// it; [phoneCopy] starts there.
  final Future<VideoLink?> Function()? phoneLinkSource;
  final bool phoneCopy;
  final VoidCallback? onPhoneCopy;

  /// The same, for the light copy (a third of the data); null while the server
  /// is still making it. With it, a lesson the line cannot keep up with goes on
  /// from there at the same place ([LineWatch]). [lightCopy] starts there, and
  /// [onWeakLine] lets the screen remember a weak line, and forget it.
  final Future<VideoLink?> Function()? lightLinkSource;
  final bool lightCopy;
  final ValueChanged<bool>? onWeakLine;

  /// The login header as it is now. A token lasts an hour, so the one the
  /// player started with may be dead by the time R2 fails (2026-12-24: 106
  /// refused requests in four minutes, and no video).
  final Future<String?> Function()? freshAuth;
  final String watermark;

  /// `Bearer <access_token>`. The proxy rejects the request without it.
  final String? authHeader;

  final ScreenGuard screenGuard;
  final int startAtSeconds;

  final void Function(int position, int? duration)? onPositionChanged;
  final void Function(bool playing)? onPlayingChanged;
  final VoidCallback? onEnded;
  final VoidCallback? onError;

  /// Shown in the control layer's top bar.
  final String? title;

  /// The lesson's thumbnail, shown until the first frame so the wait reads as
  /// the video arriving rather than a black screen.
  final ImageProvider? poster;

  /// "Try again" on the failure view.
  final VoidCallback? onRetry;

  @override
  State<SecureNativePlayer> createState() => _SecureNativePlayerState();
}

/// A player that remembers what it was told. What it does is another matter: on
/// Android one that waits for data says it is not playing.
class _Video extends VideoPlayerController {
  _Video(super.url, {super.httpHeaders}) : super.networkUrl();

  /// The student wants it to play.
  bool wanted = false;

  @override
  Future<void> play() {
    wanted = true;
    return super.play();
  }

  @override
  Future<void> pause() {
    wanted = false;
    return super.pause();
  }
}

class _SecureNativePlayerState extends State<SecureNativePlayer>
    with WidgetsBindingObserver {
  _Video? _controller;
  StreamSubscription<CaptureEvent>? _guardSub;
  Timer? _watermarkTimer;

  bool _loading = true;
  bool _failed = false;
  bool _seeded = false;
  CaptureEventType? _blockedBy;

  Alignment _wmPrimary = Alignment.topLeft;
  Alignment _wmSecondary = Alignment.bottomRight;
  final _rng = math.Random();

  /// The speed, kept across every new player (R2 link swap, fallback):
  /// video_player starts each new controller at 1x.
  late double _speed = PlayerSpeed.valid(widget.initialSpeed);

  /// Waiting behind [SecureNativePlayer.cover] for the first Play.
  late bool _coverUp = widget.cover != null;

  /// Measures start-up, for the diagnostics in [_open] and [_onTick].
  final _clock = Stopwatch();
  bool _loggedFirstFrame = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    widget.handle?._state = this;
    _listenToGuard();
    _startWatermarkDrift();
    _open();
  }

  /// Our own proxy URL, checked once in [_open].
  Uri? _proxy;

  /// The R2 link now playing; null while on the proxy.
  VideoLink? _link;

  /// A swap to a fresh link or to the proxy is under way.
  bool _switching = false;

  /// Since when the picture has stood still with nothing arriving, for the
  /// stall watchdog, and the place and the last second loaded, as last seen.
  DateTime? _stuckSince;
  (Duration, Duration) _seen = (Duration.zero, Duration.zero);

  /// R2's failures in this lesson (time and reason), and when a fresh link was
  /// last asked for: see [R2Playback].
  final List<(DateTime, String)> _r2Failures = [];
  DateTime? _freshAt;

  /// The first open succeeded; from then on swaps and [_onTick] take over.
  bool _opened = false;

  /// The last place seen while the player was healthy.
  Duration _lastPosition = Duration.zero;

  /// Runs the R2 checks between ticks: a frozen stream sends no ticks, and
  /// a paused one none either, so neither a stall nor an expiry would be seen.
  Timer? _r2Watch;

  _Video _controllerFor(Uri url, {required String? auth}) => _Video(
        url,
        // An R2 link carries its own signature; a Bearer header next to it
        // could make R2 refuse the request, and it must never leave our origin.
        httpHeaders: {if (auth != null) 'Authorization': auth},
      );

  /// Playing the copy every phone can open.
  late bool _phone = widget.phoneCopy && widget.phoneLinkSource != null;

  /// Playing the light copy; whether the lesson opened on it, on account of an
  /// earlier one; how often the line has failed this lesson; and whether the
  /// server is being asked for it.
  late bool _light = widget.lightCopy && widget.lightLinkSource != null;
  late bool _openedLight = _light;
  int _lineFailed = 0;
  bool _askingLight = false;

  /// What the student wanted of a player that has been let go.
  bool _wantedBefore = false;
  final _line = LineWatch();

  Future<VideoLink?> _askLink() async => (_light
          ? widget.lightLinkSource
          : _phone
              ? widget.phoneLinkSource
              : widget.linkSource)
      ?.call();

  /// From R2 when there is a link, else from our server with the login header.
  Future<_Video> _source(VideoLink? link, {String? why}) async {
    if (link != null) return _controllerFor(Uri.parse(link.url), auth: null);
    var url = _proxy!;
    if (_light) {
      url = R2Playback.copy(url, 'light');
    } else if (_phone) {
      url = R2Playback.copy(url, 'phone');
    }
    if (why != null) url = R2Playback.proxyFallback(url, why);
    final auth = await widget.freshAuth?.call() ?? widget.authHeader;
    return _controllerFor(url, auth: auth);
  }

  /// The line does not keep up: the light copy, at the same place, or none yet
  /// (the server makes it now, in a quarter of an hour or so; asked again the
  /// next time the lesson stops). Remembered in any case, so that the next
  /// lesson asks for its own at once.
  Future<void> _lineIsWeak(LineNews news) async {
    final ask = widget.lightLinkSource;
    if (ask == null) return;
    widget.onWeakLine?.call(true);
    _openedLight = false;
    if (_light || _askingLight || _switching) return;
    _askingLight = true;
    final link = await ask();
    _askingLight = false;
    if (!mounted || link == null || _switching) return;
    final old = _controller;
    // The student has stopped it, or the one long wait is over. A lesson that
    // keeps running dry moves even if it is playing just now.
    if (old != null &&
        old.value.isInitialized &&
        (!old.wanted || (news == LineNews.slow && !old.value.isBuffering))) {
      return;
    }
    AppLogger.I.w('Video: the line does not keep up (${news.name})');
    _lineFailed++;
    _light = true;
    _switching = true;
    // The old player would go on loading and take half of this line.
    old?.removeListener(_onTick);
    _wantedBefore = old?.wanted ?? false;
    setState(() {
      _controller = null;
      _loading = true;
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      old?.dispose().then((_) {}, onError: (Object _) {});
    });
    await _swapTo(await _source(link), link: link);
  }

  /// The line carries more than the light copy: the copy this phone plays best.
  /// The light one plays on until it is ready.
  Future<void> _lineIsGood() async {
    if (_switching) return;
    widget.onWeakLine?.call(false);
    _openedLight = false;
    _light = false;
    _switching = true;
    final link = await _askLink();
    if (!mounted) return;
    if (link == null) {
      // No answer: this lesson stays light.
      _light = true;
      _lineFailed = 2;
      _switching = false;
      return;
    }
    await _swapTo(await _source(link), link: link);
  }

  /// A lesson that opened light goes up as soon as the line shows it can; one
  /// the line has failed waits until it is steady, and goes up only once.
  void _watchLine(_Video c) {
    final news = _line.look(c.value, LineWatch.clock(), wanted: c.wanted);
    switch (news) {
      case null:
        break;
      case LineNews.dry || LineNews.slow:
        _lineIsWeak(news);
      case LineNews.fast:
        _openedLight ? _lineIsGood() : widget.onWeakLine?.call(false);
      case LineNews.steady:
        if (_light && _lineFailed == 1) _lineIsGood();
    }
  }

  bool _canMoveToPhoneCopy(Object? error) =>
      !_phone &&
      !_light &&
      widget.phoneLinkSource != null &&
      R2Playback.cannotDecode(error);

  /// This phone cannot decode the full size: the phone copy, at the same
  /// place. False when [error] says something else, or this already is the
  /// copy.
  Future<bool> _toPhoneCopy(Object? error) async {
    if (!_canMoveToPhoneCopy(error)) return false;
    AppLogger.I.w('Video: this phone could not decode the full size');
    _phone = true;
    _switching = true;
    _r2Failures.clear();
    if (R2Playback.neverDecodes(error)) widget.onPhoneCopy?.call();
    final link = await _askLink();
    if (!mounted) return true;
    await _swapTo(await _source(link), link: link);
    return true;
  }

  /// Our own server's copy stopped mid-lesson: the phone copy if this phone
  /// cannot decode the full size, else the failure view.
  Future<void> _failedOnTheServer(String? error) async {
    if (await _toPhoneCopy(error) || !mounted) return;
    setState(() => _failed = true);
    widget.onError?.call();
  }

  Future<void> _open() async {
    final url = Uri.tryParse(widget.embed.playbackUrl);
    // `Uri.tryParse` accepts a bare path and returns a valid *relative* Uri,
    // so a null check alone let `/api/v1/...` through to AVPlayer/ExoPlayer,
    // which cannot open it and reports nothing useful. Require a real origin.
    if (url == null || !url.hasScheme || !url.hasAuthority) {
      setState(() {
        _loading = false;
        _failed = true;
      });
      return;
    }
    _proxy = url;
    _clock.start();
    // R2 first when the server offers it (milestone 75); the proxy otherwise.
    var link = widget.embed.isProxied ? await _askLink() : null;
    if (link == null && _light) {
      // No light copy yet (it is being made now): start on what there is.
      _light = _openedLight = false;
      link = await _askLink();
    }
    if (!mounted) return;
    _link = link;
    final c = await _source(link);
    if (!mounted) return;
    _line.loads(LineWatch.clock());
    _controller = c;
    c.addListener(_onTick);
    _startWatch();
    try {
      await c.initialize();
      // Gone, or on the light copy already: this one took too long.
      if (c != _controller) return;
      // Diagnostics, without the URL: how long the server takes to give the
      // player enough of the file to start. The server half of this is
      // docs/mobile/BACKEND_VIDEO_STREAMING.md.
      AppLogger.I.i('Video: ready after ${_clock.elapsedMilliseconds} ms '
          '(${link != null ? "r2" : "proxy"})');
      if (widget.startAtSeconds > 3) {
        await c.seekTo(Duration(seconds: widget.startAtSeconds));
      }
      if (_speed != 1) await c.setPlaybackSpeed(_speed);
      // Behind a cover the student starts it; otherwise it starts at once.
      if (!_coverUp) {
        await c.play();
        _markPlaying();
      }
      _opened = true;
      setState(() => _loading = false);
    } on Object catch (e) {
      // Never surface the URL in an error — it is a video credential. The
      // exception type and message are safe and are what identify a 401, a
      // 404 or an undecodable response.
      AppLogger.I.e('Native player failed to initialise: $e');
      if (c != _controller) return;
      if (await _toPhoneCopy(e)) return;
      if (_link != null) {
        await _r2Failed('e_init');
        return;
      }
      setState(() {
        _loading = false;
        _failed = true;
      });
      widget.onError?.call();
    }
  }

  /// The line from the start, R2 from the first video that opens: until then
  /// [_open] handles every failure itself.
  void _startWatch() {
    _r2Watch ??= Timer.periodic(const Duration(seconds: 1), (t) {
      final now = _controller;
      if (!mounted || now == null) return;
      // Android tells how much has arrived only when asked for the place, and
      // nobody asks while the lesson waits behind its cover.
      if (_light && !now.value.isPlaying) {
        now.position.then((_) {}, onError: (Object _) {});
      }
      _watchLine(now);
      if (_opened && t.tick % 5 == 0) _watchR2(now);
    });
  }

  /// Swaps to a fresh R2 link at the same place, before this one expires.
  Future<void> _refreshLink() async {
    _switching = true;
    final link = await _askLink();
    if (!mounted) return;
    if (link == null) {
      // R2 switched off, or no answer: the old way for the rest of the lesson.
      await _fallBack('expired');
      return;
    }
    await _swapTo(await _source(link), link: link);
  }

  /// R2 failed (an error, or a link that never opened): a fresh link, and only
  /// after [R2Playback.tries] failures within [R2Playback.failureWindow] the
  /// proxy, named after the first of them.
  Future<void> _r2Failed(String why) async {
    final now = LineWatch.clock();
    _r2Failures
      ..removeWhere((f) => now.difference(f.$1) >= R2Playback.failureWindow)
      ..add((now, why));
    if (_r2Failures.length >= R2Playback.tries) {
      await _fallBack(_r2Failures.first.$2);
      return;
    }
    await _freshLink(why);
  }

  /// A fresh R2 link at the same place (a failure, or a slow line).
  Future<void> _freshLink(String why) async {
    _switching = true;
    _freshAt = LineWatch.clock();
    final link = await _askLink();
    if (!mounted) return;
    if (link == null) {
      // R2 switched off, or no answer: the old way for the rest of the lesson.
      await _fallBack(why);
      return;
    }
    await _swapTo(await _source(link), link: link);
  }

  /// R2 failed: the proxy for the rest of this lesson, telling the server why.
  Future<void> _fallBack(String why) async {
    if (_proxy == null) return;
    _switching = true;
    AppLogger.I.w('Video: R2 failed ($why), playing from the server');
    final next = await _source(null, why: why);
    if (!mounted) return;
    await _swapTo(next, link: null);
  }

  /// Opens [next] at the place the student is now, keeps playing if they were,
  /// then retires the old player. A failure here on R2 falls back; on the
  /// proxy it shows the error view.
  Future<void> _swapTo(
    _Video next, {
    required VideoLink? link,
  }) async {
    final old = _controller;
    final began = LineWatch.clock();
    try {
      // A fresh R2 link that never opens has failed (R2 holding the line open).
      await (link != null
          ? next.initialize().timeout(R2Playback.openLimit)
          : next.initialize());
      if (!mounted) {
        await next.dispose();
        return;
      }
      // The last place seen while healthy, not `old.value.position`: after an
      // error video_player has already reset that to zero.
      final at = _lastPosition > Duration.zero
          ? _lastPosition
          : Duration(
              seconds: widget.startAtSeconds > 3 ? widget.startAtSeconds : 0,
            );
      await next.seekTo(at);
      // A new controller starts at 1x; the student's speed carries over
      // (milestone 75: a reload keeps speed and place).
      if (_speed != 1) await next.setPlaybackSpeed(_speed);
      // The student may have left while it opened: this player is nobody's,
      // so it must not start (its sound would carry on behind the app).
      if (!mounted) {
        await next.dispose();
        return;
      }
      // As the student wants it now: they may have pressed Play, or paused,
      // while it opened. Before the first successful open there is nothing to
      // keep: start playing at the resume point, as [_open] would have.
      if (_opened ? _controller?.wanted ?? _wantedBefore : !_coverUp) {
        await next.play();
      }
      if (!mounted) {
        await next.dispose();
        return;
      }
      old?.removeListener(_onTick);
      await old?.pause();
      _line.loads(began);
      next.addListener(_onTick);
      _opened = true;
      setState(() {
        _controller = next;
        _link = link;
        _stuckSince = null;
        _loading = false;
        _failed = false;
      });
      _switching = false;
      // After the frame, so the controls have moved to the new player.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (old != null && old != _controller) old.dispose();
      });
    } on Object catch (e) {
      AppLogger.I.e('Native player failed to switch source: $e');
      // Disposing a player that never opened can wait on that open forever: let
      // it go in the background, the retry must go on.
      if (next != _controller) {
        next.dispose().then((_) {}, onError: (Object _) {});
      }
      if (!mounted) return;
      if (await _toPhoneCopy(e)) return;
      if (link != null) {
        await _r2Failed('e_refresh');
        return;
      }
      // Neither R2 nor our server: stop watching the link, or each tick would
      // start all over (2026-12-24).
      _link = null;
      _switching = false;
      setState(() {
        _loading = false;
        _failed = true;
      });
      widget.onError?.call();
    }
  }

  /// R2 upkeep on every tick: an error counts as a failure, a lesson stuck with
  /// nothing arriving gets a fresh link now and then (it had opened, so R2
  /// answers: the line, which our server would not make faster), and a link near
  /// its expiry is swapped for a fresh one. True when a swap started.
  bool _watchR2(_Video c) {
    final link = _link;
    if (link == null || _switching) return false;
    if (c.value.hasError) {
      final error = c.value.errorDescription;
      if (_canMoveToPhoneCopy(error)) {
        _toPhoneCopy(error);
      } else {
        _r2Failed('error');
      }
      return true;
    }
    final now = LineWatch.clock();
    final v = c.value;
    // The player's word is not enough: an iPhone says "buffering" and plays on,
    // and a slow line still brings something, of which a second player would
    // take half.
    final here =
        (v.position, v.buffered.isEmpty ? Duration.zero : v.buffered.last.end);
    final stuck = v.isBuffering && c.wanted && here == _seen;
    _seen = here;
    if (stuck) {
      final since = _stuckSince ??= now;
      final fresh = _freshAt;
      if (now.difference(since) >= R2Playback.stallLimit &&
          (fresh == null ||
              now.difference(fresh) >= R2Playback.freshLinkEvery)) {
        _freshLink('stall');
        return true;
      }
    } else {
      _stuckSince = null;
    }
    if (R2Playback.needsRefresh(link.expiresAt, now)) {
      _refreshLink();
      return true;
    }
    return false;
  }

  void _onTick() {
    final c = _controller;
    // Until the first open succeeds, [_open] handles every failure itself.
    if (c == null || !_opened) return;
    // Place and play state only while healthy: an error resets both, and a
    // swap needs them as they were.
    if (c.value.isInitialized && !c.value.hasError) {
      _lastPosition = c.value.position;
      final playing = c.value.isPlaying;
      if (playing != _seeded) {
        _seeded = playing;
        widget.onPlayingChanged?.call(playing);
      }
    }

    _watchLine(c);
    if (_watchR2(c)) return;
    // The old player may report the error that started a swap; the swap
    // decides what happens next.
    if (_switching) return;

    // Checked before isInitialized: on an error video_player replaces the
    // value with one that is not initialised and sits at zero, so a check
    // after it never saw a mid-lesson failure.
    if (c.value.hasError && !_failed) {
      _failedOnTheServer(c.value.errorDescription);
      return;
    }
    if (!c.value.isInitialized) return;

    if (!_loggedFirstFrame &&
        c.value.isPlaying &&
        !c.value.isBuffering &&
        c.value.position > Duration.zero) {
      _loggedFirstFrame = true;
      AppLogger.I
          .i('Video: first frame after ${_clock.elapsedMilliseconds} ms');
    }

    widget.onPositionChanged?.call(
      c.value.position.inSeconds,
      c.value.duration.inSeconds,
    );
    widget.handle?._changed();
    if (c.value.position >= c.value.duration &&
        c.value.duration > Duration.zero) {
      widget.onEnded?.call();
    }
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) return;
    _wantedBefore = false;
    _controller?.pause();
  }

  void _listenToGuard() {
    _guardSub = widget.screenGuard.events.listen((e) {
      if (!mounted) return;
      if (e.type.blocksPlayback) {
        _wantedBefore = false;
        _controller?.pause();
        setState(() => _blockedBy = e.type);
      } else if (e.type.clearsBlock) {
        setState(() => _blockedBy = null);
      }
    });
  }

  void _startWatermarkDrift() {
    void schedule() {
      _watermarkTimer = Timer(Duration(seconds: 20 + _rng.nextInt(11)), () {
        if (!mounted) return;
        setState(() {
          _wmPrimary = _randomAlignment(top: true);
          _wmSecondary = _randomAlignment(top: false);
        });
        schedule();
      });
    }

    schedule();
  }

  Alignment _randomAlignment({required bool top}) {
    final x = -0.75 + _rng.nextDouble() * 1.5;
    final y =
        top ? -0.85 + _rng.nextDouble() * 0.35 : 0.5 + _rng.nextDouble() * 0.35;
    return Alignment(x, y);
  }

  /// The student pressed Play on the cover.
  Future<void> _start() async {
    final c = _controller;
    if (c == null) return;
    setState(() => _coverUp = false);
    await c.play();
    _markPlaying();
  }

  /// Known to be playing from the moment it starts, not from the next
  /// position update: a swap in the first half second must carry on playing
  /// (and at the student's speed), and the heartbeat must count from here.
  void _markPlaying() {
    if (_seeded) return;
    _seeded = true;
    widget.onPlayingChanged?.call(true);
  }

  /// To [at], playing (a question chip, "Whole video").
  Future<void> _jump(Duration at, {bool play = true}) async {
    final c = _controller;
    if (c == null || !c.value.isInitialized) return;
    if (_coverUp) setState(() => _coverUp = false);
    await c.seekTo(at);
    _lastPosition = at;
    if (play && !c.value.isPlaying) {
      await c.play();
      _markPlaying();
    }
    widget.handle?._changed();
  }

  Future<void> _setSpeed(double speed) async {
    final next = PlayerSpeed.valid(speed);
    setState(() => _speed = next);
    await _controller?.setPlaybackSpeed(next);
    widget.onSpeedChanged?.call(next);
    widget.handle?._changed();
  }

  @override
  void didUpdateWidget(covariant SecureNativePlayer old) {
    super.didUpdateWidget(old);
    if (old.handle != widget.handle) {
      if (old.handle?._state == this) old.handle?._state = null;
      widget.handle?._state = this;
    }
  }

  @override
  void dispose() {
    if (widget.handle?._state == this) widget.handle?._state = null;
    WidgetsBinding.instance.removeObserver(this);
    _watermarkTimer?.cancel();
    _r2Watch?.cancel();
    _guardSub?.cancel();
    // Stop the sound first, then let go of the player once this frame has
    // dropped its picture, so nothing still draws a released video.
    final c = _controller;
    _controller = null;
    if (c != null) {
      c.removeListener(_onTick);
      c.pause().catchError((Object _) {});
      WidgetsBinding.instance.addPostFrameCallback((_) => c.dispose());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = _controller;
    final ready = c != null && c.value.isInitialized && !_failed;
    return ColoredBox(
      color: Colors.black,
      child: Stack(
        fit: StackFit.expand,
        children: [
          if (ready)
            Center(
              child: AspectRatio(
                aspectRatio: c.value.aspectRatio,
                child: VideoPlayer(c),
              ),
            ),

          // Until the first frame: the lesson's poster, so the wait looks like
          // the video arriving rather than a black screen.
          if (_loading && widget.poster != null)
            Image(
              image: widget.poster!,
              fit: BoxFit.contain,
              gaplessPlayback: true,
            ),

          if (ready && _blockedBy == null && !_coverUp)
            TurnFade(
              turning: widget.turning,
              child: _Controls(
                controller: c,
                title: widget.title,
                speed: _speed,
                onSpeed: _setSpeed,
              ),
            ),

          if (ready && _blockedBy == null && _coverUp)
            _Cover(
              cover: widget.cover!,
              poster: widget.poster,
              resumeAt: widget.startAtSeconds > 3
                  ? Duration(seconds: widget.startAtSeconds)
                  : null,
              onPlay: _start,
            ),

          // Above the video, below nothing. Present in fullscreen because this
          // widget IS the fullscreen surface.
          IgnorePointer(
            child: WatermarkLayer(
              text: widget.watermark,
              primary: _wmPrimary,
              secondary: _wmSecondary,
            ),
          ),

          if (_loading) const _LoadingIndicator(),

          if (_failed)
            _NativePlayerError(onRetry: widget.onRetry, phoneCopy: _phone),

          if (_blockedBy != null) CaptureBlockPanel(type: _blockedBy!),
        ],
      ),
    );
  }
}

/// Transport controls for the native player.
///
/// Hand-rolled rather than `chewie`, which ships a share/options affordance in
/// some configurations — and nothing in or around this player may offer to
/// share.
///
/// Shaped by three things students hit in the previous version:
///
/// * **The seek bar was a 4-pixel strip**, grabbable only exactly on the line
///   and 8 px from the bottom of the screen. In fullscreen that is inside the
///   iPhone's home-indicator zone, where a sideways swipe switches apps, so
///   trying to scrub sent the student out of the app. The bar is now a 44 pt
///   target, and the whole layer sits inside a [SafeArea], clear of the notch
///   and the home indicator in either orientation.
/// * **No way to skip.** ±10 s buttons either side of play; a double tap on the
///   left or right of the video does the same.
/// * **No sign of buffering** once playing. A stall now shows a spinner rather
///   than looking frozen.
class _Controls extends StatefulWidget {
  const _Controls({
    required this.controller,
    required this.speed,
    required this.onSpeed,
    this.title,
  });

  final VideoPlayerController controller;
  final String? title;
  final double speed;
  final ValueChanged<double> onSpeed;

  @override
  State<_Controls> createState() => _ControlsState();
}

class _ControlsState extends State<_Controls> {
  bool _visible = true;
  bool _wasPlaying = false;
  Timer? _hide;

  /// Seek-bar position (0 to 1) while the student is dragging; null otherwise.
  double? _scrub;

  /// Which "10 s" badge a double tap is showing: -1 back, 1 forward, 0 none.
  int _skipBadge = 0;
  Timer? _skipBadgeTimer;

  VideoPlayerController get _c => widget.controller;

  @override
  void initState() {
    super.initState();
    _wasPlaying = _c.value.isPlaying;
    _c.addListener(_onValue);
    _scheduleHide();
  }

  @override
  void didUpdateWidget(covariant _Controls old) {
    super.didUpdateWidget(old);
    if (old.controller != widget.controller) {
      old.controller.removeListener(_onValue);
      widget.controller.addListener(_onValue);
    }
  }

  @override
  void dispose() {
    _c.removeListener(_onValue);
    _hide?.cancel();
    _skipBadgeTimer?.cancel();
    super.dispose();
  }

  /// The clock, seek bar and buffering state need every position tick, and
  /// the controls should come back the moment playback pauses.
  void _onValue() {
    if (!mounted) return;
    final playing = _c.value.isPlaying;
    if (playing != _wasPlaying) {
      _wasPlaying = playing;
      if (playing) {
        _scheduleHide();
      } else {
        _hide?.cancel();
        _visible = true;
      }
    }
    setState(() {});
  }

  /// Hide after 4 s of playback — never while paused or mid-drag, when the
  /// student is plainly looking at the controls.
  void _scheduleHide() {
    _hide?.cancel();
    if (!_c.value.isPlaying || _scrub != null) return;
    _hide = Timer(const Duration(seconds: 4), () {
      if (mounted && _c.value.isPlaying && _scrub == null) {
        setState(() => _visible = false);
      }
    });
  }

  void _poke() {
    if (!_visible) setState(() => _visible = true);
    _scheduleHide();
  }

  void _toggle() {
    setState(() => _visible = !_visible);
    if (_visible) _scheduleHide();
  }

  Future<void> _playPause() async {
    if (_c.value.isPlaying) {
      await _c.pause();
    } else {
      // At the end, play means "watch it again".
      final v = _c.value;
      if (v.duration > Duration.zero && v.position >= v.duration) {
        await _c.seekTo(Duration.zero);
      }
      await _c.play();
    }
    _poke();
  }

  Future<void> _skip(int direction) async {
    final v = _c.value;
    await _c.seekTo(
      PlayerSeek.by(v.position, PlayerSeek.skip * direction, v.duration),
    );
    _poke();
  }

  void _doubleTapSkip(int direction) {
    _skip(direction);
    _skipBadgeTimer?.cancel();
    setState(() => _skipBadge = direction);
    _skipBadgeTimer = Timer(const Duration(milliseconds: 700), () {
      if (mounted) setState(() => _skipBadge = 0);
    });
  }

  // The seek happens once, on release, not on every drag update. Each seek is
  // a new Range request through the Drive proxy; seeking continuously while
  // the finger moves would queue dozens of them and make the video slower to
  // resume, which is the opposite of the point.
  void _scrubStart(double f) {
    _hide?.cancel();
    setState(() {
      _scrub = f;
      _visible = true;
    });
  }

  void _scrubUpdate(double f) => setState(() => _scrub = f);

  Future<void> _scrubEnd() async {
    final f = _scrub;
    setState(() => _scrub = null);
    if (f != null) await _c.seekTo(PlayerSeek.at(f, _c.value.duration));
    _scheduleHide();
  }

  void _scrubCancel() {
    setState(() => _scrub = null);
    _scheduleHide();
  }

  Future<void> _tapSeek(double f) async {
    await _c.seekTo(PlayerSeek.at(f, _c.value.duration));
    _poke();
  }

  static String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final v = _c.value;
    final duration = v.duration;
    final ms = duration.inMilliseconds;
    final scrub = _scrub;
    final played = scrub ?? (ms > 0 ? v.position.inMilliseconds / ms : 0.0);
    var bufferedMs = 0;
    for (final r in v.buffered) {
      if (r.end.inMilliseconds > bufferedMs) bufferedMs = r.end.inMilliseconds;
    }
    final buffered = ms > 0 ? bufferedMs / ms : 0.0;
    final shown = scrub == null ? v.position : PlayerSeek.at(scrub, duration);
    final buffering = v.isBuffering && scrub == null;

    return Stack(
      fit: StackFit.expand,
      children: [
        // The tap surface: a single tap shows or hides the controls, a double
        // tap on either side skips 10 s. It is deliberately a sibling of the
        // buttons, not their parent — a double-tap detector wrapping them
        // would hold every button press back by the double-tap timeout.
        Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              flex: 2,
              child: _TapZone(
                onTap: _toggle,
                onDoubleTap: () => _doubleTapSkip(-1),
              ),
            ),
            Expanded(child: _TapZone(onTap: _toggle)),
            Expanded(
              flex: 2,
              child: _TapZone(
                onTap: _toggle,
                onDoubleTap: () => _doubleTapSkip(1),
              ),
            ),
          ],
        ),

        if (_skipBadge != 0)
          IgnorePointer(
            child: Align(
              alignment: Alignment(_skipBadge * 0.6, 0),
              child: _SkipBadge(forward: _skipBadge > 0),
            ),
          ),

        // A stall with the controls hidden still has to say so.
        if (buffering && !_visible) const IgnorePointer(child: _Spinner()),

        IgnorePointer(
          ignoring: !_visible,
          child: AnimatedOpacity(
            opacity: _visible ? 1 : 0,
            duration: const Duration(milliseconds: 200),
            child: Stack(
              fit: StackFit.expand,
              children: [
                // Legibility scrim. Visual only: a DecoratedBox claims every
                // tap inside it, which would starve the tap surface below.
                const IgnorePointer(
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Color(0x99000000),
                          Color(0x00000000),
                          Color(0x00000000),
                          Color(0xB3000000),
                        ],
                        stops: [0, 0.28, 0.62, 1],
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  minimum: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                  child: Stack(
                    children: [
                      Align(
                        alignment: Alignment.topCenter,
                        child: Padding(
                          // Clears the screen's own back and fullscreen
                          // buttons in the top corners.
                          padding: const EdgeInsets.fromLTRB(56, 6, 56, 0),
                          child: _TitleBar(title: widget.title),
                        ),
                      ),
                      Center(
                        child: scrub != null
                            // While dragging, the target time is what matters.
                            ? Text(
                                '${_fmt(shown)} / ${_fmt(duration)}',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w700,
                                  fontFeatures: [FontFeature.tabularFigures()],
                                ),
                              )
                            : Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  _RoundButton(
                                    icon: Icons.replay_10_rounded,
                                    diameter: 52,
                                    label: 'Back 10 seconds',
                                    onTap: () => _skip(-1),
                                  ),
                                  const SizedBox(width: 28),
                                  if (buffering)
                                    const SizedBox(
                                      width: 72,
                                      height: 72,
                                      child: _Spinner(),
                                    )
                                  else
                                    _RoundButton(
                                      icon: v.isPlaying
                                          ? Icons.pause_rounded
                                          : Icons.play_arrow_rounded,
                                      diameter: 72,
                                      label: v.isPlaying ? 'Pause' : 'Play',
                                      onTap: _playPause,
                                      brand: true,
                                    ),
                                  const SizedBox(width: 28),
                                  _RoundButton(
                                    icon: Icons.forward_10_rounded,
                                    diameter: 52,
                                    label: 'Forward 10 seconds',
                                    onTap: () => _skip(1),
                                  ),
                                ],
                              ),
                      ),
                      Align(
                        alignment: Alignment.bottomCenter,
                        child: Row(
                          children: [
                            _Clock(_fmt(shown), emphasised: scrub != null),
                            Expanded(
                              child: _SeekBar(
                                played: played.clamp(0.0, 1.0).toDouble(),
                                buffered: buffered.clamp(0.0, 1.0).toDouble(),
                                active: scrub != null,
                                onStart: _scrubStart,
                                onUpdate: _scrubUpdate,
                                onEnd: _scrubEnd,
                                onCancel: _scrubCancel,
                                onTap: _tapSeek,
                              ),
                            ),
                            _Clock(_fmt(duration)),
                            const SizedBox(width: 6),
                            _SpeedPill(
                              speed: widget.speed,
                              onSelected: (s) {
                                widget.onSpeed(s);
                                _poke();
                              },
                              onOpen: () => _hide?.cancel(),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TapZone extends StatelessWidget {
  const _TapZone({required this.onTap, this.onDoubleTap});

  final VoidCallback onTap;
  final VoidCallback? onDoubleTap;

  @override
  Widget build(BuildContext context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        onDoubleTap: onDoubleTap,
        child: const SizedBox.expand(),
      );
}

/// A seek bar you can actually hit: a 44 pt tall target around a 4 pt track.
class _SeekBar extends StatelessWidget {
  const _SeekBar({
    required this.played,
    required this.buffered,
    required this.active,
    required this.onStart,
    required this.onUpdate,
    required this.onEnd,
    required this.onCancel,
    required this.onTap,
  });

  final double played;
  final double buffered;
  final bool active;
  final ValueChanged<double> onStart;
  final ValueChanged<double> onUpdate;
  final VoidCallback onEnd;
  final VoidCallback onCancel;
  final ValueChanged<double> onTap;

  /// Room at each end for the thumb, so it is never clipped at 0 or 100%.
  static const _inset = 12.0;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, box) {
        final track = (box.maxWidth - 2 * _inset).clamp(1.0, 1e9).toDouble();
        double at(double dx) => ((dx - _inset) / track).clamp(0.0, 1.0);
        return Semantics(
          slider: true,
          value: '${(played * 100).round()}%',
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: (d) => onStart(at(d.localPosition.dx)),
            onHorizontalDragUpdate: (d) => onUpdate(at(d.localPosition.dx)),
            onHorizontalDragEnd: (_) => onEnd(),
            onHorizontalDragCancel: onCancel,
            onTapUp: (d) => onTap(at(d.localPosition.dx)),
            child: SizedBox(
              height: 44,
              child: CustomPaint(
                size: Size.infinite,
                painter: _SeekPainter(
                  played: played,
                  buffered: buffered,
                  active: active,
                  inset: _inset,
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _SeekPainter extends CustomPainter {
  _SeekPainter({
    required this.played,
    required this.buffered,
    required this.active,
    required this.inset,
  });

  final double played;
  final double buffered;
  final bool active;
  final double inset;

  @override
  void paint(Canvas canvas, Size size) {
    final h = active ? 6.0 : 4.0;
    final y = size.height / 2;
    final w = size.width - 2 * inset;
    RRect bar(double f) => RRect.fromLTRBR(
          inset,
          y - h / 2,
          inset + w * f,
          y + h / 2,
          Radius.circular(h / 2),
        );
    canvas.drawRRect(bar(1), Paint()..color = const Color(0x33FFFFFF));
    canvas.drawRRect(bar(buffered), Paint()..color = const Color(0x66FFFFFF));
    // The brand's blue, lit towards the playhead (the video is dark in both
    // modes, so the dark-mode tokens).
    final playedRect = bar(played);
    canvas.drawRRect(
      playedRect,
      Paint()
        ..shader = LinearGradient(
          colors: [Brand.blue, AppTokens.dark.primary],
        ).createShader(playedRect.outerRect.inflate(1)),
    );
    canvas.drawCircle(
      Offset(inset + w * played, y),
      active ? 10 : 7,
      Paint()..color = Colors.white,
    );
  }

  @override
  bool shouldRepaint(_SeekPainter old) =>
      old.played != played || old.buffered != buffered || old.active != active;
}

class _RoundButton extends StatelessWidget {
  const _RoundButton({
    required this.icon,
    required this.diameter,
    required this.label,
    required this.onTap,
    this.brand = false,
  });

  final IconData icon;
  final double diameter;
  final String label;
  final VoidCallback onTap;

  /// The play button: the brand's blue, glowing a little.
  final bool brand;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: brand
                ? LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [AppTokens.dark.primary, Brand.blue],
                  )
                : null,
            color: brand ? null : Colors.black.withValues(alpha: 0.38),
            border: Border.all(
              color: Colors.white.withValues(alpha: brand ? 0.35 : 0.18),
            ),
            boxShadow: brand
                ? [
                    BoxShadow(
                      color: Brand.blue.withValues(alpha: 0.55),
                      blurRadius: 24,
                    ),
                  ]
                : null,
          ),
          child: Material(
            type: MaterialType.transparency,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: onTap,
              child: SizedBox(
                width: diameter,
                height: diameter,
                child: Icon(icon, color: Colors.white, size: diameter * 0.55),
              ),
            ),
          ),
        ),
      );
}

/// The title over the video, with the Loay mark (its dark-mode version: the
/// video is dark whatever the app's mode).
class _TitleBar extends StatelessWidget {
  const _TitleBar({this.title});

  final String? title;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Image.asset(
            'assets/images/loay-logo-128-dark.webp',
            height: 22,
            excludeFromSemantics: true,
          ),
          if (title != null) ...[
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                title!,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ],
      );
}

/// "1x": the speed, which opens the choices (the website's six).
class _SpeedPill extends StatelessWidget {
  const _SpeedPill({
    required this.speed,
    required this.onSelected,
    required this.onOpen,
  });

  final double speed;
  final ValueChanged<double> onSelected;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) => Material(
        // Its own surface: the player may sit outside a Scaffold.
        type: MaterialType.transparency,
        child: _menu(),
      );

  Widget _menu() => PopupMenuButton<double>(
        tooltip: 'Playback speed',
        initialValue: speed,
        onOpened: onOpen,
        onSelected: onSelected,
        color: AppTokens.dark.surface,
        position: PopupMenuPosition.over,
        itemBuilder: (_) => [
          for (final s in PlayerSpeed.choices)
            PopupMenuItem<double>(
              value: s,
              height: 44,
              child: Row(
                children: [
                  SizedBox(
                    width: 22,
                    child: s == speed
                        ? Icon(
                            Icons.check_rounded,
                            size: 18,
                            color: AppTokens.dark.primary,
                          )
                        : null,
                  ),
                  const SizedBox(width: 8),
                  Text(
                    s == 1 ? 'Normal' : PlayerSpeed.label(s),
                    style: TextStyle(
                      color: AppTokens.dark.text,
                      fontWeight:
                          s == speed ? FontWeight.w700 : FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
        ],
        // A 44 pt target that keeps its own size: a Container with an
        // alignment would stretch to the whole player and push the seek bar
        // up over the buttons.
        child: SizedBox(
          height: 44,
          child: Align(
            widthFactor: 1,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: speed == 1
                    ? Colors.black.withValues(alpha: 0.38)
                    : Brand.blue.withValues(alpha: 0.85),
                borderRadius: BorderRadius.circular(999),
                border: Border.all(color: Colors.white.withValues(alpha: 0.25)),
              ),
              child: Text(
                PlayerSpeed.label(speed),
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 12.5,
                  fontWeight: FontWeight.w700,
                  fontFeatures: [FontFeature.tabularFigures()],
                ),
              ),
            ),
          ),
        ),
      );
}

class _SkipBadge extends StatelessWidget {
  const _SkipBadge({required this.forward});

  final bool forward;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.black.withValues(alpha: 0.55),
          borderRadius: BorderRadius.circular(999),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              forward ? Icons.forward_10_rounded : Icons.replay_10_rounded,
              color: Colors.white,
              size: 22,
            ),
            const SizedBox(width: 6),
            Text(
              forward ? '+10 s' : '−10 s',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      );
}

class _Clock extends StatelessWidget {
  const _Clock(this.text, {this.emphasised = false});

  final String text;
  final bool emphasised;

  @override
  Widget build(BuildContext context) => Text(
        text,
        style: TextStyle(
          color: emphasised ? AppTokens.dark.primary : Colors.white,
          fontSize: 12.5,
          fontWeight: FontWeight.w600,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      );
}

class _Spinner extends StatelessWidget {
  const _Spinner();

  @override
  Widget build(BuildContext context) => const Center(
        child: SizedBox(
          width: 44,
          height: 44,
          child: BrandLoader(color: Colors.white),
        ),
      );
}

class _LoadingIndicator extends StatelessWidget {
  const _LoadingIndicator();

  @override
  Widget build(BuildContext context) => const ColoredBox(
        color: Color(0x66000000),
        child: Center(
          child: Column(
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
        ),
      );
}

class _NativePlayerError extends StatelessWidget {
  const _NativePlayerError({this.onRetry, this.phoneCopy = false});

  final VoidCallback? onRetry;

  /// The copy for this phone failed: most often it is still being made (the
  /// server makes it as soon as a phone asks).
  final bool phoneCopy;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  color: Colors.white70,
                  size: 36,
                ),
                const SizedBox(height: 12),
                const Text(
                  'This video could not be played.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: Colors.white, fontSize: 15),
                ),
                const SizedBox(height: 4),
                Text(
                  phoneCopy
                      ? 'It may still be being prepared for your phone. Try again in a few minutes, or watch it on a computer now.'
                      : 'Check your connection and try again.',
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: 16),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.white,
                      side: const BorderSide(color: Colors.white54),
                    ),
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh_rounded, size: 18),
                    label: const Text('Try again'),
                  ),
                ],
              ],
            ),
          ),
        ),
      );
}

/// What the cover before Play says, as the website's: the course, the video,
/// and its topic.
class PlayerCover {
  const PlayerCover({required this.title, this.eyebrow, this.subtitle});

  /// The course ("IGCSE Maths 4MA1 - Group A").
  final String? eyebrow;
  final String title;

  /// The topic ("Circles").
  final String? subtitle;
}

/// Lets the screen around a [SecureNativePlayer] drive it and follow it:
/// jump to a question, change the speed, light the question playing.
/// Attached by the player while it is on screen.
class PlayerHandle extends ChangeNotifier {
  _SecureNativePlayerState? _state;

  /// Where the video is (the last healthy place).
  Duration get position => _state?._lastPosition ?? Duration.zero;

  bool get playing => _state?._seeded ?? false;

  double get speed => _state?._speed ?? 1;

  /// To [at], and playing.
  Future<void> seekTo(Duration at) async => _state?._jump(at);

  /// Stops the picture and sound where they are, for another video on top.
  Future<void> pause() async => _state?._controller?.pause();

  Future<void> setSpeed(double speed) async => _state?._setSpeed(speed);

  void _changed() => notifyListeners();
}

/// The cover the player wears until Play: the lesson's picture dimmed under
/// the brand's wash, the course, the title, the topic, and a big Play.
class _Cover extends StatelessWidget {
  const _Cover({
    required this.cover,
    required this.onPlay,
    this.poster,
    this.resumeAt,
  });

  final PlayerCover cover;
  final ImageProvider? poster;
  final Duration? resumeAt;
  final VoidCallback onPlay;

  static String _fmt(Duration d) {
    String two(int n) => n.toString().padLeft(2, '0');
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.dark;
    return Semantics(
      button: true,
      label: 'Play ${cover.title}',
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onPlay,
        child: Stack(
          fit: StackFit.expand,
          children: [
            if (poster != null)
              Image(image: poster!, fit: BoxFit.cover, gaplessPlayback: true),
            DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    Brand.navy.withValues(alpha: 0.92),
                    const Color(0xCC071A33),
                    Brand.blue.withValues(alpha: 0.55),
                  ],
                ),
              ),
            ),
            SafeArea(
              minimum: const EdgeInsets.fromLTRB(20, 56, 20, 16),
              child: LayoutBuilder(
                builder: (context, box) {
                  final small = box.maxHeight < 220;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (cover.eyebrow != null && !small)
                        Text(
                          cover.eyebrow!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: t.onHeroMuted,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      Text(
                        cover.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: t.onHero,
                          fontSize: small ? 17 : 22,
                          fontWeight: FontWeight.w600,
                          height: 1.2,
                        ),
                      ),
                      if (cover.subtitle != null && !small)
                        Padding(
                          padding: const EdgeInsets.only(top: 4),
                          child: Text(
                            cover.subtitle!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style:
                                TextStyle(color: t.onHeroMuted, fontSize: 14),
                          ),
                        ),
                      const Spacer(),
                      Center(
                        child: _RoundButton(
                          icon: Icons.play_arrow_rounded,
                          diameter: small ? 60 : 76,
                          label: 'Play',
                          onTap: onPlay,
                          brand: true,
                        ),
                      ),
                      if (resumeAt != null) ...[
                        const SizedBox(height: 10),
                        Center(
                          child: Text(
                            'Carries on from ${_fmt(resumeAt!)}',
                            style: TextStyle(
                              color: t.onHeroMuted,
                              fontSize: 13,
                              fontFeatures: const [
                                FontFeature.tabularFigures(),
                              ],
                            ),
                          ),
                        ),
                      ],
                      const Spacer(),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
