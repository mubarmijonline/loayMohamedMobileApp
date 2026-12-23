/// Seek arithmetic for the native player, kept out of the widgets so it can be
/// tested without a platform video player.
class PlayerSeek {
  PlayerSeek._();

  /// How far a skip button or a double tap moves.
  static const skip = Duration(seconds: 10);

  /// [current] moved by [delta], held inside the video. While [duration] is
  /// still unknown (zero), only the start is enforced.
  static Duration by(Duration current, Duration delta, Duration duration) {
    final t = current + delta;
    if (t < Duration.zero) return Duration.zero;
    if (duration > Duration.zero && t > duration) return duration;
    return t;
  }

  /// A seek-bar position (0 to 1) as a time in the video. A drag that runs off
  /// either end is clamped.
  static Duration at(double fraction, Duration duration) => Duration(
        milliseconds:
            (fraction.clamp(0.0, 1.0) * duration.inMilliseconds).round(),
      );
}

/// Playback speeds, as the website offers them (Watch.tsx `SPEEDS`), and the
/// key the chosen one is remembered under on this device: a preference for
/// 1.5x is about how a student watches, not about one lesson.
class PlayerSpeed {
  PlayerSpeed._();

  static const choices = [0.5, 0.75, 1.0, 1.25, 1.5, 2.0];

  static const storageKey = 'player.speed';

  /// A stored or chosen value, kept to the list; anything else is 1x.
  static double valid(double? value) =>
      value != null && choices.contains(value) ? value : 1.0;

  /// "1x", "1.25x", "0.5x".
  static String label(double speed) {
    final s = speed == speed.roundToDouble()
        ? speed.toStringAsFixed(0)
        : speed.toString();
    return '${s}x';
  }

  /// Seconds of watching to credit for one heartbeat, the website's rule:
  /// how far the playhead moved forward, capped by the clock times the speed
  /// (a scrub to the end is not watching, and 2x must not halve a student's
  /// progress), and at 60.
  static int credit({
    required int advancedSeconds,
    required int wallSeconds,
    required double speed,
  }) {
    if (advancedSeconds <= 0 || wallSeconds <= 0) return 0;
    final allowed = (wallSeconds * speed).floor();
    final c = advancedSeconds < allowed ? advancedSeconds : allowed;
    return c > 60 ? 60 : c;
  }
}

/// One question of a past paper video, from the website's embed `chapters`
/// (services/paper_videos.chapters): where it starts and ends, in seconds.
class VideoChapter {
  const VideoChapter({
    required this.label,
    required this.start,
    required this.end,
    this.topic = '',
  });

  final String label;
  final double start;
  final double end;
  final String topic;

  static List<VideoChapter> listFrom(Object? raw) {
    if (raw is! List) return const [];
    double n(Object? v) => v is num ? v.toDouble() : 0;
    return [
      for (final c in raw)
        if (c is Map && (c['label'] ?? '').toString().isNotEmpty)
          VideoChapter(
            label: c['label'].toString(),
            start: n(c['start']),
            end: n(c['end']),
            topic: (c['topic'] ?? '').toString(),
          ),
    ];
  }

  /// The question playing at [position], or -1 (the website lights it).
  static int playing(List<VideoChapter> chapters, Duration position) {
    final t = position.inMilliseconds / 1000;
    for (var i = 0; i < chapters.length; i++) {
      final c = chapters[i];
      if (t >= c.start && (t < c.end || c.end <= c.start)) return i;
    }
    return -1;
  }
}

/// A question this recording gets wrong or leaves unfinished and another
/// recording solves (the embed's `elsewhere`, services/paper_videos.elsewhere):
/// its own clip opens, there is nowhere to jump to in this video.
class ElsewhereQuestion {
  const ElsewhereQuestion({
    required this.label,
    required this.code,
    this.topic = '',
  });

  final String label;

  /// The QR clip that solves it (/q/<code>).
  final String code;
  final String topic;

  static List<ElsewhereQuestion> listFrom(Object? raw) {
    if (raw is! List) return const [];
    return [
      for (final q in raw)
        if (q is Map &&
            (q['label'] ?? '').toString().isNotEmpty &&
            (q['code'] ?? '').toString().isNotEmpty)
          ElsewhereQuestion(
            label: q['label'].toString(),
            code: q['code'].toString(),
            topic: (q['topic'] ?? '').toString(),
          ),
    ];
  }
}
