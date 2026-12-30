import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/tokens.dart';
import '../../core/env/app_env.dart';
import '../../core/error/error_mapper.dart';
import '../../core/error/failures.dart';
import '../../core/network/api_client.dart';
import '../../core/providers.dart';
import '../../core/security/playback_gate.dart';
import '../_shared/models.dart';
import '../auth/presentation/auth_controller.dart';
import 'fullscreen_turn.dart';
import 'player_seek.dart';
import 'r2_playback.dart';
import 'report_clip.dart';
import 'secure_native_player.dart';
import 'secure_web_player.dart';
import '../../core/design/brand_loader.dart';

/// A classified book's question clip, as the website's `/q/<code>` page
/// describes it (services/qr_videos.describe): the paper, the question, its
/// session and topic.
class QrClip {
  const QrClip({
    required this.code,
    required this.title,
    required this.stream,
    this.paperLine = '',
    this.heading = '',
    this.session = '',
    this.topic = '',
    this.partialNote = '',
    this.link,
  });

  final String code;
  final String title;

  /// Our own stream path (token required): the old way and the fallback.
  final String stream;
  final String paperLine;
  final String heading;
  final String session;
  final String topic;

  /// Set when the clip solves only some parts, e.g. "This video solves part
  /// (a) only." (owner, 2026-12-22); shown under the heading, as on /q.
  final String partialNote;

  /// A signed R2 link, or null when R2 is not serving this clip.
  final VideoLink? link;

  static QrClip fromJson(Map<String, dynamic> j) {
    final q = j['question'] is Map
        ? Map<String, dynamic>.from(j['question'] as Map)
        : const <String, dynamic>{};
    String text(Object? v) => (v ?? '').toString().trim();
    final title = text(j['title']);
    final heading = text(q['heading']);
    return QrClip(
      code: text(j['code']),
      title: title.isEmpty ? 'Question video' : title,
      stream: text(j['stream']),
      paperLine: text(q['paper_line']),
      heading: heading.isEmpty
          ? (title.isEmpty ? 'Question video' : title)
          : heading,
      session: text(q['session']),
      topic: text(q['topic']),
      partialNote: text(q['partial_note']),
      link: VideoLink.fromJson(j),
    );
  }
}

/// `GET /api/v1/student/qr/<code>`, through the app's own client. [phone]: its
/// link is for the copy every phone can open.
Future<QrClip> fetchQrClip(
  ApiClient client,
  String code, {
  bool phone = false,
}) async {
  final Response<dynamic> res;
  try {
    res = await client.dio.get<dynamic>(
      '${AppEnv.I.apiV1Prefix}/student/qr/${Uri.encodeComponent(code)}',
      queryParameters: {if (phone) 'quality': 'phone'},
    );
  } on DioException catch (e) {
    throw ErrorMapper.fromDio(e);
  }
  final body = res.data;
  final data = body is Map && body['data'] is Map
      ? Map<String, dynamic>.from(body['data'] as Map)
      : null;
  if (data == null) throw const ServerFailure('The video could not load.');
  return QrClip.fromJson(data);
}

final qrClipProvider = FutureProvider.autoDispose.family<QrClip, String>(
  (ref, code) => fetchQrClip(ref.read(apiClientProvider), code),
);

/// Plays a classified book's question clip (the printed QR, `/q/<code>`), as
/// the website's /q page: the question above, the clip below, from R2 with
/// our server as the fallback, the student's name drifting over it.
class QrClipPlayerScreen extends ConsumerStatefulWidget {
  const QrClipPlayerScreen({
    super.key,
    required this.code,
    this.title,
    this.place,
  });

  /// The clip's code, as printed in the book's QR (`/q/<code>`).
  final String code;

  /// Shown while the clip's details load.
  final String? title;

  /// Where it is in the classified book, when it was opened from there.
  final ClipPlace? place;

  @override
  ConsumerState<QrClipPlayerScreen> createState() => _QrClipPlayerScreenState();
}

