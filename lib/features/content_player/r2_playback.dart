/// Rules for playing a lesson from a signed R2 link (backend milestone 75).
///
/// The server hands the app a link that plays for an hour. The player swaps to
/// a fresh link shortly before that, at the same place, and falls back to our
/// own proxy for the rest of the lesson if R2 errors or stalls, telling the
/// server why (`?proxy=1&why=`) so the fallback is counted and alerted on.
class R2Playback {
  R2Playback._();

  /// Swap to a fresh link this long before the current one expires, so a
  /// long lesson never asks R2 with a dead signature.
  static const refreshMargin = Duration(minutes: 3);

  /// Buffering this long on an R2 link counts as a stall: some players wait
  /// silently on a refused request instead of reporting an error.
  static const stallLimit = Duration(seconds: 20);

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
