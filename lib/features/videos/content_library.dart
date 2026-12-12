import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../_shared/models.dart';
import '../providers.dart';
import '../../core/design/near_screen.dart';

/// The video library, as the website's Videos page on a phone: each topic a
/// heading with how many are watched, each lesson a row with its thumbnail
/// (length in the corner, a bar along the foot, a tick when watched), its
/// number and title, and "Watched". Two columns on a tablet.
///
/// Order is the server's (`class, topic, teacher's order`); nothing here
/// sorts.
class ContentLibrary extends ConsumerWidget {
  const ContentLibrary({
    super.key,
    required this.sections,
    required this.onOpen,
    this.emptyState,
    this.showClassHeader = true,
  });

  final List<ContentSection> sections;
  final void Function(ContentItem item) onOpen;
  final Widget? emptyState;

  /// Whether to name the class above its topics; off when the page already
  /// does.
  final bool showClassHeader;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    if (sections.isEmpty) return emptyState ?? const SizedBox.shrink();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final section in sections) ...[
          if (showClassHeader) ...[
            Text(
              section.className,
              style: Theme.of(context).textTheme.titleLarge,
            ),
            MutedText(section.summary),
            const SizedBox(height: 12),
          ],
          for (final (i, group) in section.groups.indexed) ...[
            if (i > 0) Divider(height: 32, color: context.tokens.border),
            _Group(group: group, onOpen: onOpen),
          ],
          const SizedBox(height: 8),
        ],
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.group, required this.onOpen});
  final ContentGroup group;
  final void Function(ContentItem item) onOpen;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final watched = group.items.where((i) => i.watched).length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(Icons.video_library_outlined, color: t.textSecondary),
            const SizedBox(width: 10),
            Flexible(
              child: Text(
                group.title == '(Ungrouped)' ? 'Lessons' : group.title,
                style: Theme.of(context).textTheme.titleMedium,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 10),
            ToneChip(
              label: '$watched/${group.items.length} watched',
              tone: watched == group.items.length ? t.success : t.info,
              outlined: false,
            ),
          ],
        ),
        const SizedBox(height: 12),
        ResponsiveGrid(
          phone: 1,
          tablet: 2,
          gap: 12,
          children: [
            for (final (i, item) in group.items.indexed)
              _VideoRow(
                number: i + 1,
                item: item,
                onTap: () => onOpen(item),
              ),
          ],
        ),
      ],
    );
  }
}

class _VideoRow extends StatelessWidget {
  const _VideoRow({
    required this.number,
    required this.item,
    required this.onTap,
  });

  final int number;
  final ContentItem item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    return Semantics(
      button: true,
      label: '$number. ${item.title}${item.watched ? ', watched' : ''}',
      excludeSemantics: true,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.all(2),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _Poster(item: item),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '$number. ${item.title}',
                      style: text.titleSmall,
                      maxLines: 3,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (item.watched) ...[
                      const SizedBox(height: 2),
                      Text(
                        'Watched',
                        style: text.labelMedium?.copyWith(color: t.success.fg),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The thumbnail: dark in both modes (it is a letterbox), the length in the
/// corner, a green bar along the foot and a tick once watched.
class _Poster extends ConsumerWidget {
  const _Poster({required this.item});
  final ContentItem item;

  @override
  Widget build(BuildContext context, WidgetRef ref) => NearScreen(
        // Asks for the picture only when the card is close to the screen.
        builder: (context, near) => near
            ? Consumer(
                builder: (context, ref, _) {
                  final key = (item.id, item.thumbnailVersion);
                  final picture = ref.watch(contentThumbnailProvider(key));
                  return _body(context, picture.valueOrNull);
                },
              )
            : _body(context, null),
      );

  Widget _body(BuildContext context, Uint8List? bytes) {
    final t = context.tokens;
    final length = item.durationLabel;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        width: 136,
        height: 76,
        child: Stack(
          fit: StackFit.expand,
          children: [
            ColoredBox(color: t.mediaWell),
            if (bytes != null)
              Image.memory(bytes, fit: BoxFit.cover, gaplessPlayback: true)
            else
              const Center(
                child: Icon(
                  Icons.play_arrow_rounded,
                  color: Colors.white54,
                  size: 30,
                ),
              ),
            if (item.watched)
              Positioned(
                left: 8,
                top: 8,
                child: Container(
                  width: 22,
                  height: 22,
                  decoration: const BoxDecoration(
                    color: Color(0xFF0E7C66),
                    shape: BoxShape.circle,
                  ),
                  child: const Icon(Icons.check, size: 15, color: Colors.white),
                ),
              ),
            if (length.isNotEmpty)
              Positioned(
                right: 6,
                bottom: 8,
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black.withValues(alpha: 0.72),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    length,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      fontFeatures: [FontFeature.tabularFigures()],
                    ),
                  ),
                ),
              ),
            // Watched bar along the foot.
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              height: 4,
              child: ColoredBox(
                color: item.watched
                    ? const Color(0xFF0E7C66)
                    : Colors.white.withValues(alpha: 0.18),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
