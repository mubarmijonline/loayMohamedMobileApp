// The quality of a lesson by what the line can carry (owner, 2026-12-31:
// "depending on whether they can support it or not, like their connection is
// stable or not"). The same rule and numbers as the website's lineWatch.ts,
// which plays in real browsers in the site's tests.
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/features/content_player/line_watch.dart';
import 'package:loay_mohamed_elearning/features/content_player/r2_playback.dart';
import 'package:video_player/video_player.dart';

/// A player on a clock of its own: [play], [freeze] and [jump] move it on and
/// return what the watch said meanwhile.
class _Lesson {
  final watch = LineWatch();
  DateTime now = DateTime(2026, 12, 31, 20);
  double at = 0;
  double ahead = 5;

  _Lesson() {
    watch.loads(now);
  }

  /// Whether the player has opened the lesson.
  bool open = true;

  List<LineNews> _look({required bool buffering, double moves = 0}) {
    at += moves;
    final news = watch.look(
      VideoPlayerValue(
        duration: const Duration(hours: 1),
        isInitialized: open,
        // As on Android, where one that waits for data is not playing.
        isPlaying: !buffering,
        isBuffering: buffering,
        position: Duration(milliseconds: (at * 1000).round()),
        buffered: [
          DurationRange(
            Duration.zero,
            Duration(milliseconds: ((at + ahead) * 1000).round()),
          ),
        ],
      ),
      now,
      wanted: true,
    );
    return [if (news != null) news];
  }

  /// [pace]: how much of the lesson a second shows.
  List<LineNews> play(double seconds, {bool worried = false, double pace = 1}) {
    final said = <LineNews>[];
    for (var i = 0; i < seconds * 10; i++) {
      now = now.add(const Duration(milliseconds: 100));
      said.addAll(_look(buffering: worried, moves: 0.1 * pace));
      // The one-second look falls right after a tick now and then.
      if (i % 10 == 0) said.addAll(_look(buffering: worried));
    }
    return said;
  }

  /// Nothing arrives: no ticks, only the look every second.
  List<LineNews> freeze(int seconds) {
    final said = <LineNews>[];
    for (var i = 0; i < seconds; i++) {
      now = now.add(const Duration(seconds: 1));
      said.addAll(_look(buffering: true));
    }
    return said;
  }

  List<LineNews> jump(double to, {double here = 0}) {
    at = to;
    ahead = here;
    now = now.add(const Duration(milliseconds: 100));
    return _look(buffering: true);
  }
}

void main() {
  test('a lesson that runs dry twice within five minutes is too much', () {
    final l = _Lesson();
    expect(l.play(20), isEmpty);
    expect(l.freeze(5), isEmpty, reason: 'once can happen to any line');
    expect(l.play(60), isEmpty);
    expect(l.freeze(5), [LineNews.dry], reason: 'said once');
  });

  test('so is one that creeps without ever standing still', () {
    final l = _Lesson()..play(20);
    expect(l.play(4, worried: true, pace: 0.6), isEmpty);
    expect(l.play(6, worried: true, pace: 0.6), [LineNews.dry]);
    expect(l.play(40, worried: true, pace: 0.6), [LineNews.slow]);
  });

  test('twice in half an hour is not', () {
    final l = _Lesson()..play(20);
    expect(l.freeze(5), isEmpty);
    l.play(400);
    expect(l.freeze(5), isEmpty);
  });

  test('ten seconds in one go is, at the start and after a jump too', () {
    final start = _Lesson();
    expect(start.freeze(9), isEmpty);
    expect(start.freeze(4), [LineNews.slow]);
    final l = _Lesson()..play(20);
    for (final to in [600.0, 1200.0, 300.0]) {
      l.jump(to);
      expect(l.freeze(4), isEmpty, reason: 'every jump waits a little');
      l.ahead = 20;
      l.play(5);
    }
    l.jump(2400);
    expect(l.freeze(13), [LineNews.slow]);
  });

  test('so is a lesson that has not even opened after ten seconds', () {
    final l = _Lesson()..open = false;
    expect(l.freeze(9), isEmpty);
    expect(l.freeze(30), [LineNews.slow], reason: 'twice a minute at most');
    l.watch.loads(l.now); // the light copy
    expect(l.freeze(9), isEmpty);
  });

  test('an iPhone that only fears for its data is not dry', () {
    final l = _Lesson()..play(20);
    expect(l.play(120, worried: true), isEmpty);
  });

  test('half a minute from nothing in three seconds is a fast line', () {
    final l = _Lesson();
    l.ahead = 32;
    expect(l.play(2), [LineNews.fast]);
    // Slower: the same half minute after eight seconds.
    final slow = _Lesson();
    slow.play(8);
    slow.ahead = 40;
    expect(slow.play(1), isEmpty);
  });

  test('steady: fast, and five minutes without trouble', () {
    final l = _Lesson()..play(20);
    l.freeze(5);
    l.play(10);
    expect(l.freeze(5), [LineNews.dry]);
    l.watch.loads(l.now); // the light copy
    l.ahead = 40;
    expect(l.play(1), [LineNews.fast]);
    expect(l.play(200), isEmpty, reason: 'it has just failed');
    expect(l.play(100), contains(LineNews.steady));
  });

  test('a weak line is remembered for a day', () {
    final now = DateTime(2026, 12, 31, 20);
    int before(Duration d) => now.subtract(d).millisecondsSinceEpoch;
    expect(R2Playback.weakLine(null, now), isFalse);
    expect(R2Playback.weakLine(before(const Duration(hours: 20)), now), isTrue);
    expect(
      R2Playback.weakLine(before(const Duration(hours: 25)), now),
      isFalse,
    );
  });
}
