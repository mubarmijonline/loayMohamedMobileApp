import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../_shared/models.dart';
import '../_shared/status.dart';
import '../providers.dart';
import '../student_repository.dart';
import '../sync/app_data_sync.dart';

/// One piece of homework or one exam, as the website's assignment page: a
/// hero with the title, course and due date; where it stands; the mark with
/// its breakdown once released; the marked paper; and the hand-in area.
class AssignmentDetailScreen extends ConsumerStatefulWidget {
  const AssignmentDetailScreen({super.key, required this.id});
  final String id;
  @override
  ConsumerState<AssignmentDetailScreen> createState() =>
      _AssignmentDetailScreenState();
}

class _AssignmentDetailScreenState
    extends ConsumerState<AssignmentDetailScreen> {
  final _text = TextEditingController();
  PlatformFile? _file;
  bool _submitting = false;

  static const _maxFileMb = 25;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  Future<void> _pickFile() async {
    final result = await FilePicker.platform.pickFiles(
      withData: true,
      type: FileType.any,
      allowMultiple: false,
    );
    if (result == null || result.files.isEmpty) return;
    final f = result.files.first;
    if (f.size > _maxFileMb * 1024 * 1024) {
      _toast('File is larger than ${_maxFileMb}MB.');
      return;
    }
    setState(() => _file = f);
  }

  Future<void> _submit(Assignment a) async {
    if (_text.text.trim().isEmpty && _file == null) {
      _toast('Add text or attach a file before submitting.');
      return;
    }
    setState(() => _submitting = true);
    try {
      MultipartFile? mp;
      if (_file != null) {
        mp = _file!.bytes != null
            ? MultipartFile.fromBytes(_file!.bytes!, filename: _file!.name)
            : await MultipartFile.fromFile(_file!.path!, filename: _file!.name);
      }
      await ref.read(studentRepositoryProvider).submitAssignment(
            id: widget.id,
            textContent: _text.text.trim().isEmpty ? null : _text.text.trim(),
            // The route accepts several files under `attachments[]`; the
            // picker is single-select today, so this is a one-item list.
            attachments: mp == null ? const <MultipartFile>[] : [mp],
          );
      if (!mounted) return;
      ref
          .read(appDataSyncProvider)
          .onAssignmentSubmitted(assignmentId: widget.id);
      _text.clear();
      setState(() => _file = null);
      _toast('Submission sent.', success: true);
    } catch (e) {
      if (!mounted) return;
      _toast(e is AppFailure ? e.message : e.toString());
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  void _toast(String msg, {bool success = false}) {
    final t = context.tokens;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          msg,
          style: success ? TextStyle(color: t.onTone) : null,
        ),
        behavior: SnackBarBehavior.floating,
        backgroundColor: success ? t.success.fg : null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final assignmentAsync = ref.watch(assignmentProvider(widget.id));

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: assignmentAsync.when(
        loading: () => const PageScroll(
          children: [
            SkeletonBox(height: 150, radius: 28),
            SkeletonBox(height: 120, radius: 16),
            SkeletonBox(height: 200, radius: 16),
          ],
        ),
        error: (e, _) => PageScroll(
          children: [
            Glass(
              child: ErrorStateView(
                message: e is AppFailure ? e.message : e.toString(),
                onRetry: () => ref.invalidate(assignmentProvider(widget.id)),
              ),
            ),
          ],
        ),
        data: _buildBody,
      ),
    );
  }

  Widget _buildBody(Assignment a) {
    final t = context.tokens;
    final exam = isExam(a);
    // `late` is not a submission_status — it only ever appears in
    // `submission_states` alongside `submitted` (API_BRIEF §7).
    final hasSubmission = a.isSubmitted;
    // The backend accepts resubmission right up until the work is graded.
    final readOnly = hasSubmission || !a.canResubmit;
    final status = WorkStatus.of(context, a);
    final marking = a.submission?.marking;
    final released = a.submission?.released ?? false;
    final annotated = a.submission?.annotatedUrl?.isNotEmpty == true;

    return PageScroll(
      onRefresh: () async {
        ref.invalidate(assignmentProvider(widget.id));
        await ref
            .read(assignmentProvider(widget.id).future)
            .catchError((_) => a);
      },
      children: [
        BrandHero(
          title: a.title.isNotEmpty ? a.title : (exam ? 'Exam' : 'Homework'),
          subtitle: a.subjectName?.isNotEmpty == true ? a.subjectName : null,
          stat: dueLine(a),
          portrait: false,
        ),

        // ── Where it stands ─────────────────────────────────────────────
        Glass(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  ToneChip(
                    label: exam ? 'Exam' : 'Homework',
                    icon: exam
                        ? Icons.fact_check_outlined
                        : Icons.assignment_outlined,
                    tone: t.neutral,
                  ),
                  ToneChip(label: status.label, tone: status.tone),
                  if (a.isLate) ToneChip(label: 'Late', tone: t.warning),
                  if (a.maxScore != null)
                    ToneChip(
                      label: 'Out of ${_num(a.maxScore!)}',
                      icon: Icons.star_outline_rounded,
                      tone: t.neutral,
                    ),
                ],
              ),
              if (a.description?.trim().isNotEmpty == true) ...[
                const SizedBox(height: 16),
                SelectableText(
                  a.description!,
                  style: Theme.of(context).textTheme.bodyLarge,
                ),
              ],
              if (a.attachmentUrl?.isNotEmpty == true) ...[
                const SizedBox(height: 16),
                _FileButton(
                  icon: Icons.attachment_rounded,
                  label: a.attachmentFilename?.isNotEmpty == true
                      ? a.attachmentFilename!
                      : 'Attachment',
                  load: (repo) => repo.assignmentAttachment(a.id),
                  failure: 'Could not open the attachment.',
                ),
              ],
            ],
          ),
        ),

        // ── Mark (graded + released) ─────────────────────────────────────
        // When `submission.released == false` the grade and feedback are
        // ABSENT from the payload — not zero. Show the awaiting-release state
        // and no number (API_BRIEF §7).
        if (a.awaitingRelease)
          const _Notice(
            icon: Icons.hourglass_top_rounded,
            title: 'Being marked',
            message: 'Your teacher has marked this but has not published the '
                'result yet.',
          )
        else if (a.isGraded)
          _ScoreCard(
            score: a.visibleGrade,
            maxScore: marking?.totalMax ?? a.maxScore,
            feedback: a.submission?.feedback,
          ),

        if (released && marking != null && !a.awaitingRelease)
          ..._breakdown(marking),

        if (released && annotated && !a.awaitingRelease)
          SectionCard(
            title: 'Marked paper',
            child: _FileButton(
              icon: Icons.picture_as_pdf_rounded,
              label: 'Open your marked paper',
              load: (repo) => repo.gradedPdf(a.id),
              failure: 'The marked paper is not ready yet.',
            ),
          ),

        // ── Handed in, waiting ───────────────────────────────────────────
        if (hasSubmission && a.status != 'graded')
          const _Notice(
            icon: Icons.check_circle_outline_rounded,
            title: 'Submission received',
            message: 'Awaiting marking.',
            positive: true,
          ),

        // ── Hand in ──────────────────────────────────────────────────────
        // Hidden once any submission exists — the card above already says
        // where it stands.
        if (!hasSubmission)
          SectionCard(
            title: readOnly ? 'Submission' : 'Hand in',
            child: readOnly
                ? const EmptyState(
                    title: 'Submissions closed',
                    message: 'You can no longer submit this item.',
                    icon: Icons.lock_outline_rounded,
                  )
                : _SubmissionForm(
                    controller: _text,
                    file: _file,
                    onPick: _pickFile,
                    onClearFile: () => setState(() => _file = null),
                    onSubmit: _submitting ? null : () => _submit(a),
                    submitting: _submitting,
                  ),
          ),
      ],
    );
  }

  /// Question by question, then strengths, priorities and the target.
  List<Widget> _breakdown(Marking m) {
    final t = context.tokens;
    return [
      if (m.parts.isNotEmpty)
        SectionCard(
          title: 'Question by question',
          child: Column(
            children: [
              for (final (i, p) in m.parts.indexed) ...[
                if (i > 0) Divider(color: t.border),
                _PartRow(part: p),
              ],
            ],
          ),
        ),
      if (m.strengths.isNotEmpty ||
          m.priorities.isNotEmpty ||
          (m.target?.trim().isNotEmpty ?? false))
        ResponsiveGrid(
          phone: 1,
          tablet: 2,
          children: [
            if (m.strengths.isNotEmpty)
              _ListCard(
                title: 'Strengths',
                icon: Icons.thumb_up_alt_outlined,
                tone: t.success,
                items: m.strengths,
              ),
            if (m.priorities.isNotEmpty)
              _ListCard(
                title: 'Work on next',
                icon: Icons.flag_outlined,
                tone: t.warning,
                items: m.priorities,
              ),
            if (m.target?.trim().isNotEmpty ?? false)
              _ListCard(
                title: 'Target',
                icon: Icons.track_changes_rounded,
                tone: t.info,
                items: [m.target!.trim()],
              ),
          ],
        ),
    ];
  }
}

