import 'dart:typed_data';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import 'library_models.dart';
import 'library_repository.dart';
import '../../core/design/brand_loader.dart';
import '../../core/design/near_screen.dart';
import '../_shared/samples.dart';

/// Session PDFs, as the website's page: every handout of the student's
/// courses, a section per course, a folder per topic, numbered within it,
/// each with the top of its first page as its picture. A handout opens in the
/// phone's own PDF viewer, as the website opens it on a phone.
class SessionPdfsScreen extends ConsumerWidget {
  const SessionPdfsScreen({super.key, this.classId});

  /// Only this course's handouts (from a course page); all when null.
  final String? classId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final all =
        (ref.watch(sessionPdfsProvider).valueOrNull ?? const <SessionPdf>[])
            .where((p) => classId == null || p.classId == classId)
            .length;
    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: PageScroll(
        onRefresh: () => refreshSessionPdfs(ref),
        children: [
          BrandHero(
            title: 'Session PDFs',
            subtitle: classId == null
                ? 'Every handout from your enrolled classes.'
                : 'Every handout from this course.',
            stat: all == 0 ? null : '$all handout${all == 1 ? '' : 's'}',
          ),
          SessionPdfsSection(classId: classId),
        ],
      ),
    );
  }
}

/// Pull to refresh for any page showing handouts.
Future<void> refreshSessionPdfs(WidgetRef ref) async {
  ref.invalidate(sessionPdfsProvider);
  await ref.read(sessionPdfsProvider.future).catchError((_) => <SessionPdf>[]);
}

/// The handouts list on its own, for a page, a course tab or the Library:
/// search, then a section per course and a folder per topic.
class SessionPdfsSection extends ConsumerStatefulWidget {
  const SessionPdfsSection({super.key, this.classId});

  /// Only this course's handouts; all when null.
  final String? classId;

  @override
  ConsumerState<SessionPdfsSection> createState() => _SessionPdfsSectionState();
}

class _SessionPdfsSectionState extends ConsumerState<SessionPdfsSection> {
  final _search = TextEditingController();
  String _q = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  bool _matches(SessionPdf p) {
    final n = _q.trim().toLowerCase();
    if (n.isEmpty) return true;
    return p.title.toLowerCase().contains(n) ||
        p.className.toLowerCase().contains(n) ||
        p.groupTitle.toLowerCase().contains(n) ||
        p.filename.toLowerCase().contains(n);
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(sessionPdfsProvider);
    final loading = async.isLoading && !async.hasValue;
    final all = loading
        ? Samples.pdfs
        : (async.valueOrNull ?? const <SessionPdf>[])
            .where((p) => widget.classId == null || p.classId == widget.classId)
            .toList();
    final shown = all.where(_matches).toList();
    final shelves = shelve<SessionPdf>(
      shown,
      course: (p) => p.className,
      topic: (p) => p.groupTitle,
      fallbackTopic: 'Handouts',
    );

    final Widget body;
    if (async.hasError && !async.hasValue) {
      body = Glass(
        child: ErrorStateView(
          message: async.error is AppFailure
              ? (async.error! as AppFailure).message
              : 'The handouts could not be loaded.',
          onRetry: () => ref.invalidate(sessionPdfsProvider),
        ),
      );
    } else if (shown.isEmpty) {
      body = Glass(
        child: EmptyState(
          title:
              all.isEmpty ? 'No session PDFs yet' : 'No PDFs match your search',
          message: all.isEmpty
              ? 'Handouts your teacher shares with your classes will '
                  'appear here.'
              : 'Try another word, or clear the search.',
          icon: Icons.picture_as_pdf_outlined,
        ),
      );
    } else {
      body = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (i, shelf) in shelves.indexed) ...[
            if (i > 0) const SizedBox(height: 16),
            _CourseShelf(shelf: shelf),
          ],
        ],
      );
    }

    final page = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (all.length > 3) ...[
          TextField(
            controller: _search,
            onChanged: (v) => setState(() => _q = v),
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(
              hintText: 'Search handouts…',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _q.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Clear',
                      icon: const Icon(Icons.close_rounded),
                      onPressed: () => setState(() {
                        _search.clear();
                        _q = '';
                      }),
                    ),
            ),
          ),
          const SizedBox(height: 16),
        ],
        body,
      ],
    );
    return Bones(loading: loading, child: page);
  }
}