class _QrClipPlayerScreenState extends ConsumerState<QrClipPlayerScreen>
    with FullscreenTurn {
  String? _authHeader;
  double _speed = 1;

  /// One player through a turn: the same key upright and full screen, so the
  /// video moves with its place and sound. Without it every turn opened the
  /// clip again from the start.
  final _playerKey = GlobalKey();

  /// "Report sent" stays said after a look at full screen.
  final _reportKey = GlobalKey();

  /// The first link comes with the clip's details; later ones are asked for.
  bool _usedFirstLink = false;

  @override
  void initState() {
    super.initState();
    _speed = PlayerSpeed.valid(
      double.tryParse(
        ref.read(kvCacheProvider).getString(PlayerSpeed.storageKey) ?? '',
      ),
    );
    _loadAuthHeader();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final guard = ref.read(screenGuardProvider);
      guard.enable();
      guard.bindContent('qr:${widget.code}');
    });
  }

  Future<void> _loadAuthHeader() async {
    final tokens = await ref.read(tokenStoreProvider).read();
    if (!mounted || tokens == null) return;
    setState(() => _authHeader = 'Bearer ${tokens.accessToken}');
  }

  String _watermark() {
    final u = ref.read(authControllerProvider).user;
    if (u == null) return '';
    return SecureWebPlayer.buildWatermark(
      fullName: u.name,
      phone: u.phone,
      userId: u.id,
    );
  }

  Widget _player(QrClip clip) {
    final auth = _authHeader;
    if (auth == null) {
      return const ColoredBox(
        color: Colors.black,
        child: Center(child: BrandLoader(color: Colors.white)),
      );
    }
    final origin = Uri.parse(AppEnv.I.apiBaseUrl);
    return SecureNativePlayer(
      key: ValueKey(clip.code),
      embed: ContentEmbed(
        embedUrl: '',
        provider: VideoProvider.drive,
        streamUrl: origin.resolve(clip.stream).toString(),
        apiOrigin: origin.origin,
      ),
      watermark: _watermark(),
      authHeader: auth,
      screenGuard: ref.read(screenGuardProvider),
      title: clip.heading,
      turning: turning,
      initialSpeed: _speed,
      onSpeedChanged: (s) {
        _speed = s;
        ref.read(kvCacheProvider).setString(PlayerSpeed.storageKey, '$s');
      },
      onRetry: () => ref.invalidate(qrClipProvider(widget.code)),
      // R2 first, as lessons (milestone 75): the link that came with the
      // details, then a fresh one each time it nears its hour.
      linkSource: () async {
        if (!_usedFirstLink) {
          _usedFirstLink = true;
          return clip.link;
        }
        try {
          return (await fetchQrClip(ref.read(apiClientProvider), widget.code))
              .link;
        } catch (_) {
          return null;
        }
      },
      phoneLinkSource: () async {
        try {
          final clip = await fetchQrClip(
            ref.read(apiClientProvider),
            widget.code,
            phone: true,
          );
          return clip.link;
        } catch (_) {
          return null;
        }
      },
      phoneCopy: ref.read(kvCacheProvider).getBool(R2Playback.phoneCopyKey),
      onPhoneCopy: () =>
          ref.read(kvCacheProvider).setBool(R2Playback.phoneCopyKey, true),
      freshAuth: () async {
        final tokens = await ref.read(tokenStoreProvider).read();
        return tokens == null ? null : 'Bearer ${tokens.accessToken}';
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final clip = ref.watch(qrClipProvider(widget.code));
    final permission = ref.watch(playbackPermissionProvider);
    final full = fullscreen;

    Widget videoArea(QrClip c) => Stack(
          key: _playerKey,
          fit: StackFit.expand,
          children: [
            permission.when(
              loading: () => const ColoredBox(color: Colors.black),
              error: (_, __) => const _Notice(
                icon: Icons.gpp_maybe_outlined,
                text: 'Could not verify screen protection on this device.',
              ),
              data: (perm) => perm.isAllowed
                  ? _player(c)
                  : _Notice(
                      icon: Icons.gpp_maybe_outlined,
                      text: perm.message,
                    ),
            ),
            Positioned(
              top: 8,
              right: 8,
              child: SafeArea(
                child: TurnFade(
                  turning: turning,
                  child: _CircleIcon(
                    icon: full
                        ? Icons.fullscreen_exit_rounded
                        : Icons.fullscreen_rounded,
                    label: full ? 'Exit full screen' : 'Full screen',
                    onTap: toggleFullscreen,
                  ),
                ),
              ),
            ),
            if (full)
              Positioned(
                top: 8,
                left: 8,
                child: SafeArea(
                  child: TurnFade(
                    turning: turning,
                    child: _CircleIcon(
                      icon: Icons.close_rounded,
                      label: 'Close',
                      onTap: toggleFullscreen,
                    ),
                  ),
                ),
              ),
          ],
        );

    return PopScope(
      canPop: !full,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && full) toggleFullscreen();
      },
      child: Scaffold(
        backgroundColor: AppTokens.dark.bg,
        body: clip.when(
          loading: () => _Shell(
            title: widget.title ?? 'Question video',
            child: const Center(
              child: BrandLoader(color: Colors.white),
            ),
          ),
          error: (e, _) => _Shell(
            title: widget.title ?? 'Question video',
            child: _Notice(
              icon: Icons.videocam_off_rounded,
              text: e is AppFailure ? e.message : 'The video could not load.',
              onRetry: () => ref.invalidate(qrClipProvider(widget.code)),
            ),
          ),
          data: (c) => full
              ? ColoredBox(color: Colors.black, child: videoArea(c))
              : SafeArea(
                  bottom: false,
                  minimum: EdgeInsets.only(top: topInset),
                  // Not a ListView: it builds its children late, when the
                  // player has already to be moved.
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        EaseIn(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              _TopBar(
                                onBack: () => Navigator.of(context).maybePop(),
                              ),
                              _QuestionHeader(clip: c),
                            ],
                          ),
                        ),
                        AspectRatio(aspectRatio: 16 / 9, child: videoArea(c)),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(8, 4, 8, 24),
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: ReportClipButton(
                              key: _reportKey,
                              code: widget.code,
                              label: c.title,
                              place: widget.place,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// The /q page's heading: the paper, the question, its session and topic,
/// and who explains it.
class _QuestionHeader extends StatelessWidget {
  const _QuestionHeader({required this.clip});

  final QrClip clip;

  @override
  Widget build(BuildContext context) {
    final t = AppTokens.dark;
    Widget pill(String text, {IconData? icon}) => Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: t.onHeroLine,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: t.onHeroLine),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (icon != null) ...[
                Icon(icon, size: 14, color: t.onHero),
                const SizedBox(width: 5),
              ],
              Flexible(
                child: Text(
                  text,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: t.onHero,
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        );
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 4, 16, 16),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        gradient: AppTokens.light.heroGradient,
        borderRadius: BorderRadius.circular(24),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (clip.paperLine.isNotEmpty)
            Text(
              clip.paperLine,
              style: TextStyle(color: t.onHeroMuted, fontSize: 13),
            ),
          const SizedBox(height: 2),
          Text(
            clip.heading,
            style: TextStyle(
              color: t.onHero,
              fontSize: 26,
              fontWeight: FontWeight.w600,
              height: 1.15,
            ),
          ),
          if (clip.session.isNotEmpty || clip.topic.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                if (clip.session.isNotEmpty)
                  pill(clip.session, icon: Icons.event_rounded),
                if (clip.topic.isNotEmpty) pill(clip.topic),
              ],
            ),
          ],
          if (clip.partialNote.isNotEmpty) ...[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF4D6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Semantics(
                label: 'Note',
                child: Text(
                  clip.partialNote,
                  style: const TextStyle(
                    color: Color(0xFF6B4B00),
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              Image.asset(
                'assets/images/loay-logo-128-dark.webp',
                height: 22,
                excludeFromSemantics: true,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: 'Mr. Loay Motawie  ',
                        style: TextStyle(
                          color: t.onHero,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      TextSpan(
                        text: 'Worked solution, step by step',
                        style: TextStyle(color: t.onHeroMuted),
                      ),
                    ],
                  ),
                  style: const TextStyle(fontSize: 13),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(8, 4, 8, 8),
        child: Row(
          children: [
            _CircleIcon(
              icon: Icons.arrow_back_ios_new_rounded,
              label: 'Back',
              onTap: onBack,
            ),
          ],
        ),
      );
}

/// The page frame while the clip's details load or fail.
class _Shell extends StatelessWidget {
  const _Shell({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) => SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            _TopBar(onBack: () => Navigator.of(context).maybePop()),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: Text(
                title,
                style: TextStyle(
                  color: AppTokens.dark.text,
                  fontSize: 22,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            Expanded(child: child),
          ],
        ),
      );
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text, this.onRetry});

  final IconData icon;
  final String text;
  final VoidCallback? onRetry;

  @override
  Widget build(BuildContext context) => ColoredBox(
        color: Colors.black,
        child: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(icon, color: Colors.white70, size: 40),
                const SizedBox(height: 12),
                Text(
                  text,
                  textAlign: TextAlign.center,
                  style: const TextStyle(color: Colors.white, fontSize: 15),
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

class _CircleIcon extends StatelessWidget {
  const _CircleIcon({
    required this.icon,
    required this.label,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Semantics(
        button: true,
        label: label,
        child: Material(
          color: Colors.black.withValues(alpha: 0.45),
          shape: const CircleBorder(),
          child: InkWell(
            customBorder: const CircleBorder(),
            onTap: onTap,
            child: SizedBox(
              width: 44,
              height: 44,
              child: Icon(icon, color: Colors.white, size: 20),
            ),
          ),
        ),
      );
}