String _num(num n) => n == n.roundToDouble() ? '${n.round()}' : '$n';

// ──────────────────────────── Marking ───────────────────────────────────────

class _PartRow extends StatelessWidget {
  const _PartRow({required this.part});
  final MarkingPart part;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final tone = part.ok ? t.success : t.danger;
    final mark = part.awarded == null
        ? '–'
        : '${_num(part.awarded!)}${part.max == null ? '' : '/${_num(part.max!)}'}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ToneIcon(
            icon: part.ok ? Icons.check_rounded : Icons.close_rounded,
            tone: tone,
            size: 32,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  [part.label, part.topic ?? '']
                      .where((s) => s.trim().isNotEmpty)
                      .join(' · '),
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                if (part.comment?.trim().isNotEmpty == true)
                  MutedText(part.comment!.trim(), maxLines: 4),
              ],
            ),
          ),
          const SizedBox(width: 8),
          ToneChip(label: mark, tone: tone),
        ],
      ),
    );
  }
}

class _ListCard extends StatelessWidget {
  const _ListCard({
    required this.title,
    required this.icon,
    required this.tone,
    required this.items,
  });

  final String title;
  final IconData icon;
  final Tone tone;
  final List<String> items;

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              ToneIcon(icon: icon, tone: tone),
              const SizedBox(width: 10),
              Expanded(child: Text(title, style: text.titleMedium)),
            ],
          ),
          const SizedBox(height: 10),
          for (final item in items)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    margin: const EdgeInsets.only(top: 8, right: 10),
                    width: 6,
                    height: 6,
                    decoration: BoxDecoration(
                      color: tone.fg,
                      shape: BoxShape.circle,
                    ),
                  ),
                  Expanded(child: Text(item, style: text.bodyLarge)),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

