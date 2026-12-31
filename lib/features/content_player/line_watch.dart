import 'package:video_player/video_player.dart';

/// What the player shows about the student's line. See [LineWatch].
enum LineNews {
  /// It keeps running dry: from the second stop within five minutes on, two
  /// seconds lost in all.
  dry,

  /// It has waited ten seconds in one go.
  slow,

  /// From nothing, half a minute of lesson or more arrived six times as fast
  /// as it is watched.
  fast,

  /// After trouble: it has been fast, and has given none for five minutes.
  steady,
}

/// Whether the student's line keeps up with the lesson, told from the player
/// itself.
///
/// Owner, 2026-12-31: the quality "depending on whether they can support it or
/// not, like their connection is stable or not". The website's rule, with the
/// same numbers (frontend/student-portal/src/lineWatch.ts of the site). What
/// counts is the time the student loses, not the player's word: an iPhone says
/// "buffering" as soon as it fears it will have to. A jump and the start wait
/// for data on any line, so they count only when they last.
///
/// To be called at every change and every second: a frozen player reports
/// nothing.
class LineWatch {
  /// A second that shows less than four fifths of a second of lesson, for want
  /// of data, is a stop.
  static const lookEvery = Duration(seconds: 1);
  static const short = 0.2;

  static const dryWindow = Duration(minutes: 5);
  static const dryAgain = 2.0;
  static const dryLong = 10.0;

  /// This much of the lesson at hand and no picture: the player is stuck, not
  /// the line.
  static const plenty = 10;

  /// Bad news at most this often.
  static const quiet = Duration(seconds: 30);

  /// A stop this soon after a jump is the jump's, and a look this late says
  /// nothing: the phone was asleep.
  static const jumpWaits = Duration(seconds: 2);
  static const asleep = 3.0;

  /// For the light copy, a third of the full size, this is twice what the full
  /// size needs.
  static const fast = 6;
  static const fastSeconds = 30;

  /// The time, which a test may turn.
  static DateTime Function() clock = DateTime.now;

  DateTime? _lookedAt;
  Duration _at = Duration.zero; // the place then
  bool _saidBuffering = false; // since then
  double _waited = 0; // seconds lost in one go, up to now
  final List<(DateTime, double)> _stops = []; // while playing, newest last
  bool _flowing = false; // it has moved since the last load or jump
  Duration _position = Duration.zero; // at the last call
  DateTime? _jumpedAt;
  DateTime? _toldAt;
  DateTime? _emptyAt; // when it began to load with nothing here
  DateTime? _troubleAt; // when it last stopped
  bool _wasFast = false; // since then

  /// Another file, which began to load at [began].
  void loads(DateTime began) {
    _emptyAt = began;
    _startsOver(began);
  }

  void _startsOver(DateTime now) {
    _lookedAt = now;
    _at = _position;
    _waited = 0;
    _flowing = false;
  }

  /// [wanted]: the student wants it to play. Not `v.isPlaying`: on Android a
  /// player that waits for data says it is not playing.
  LineNews? look(VideoPlayerValue v, DateTime now, {required bool wanted}) {
    if (v.hasError) return null;
    final ahead = _secondsAhead(v);
    final jumped = (v.position - _position).abs() > const Duration(seconds: 5);
    _position = v.position;
    if (jumped) {
      _startsOver(now);
      _jumpedAt = now;
      if (ahead < 1) _emptyAt = now;
    }
    final empty = _emptyAt;
    if (empty != null &&
        ahead >= fastSeconds &&
        ahead >= fast * v.playbackSpeed * _seconds(now.difference(empty))) {
      _emptyAt = null;
      _wasFast = true;
      return LineNews.fast;
    }

    _saidBuffering = _saidBuffering || v.isBuffering || !v.isInitialized;
    final before = _lookedAt ??= now;
    if (now.difference(before) < lookEvery) return null;
    final passed = _seconds(now.difference(before));
    final moved = _seconds(v.position - _at) / v.playbackSpeed;
    final lost = passed - moved;
    // Before it opens nothing plays yet, and it is the start that waits.
    final stopped = _saidBuffering &&
        ahead < plenty &&
        (wanted || !v.isInitialized) &&
        lost > short * passed &&
        passed < asleep;
    _lookedAt = now;
    _at = v.position;
    _saidBuffering = false;
    final jump = _jumpedAt;
    if (stopped &&
        _flowing &&
        (jump == null || now.difference(jump) > jumpWaits)) {
      _stops.removeWhere((s) => now.difference(s.$1) >= dryWindow);
      if (moved > 0 || _waited == 0 || _stops.isEmpty) _stops.add((now, 0));
      final (began, sum) = _stops.removeLast();
      _stops.add((began, sum + lost));
      _trouble(now);
    }
    _waited = stopped ? _waited + lost : 0;
    if (moved > 0) _flowing = true;
    if (!stopped) {
      final trouble = _troubleAt;
      return _wasFast && trouble != null && now.difference(trouble) > dryWindow
          ? LineNews.steady
          : null;
    }
    final again = _stops.skip(1).fold<double>(0, (sum, s) => sum + s.$2);
    final told = _toldAt;
    if ((told != null && now.difference(told) < quiet) ||
        (_waited < dryLong && again < dryAgain)) {
      return null;
    }
    _toldAt = now;
    _trouble(now);
    return _waited < dryLong ? LineNews.dry : LineNews.slow;
  }

  void _trouble(DateTime now) {
    _troubleAt = now;
    _wasFast = false;
  }

  static double _seconds(Duration d) => d.inMilliseconds / 1000;

  static double _secondsAhead(VideoPlayerValue v) {
    for (final r in v.buffered) {
      if (r.start <= v.position + const Duration(milliseconds: 500) &&
          v.position < r.end) {
        return _seconds(r.end - v.position);
      }
    }
    return 0;
  }
}