class _CourseShelf extends StatelessWidget {
  const _CourseShelf({required this.shelf});
  final Shelf<SessionPdf> shelf;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final topics = shelf.topics.length;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(shelf.course, style: Theme.of(context).textTheme.titleLarge),
          MutedText(
            '$topics topic${topics == 1 ? '' : 's'} · '
            '${shelf.count} PDF${shelf.count == 1 ? '' : 's'}',
          ),
          for (final topic in shelf.topics) ...[
            Divider(height: 32, color: t.border),
            Row(
              children: [
                Icon(Icons.folder_copy_outlined, color: t.textSecondary),
                const SizedBox(width: 10),
                Flexible(
                  child: Text(
                    topic.title,
                    style: Theme.of(context).textTheme.titleMedium,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 10),
                ToneChip(
                  label: '${topic.items.length} '
                      'PDF${topic.items.length == 1 ? '' : 's'}',
                  tone: t.neutral,
                  outlined: false,
                ),
              ],
            ),
            const SizedBox(height: 12),
            ResponsiveGrid(
              phone: 2,
              tablet: 3,
              children: [
                for (final (i, pdf) in topic.items.indexed)
                  _PdfCard(pdf: pdf, number: i + 1),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PdfCard extends ConsumerStatefulWidget {
  const _PdfCard({required this.pdf, required this.number});
  final SessionPdf pdf;
  final int number;

  @override
  ConsumerState<_PdfCard> createState() => _PdfCardState();
}

class _PdfCardState extends ConsumerState<_PdfCard> {
  bool _opening = false;

  /// Into a temporary file, then the phone's own viewer: iOS previews it
  /// inside the app, Android hands it to the PDF app.
  Future<void> _open() async {
    if (_opening) return;
    setState(() => _opening = true);
    try {
      final bytes = await ref.read(libraryRepositoryProvider).pdf(widget.pdf);
      final dir = await getTemporaryDirectory();
      final path = '${dir.path}/${widget.pdf.safeFilename}';
      await File(path).writeAsBytes(bytes, flush: true);
      final result = await OpenFilex.open(path, type: 'application/pdf');
      if (!mounted) return;
      if (result.type != ResultType.done) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(result.message)));
      }
    } catch (e) {
      if (!mounted) return;
      final msg =
          e is AppFailure ? e.message : 'This handout could not be opened.';
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final pdf = widget.pdf;
    return Semantics(
      button: true,
      label: 'Open ${pdf.title}',
      excludeSemantics: true,
      child: InkWell(
        onTap: _opening ? null : _open,
        borderRadius: BorderRadius.circular(14),
        child: Ink(
          decoration: BoxDecoration(
            color: t.surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: t.border),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ClipRRect(
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(13)),
                child: AspectRatio(
                  aspectRatio: 16 / 9,
                  child: _PdfCover(pdf: pdf, opening: _opening),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 10, 10, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '${widget.number}. ${pdf.title}',
                      style: text.titleSmall?.copyWith(height: 1.3),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    MutedText(
                      pdf.groupTitle.isEmpty ? 'Handouts' : pdf.groupTitle,
                    ),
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

/// The top of the handout's first page, where its title is; the plain PDF
/// tile until it arrives or if it cannot be drawn.
class _PdfCover extends ConsumerWidget {
  const _PdfCover({required this.pdf, required this.opening});
  final SessionPdf pdf;
  final bool opening;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final url = pdf.thumbnailUrl;
    if (url == null) return _body(context, null);
    return NearScreen(
      // Asks for the cover only when the card is close to the screen.
      builder: (context, near) => near
          ? Consumer(
              builder: (context, ref, _) =>
                  _body(context, ref.watch(pdfCoverProvider(url)).valueOrNull),
            )
          : _body(context, null),
    );
  }

  Widget _body(BuildContext context, Uint8List? bytes) {
    final t = context.tokens;
    return Stack(
      fit: StackFit.expand,
      children: [
        ColoredBox(color: t.mediaWell),
        if (bytes != null)
          // A page is paper: white behind it in both modes.
          ColoredBox(
            color: Colors.white,
            child: Image.memory(
              bytes,
              fit: BoxFit.cover,
              alignment: Alignment.topCenter,
              gaplessPlayback: true,
            ),
          )
        else
          Center(
            child: Icon(
              Icons.picture_as_pdf_rounded,
              size: 44,
              color: t.danger.fg,
            ),
          ),
        const Positioned(left: 8, top: 8, child: _Badge('PDF', red: true)),
        if (pdf.sizeLabel.isNotEmpty)
          Positioned(right: 8, bottom: 8, child: _Badge(pdf.sizeLabel)),
        if (opening)
          const ColoredBox(
            color: Color(0x73000000),
            child: Center(
              child: SizedBox(
                width: 26,
                height: 26,
                child: BrandLoader(color: Colors.white),
              ),
            ),
          ),
      ],
    );
  }
}

/// A label laid on the picture: media, so fixed colours.
class _Badge extends StatelessWidget {
  const _Badge(this.label, {this.red = false});
  final String label;
  final bool red;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
        decoration: BoxDecoration(
          color: red ? const Color(0xEBB71C1C) : const Color(0xBF000000),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(
          label,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 11,
            fontWeight: FontWeight.w700,
          ),
        ),
      );
}