class _ScoreCard extends StatelessWidget {
  const _ScoreCard({this.score, this.maxScore, this.feedback});
  final num? score;
  final num? maxScore;
  final String? feedback;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final pct = (score != null && maxScore != null && maxScore != 0)
        ? (score! / maxScore! * 100).clamp(0, 100).toDouble()
        : null;
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              if (pct != null)
                ScoreRing(
                    percent: pct, size: 84, stroke: 7, color: t.success.fg,)
              else
                ToneIcon(
                  icon: Icons.emoji_events_rounded,
                  tone: t.success,
                  size: 56,
                ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const MutedText('Your mark'),
                    Text(
                      '${score == null ? '–' : _num(score!)} / '
                      '${maxScore == null ? '–' : _num(maxScore!)}',
                      style: text.headlineMedium?.copyWith(
                        fontWeight: FontWeight.w600,
                        fontFeatures: const [FontFeature.tabularFigures()],
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          if (feedback?.trim().isNotEmpty == true) ...[
            const SizedBox(height: 16),
            Divider(color: t.border),
            const SizedBox(height: 12),
            Text('Feedback', style: text.titleSmall),
            const SizedBox(height: 4),
            SelectableText(feedback!.trim(), style: text.bodyLarge),
          ],
        ],
      ),
    );
  }
}

/// A one-line state: "Being marked", "Submission received".
class _Notice extends StatelessWidget {
  const _Notice({
    required this.icon,
    required this.title,
    required this.message,
    this.positive = false,
  });

