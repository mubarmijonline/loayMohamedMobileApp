/// Rules for playing a lesson from a signed R2 link (backend milestone 75).
///
/// The server hands the app a link with its lifetime. The player swaps to a
/// fresh link shortly before it ends, at the same place. Owner, 2026-12-17:
/// our own proxy costs money, so only a real failure may use it. Buffering
/// after the lesson opened (a slow line) gets a fresh R2 link now and then,
/// never the proxy; an error gets fresh links, and only after [tries] failures
/// within [failureWindow] the proxy for the rest of the lesson, telling the
/// server why (`?proxy=1&why=`) so the fallback is counted and alerted on.
class R2Playback {
  R2Playback._();

  /// Swap to a fresh link this long before the current one expires, so a
  /// long lesson never asks R2 with a dead signature.
  static const refreshMargin = Duration(minutes: 3);

  /// Buffering this long on an R2 link counts as a stall: some players wait
  /// silently on a refused request instead of reporting an error.
  static const stallLimit = Duration(seconds: 20);

  /// A slow line gets a fresh link at most this often.
  static const freshLinkEvery = Duration(minutes: 2);

  /// R2 has really failed after this many failures within [failureWindow].
  static const tries = 3;
  static const failureWindow = Duration(minutes: 5);

  /// A fresh link whose player has not opened after this long has failed.
  static const openLimit = Duration(seconds: 40);

  /// Set (KvCache) once this phone has shown it cannot decode a full-size
  /// recording (2736x1824 to 2880x1920): lessons and clips then start on the
  /// phone copy. Same name as the website's, for the same meaning.
  static const phoneCopyKey = 'lm.video.needsPhoneCopy';

  /// When a lesson last proved too much for this phone's line (milliseconds,
  /// KvCache): lessons then start on the light copy, a third of the data, for a
  /// day or until the line is fast again ([LineWatch]). Same name and meaning as
  /// the website's.
  static const weakLineKey = 'lm.video.weakLine';
  static const weakLineFor = Duration(days: 1);

  static bool weakLine(int? at, DateTime now) =>
      at != null &&
      now.difference(DateTime.fromMillisecondsSinceEpoch(at)).abs() <
          weakLineFor;

  /// Whether the player failed because the phone cannot decode the picture,
  /// not because the video did not arrive (ExoPlayer: "MediaCodecVideoRenderer
  /// error ... format_supported=NO_EXCEEDS_CAPABILITIES", against "Source
  /// error"). Until 2026-12-30 this was taken for a failed R2 link: the app
  /// asked our server for the same file, which could not open either.
  static bool cannotDecode(Object? error) =>
      '$error'.contains('MediaCodecVideoRenderer');

  /// The phone itself says this picture is more than it can decode, so the
  /// next video will fail the same way: worth remembering. Without it the
  /// decoder may only have been busy (another app, a call).
  static bool neverDecodes(Object? error) =>
      '$error'.contains('format_supported=NO');

  /// [url] for the copy every phone can open (`phone`), or for the light one
  /// (`light`).
  static Uri copy(Uri url, String quality) => url.replace(
        queryParameters: {...url.queryParameters, 'quality': quality},
      );

  static bool needsRefresh(DateTime expiresAt, DateTime now) =>
      !now.isBefore(expiresAt.subtract(refreshMargin));

  /// The proxy URL, marked as a fallback with a short reason.
  ///
  /// The server keeps only letters and digits of `why`, up to 16.
  static Uri proxyFallback(Uri proxy, String why) => proxy.replace(
        queryParameters: {
          ...proxy.queryParameters,
          'proxy': '1',
          'why': why,
        },
      );
}