  final IconData icon;
  final String title;
  final String message;
  final bool positive;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Glass(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          ToneIcon(icon: icon, tone: positive ? t.success : t.info, size: 44),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: Theme.of(context).textTheme.titleSmall),
                MutedText(message, maxLines: 3),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ──────────────────────────── Submission form ───────────────────────────────

class _SubmissionForm extends StatelessWidget {
  const _SubmissionForm({
    required this.controller,
    required this.file,
    required this.onPick,
    required this.onClearFile,
    required this.onSubmit,
    required this.submitting,
  });
  final TextEditingController controller;
  final PlatformFile? file;
  final VoidCallback onPick;
  final VoidCallback onClearFile;
  final VoidCallback? onSubmit;
  final bool submitting;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final attach = OutlinedButton.icon(
      onPressed: submitting ? null : onPick,
      icon: const Icon(Icons.attach_file_rounded, size: 18),
      label: Text(file == null ? 'Attach file' : 'Replace file'),
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
    );
    final send = FilledButton.icon(
      onPressed: onSubmit,
      icon: submitting
          ? SizedBox(
              width: 16,
              height: 16,
              child: CircularProgressIndicator(
                strokeWidth: 2.2,
                valueColor: AlwaysStoppedAnimation(t.onPrimary),
              ),
            )
          : const Icon(Icons.send_rounded, size: 18),
      label: Text(submitting ? 'Sending…' : 'Submit'),
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        TextField(
          controller: controller,
          minLines: 5,
          maxLines: 10,
          inputFormatters: [LengthLimitingTextInputFormatter(5000)],
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Type your answer (optional)',
          ),
        ),
        const SizedBox(height: 12),
        if (file != null) ...[
          _FileChip(file: file!, onRemove: onClearFile),
          const SizedBox(height: 12),
        ],
        if (narrow) ...[
          attach,
          const SizedBox(height: 10),
          send,
        ] else
          Row(
            children: [
              Expanded(child: attach),
              const SizedBox(width: 10),
              Expanded(child: send),
            ],
          ),
        const SizedBox(height: 10),
        const MutedText(
          'You can attach a single file up to 25MB (pdf, image, doc).',
          maxLines: 2,
        ),
      ],
    );
  }
}

class _FileChip extends StatelessWidget {
  const _FileChip({required this.file, required this.onRemove});
  final PlatformFile file;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: t.info.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.info.line),
      ),
      child: Row(
        children: [
          Icon(_iconFor(file.extension), color: t.info.fg, size: 22),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                MutedText(_humanSize(file.size)),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 20),
            color: t.textSecondary,
            tooltip: 'Remove',
          ),
        ],
      ),
    );
  }

  static IconData _iconFor(String? ext) {
    switch ((ext ?? '').toLowerCase()) {
      case 'pdf':
        return Icons.picture_as_pdf_rounded;
      case 'doc':
      case 'docx':
        return Icons.description_rounded;
      case 'xls':
      case 'xlsx':
      case 'csv':
        return Icons.grid_on_rounded;
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'webp':
      case 'gif':
        return Icons.image_rounded;
      case 'mp4':
      case 'mov':
      case 'm4v':
        return Icons.movie_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  static String _humanSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    return '${(bytes / 1024 / 1024).toStringAsFixed(1)} MB';
  }
}

// ──────────────────────────── Files ─────────────────────────────────────────

/// Opens a protected file: the teacher's attachment or the marked paper.
///
/// Both routes are **token-protected** (API_BRIEF §7): they only serve bytes
/// when the request carries the `Authorization` header. Handing the URL to
/// `launchUrl`, `Image.network` or a bare WebView sends no header and gets a
/// 401.
///
/// So: fetch through the authenticated Dio client, write to the app's own
/// sandboxed temp directory, and hand that local path to the system viewer.
/// Nothing is written to shared storage and no URL leaves the app.
class _FileButton extends ConsumerStatefulWidget {
  const _FileButton({
    required this.icon,
    required this.label,
    required this.load,
    required this.failure,
  });

  final IconData icon;
  final String label;
  final Future<AssignmentFile> Function(StudentRepository repo) load;
  final String failure;

  @override
  ConsumerState<_FileButton> createState() => _FileButtonState();
}

class _FileButtonState extends ConsumerState<_FileButton> {
  bool _busy = false;

  Future<void> _open() async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      final file = await widget.load(ref.read(studentRepositoryProvider));
      final dir = await getTemporaryDirectory();
      // Sanitise: the filename comes from a server header, so it must not be
      // able to escape the temp directory.
      final safe = file.filename.replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
      final path = '${dir.path}/$safe';
      await File(path).writeAsBytes(file.bytes, flush: true);
      final result = await OpenFilex.open(path);
      if (!mounted) return;
      if (result.type != ResultType.done) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(result.message)),
        );
      }
    } catch (e) {
      if (!mounted) return;
      final msg = e is AppFailure ? e.message : widget.failure;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: _busy ? null : _open,
        child: Ink(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
          decoration: BoxDecoration(
            color: t.surface2,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: t.border),
          ),
          child: Row(
            children: [
              Icon(widget.icon, size: 20, color: t.primary),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  widget.label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              if (_busy)
                const SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(strokeWidth: 2),
                )
              else
                Icon(Icons.download_rounded, size: 20, color: t.textSecondary),
            ],
          ),
        ),
      ),
    );
  }
}
