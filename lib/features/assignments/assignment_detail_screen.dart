import 'dart:io';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:open_filex/open_filex.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/design/app_back_button.dart';
import '../../core/design/bones.dart';
import '../../core/design/components.dart';
import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../_shared/models.dart';
import '../_shared/samples.dart';
import '../_shared/status.dart';
import '../providers.dart';
import '../student_repository.dart';
import '../sync/app_data_sync.dart';
import 'assignment_web.dart';
import 'comments_card.dart';
import 'self_mark_card.dart';
import '../../core/design/brand_loader.dart';

/// One piece of homework or one exam, as the website's assignment page: a
/// hero with the title, course and due date; where it stands; the mark with
/// its grade and breakdown once released; the marked paper; pages done;
/// marking in progress; marking your own paper; the team's comments; and the
/// hand-in, a megabyte at a time with a progress bar.
///
/// Two answers make the page: the app API's detail (attachment and marked
/// paper downloads, the submission) and the website's (comments, grade
/// letter, self-marking, marking progress, what was handed in). Without the
/// second the page is as it was.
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
  final List<PlatformFile> _files = [];
  bool _submitting = false;
  UploadProgress? _progress;
  bool _handInAgain = false;

  /// Handing in again adds after what was handed in by default, as on the
  /// website; the student can choose to replace it instead.
  bool _add = true;
  bool _removing = false;

  /// What the server takes in one hand-in (website MAX_FILE_MB).
  static const _maxTotalMb = 100;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  int get _totalBytes => _files.fold(0, (n, f) => n + f.size);

  Future<void> _pickFiles() async {
    final result = await FilePicker.platform.pickFiles(
      withData: true,
      type: FileType.any,
      allowMultiple: true,
    );
    if (result == null || result.files.isEmpty) return;
    setState(() {
      for (final f in result.files) {
        if (!_files.any((x) => x.name == f.name && x.size == f.size)) {
          _files.add(f);
        }
      }
    });
  }

  void _refreshAll() {
    ref
      ..invalidate(assignmentProvider(widget.id))
      ..invalidate(assignmentExtrasProvider(widget.id))
      ..invalidate(assignmentsProvider(null));
  }

  Future<List<PickedFile>> _read() async => [
        for (final f in _files)
          PickedFile(
            name: f.name,
            bytes: f.bytes ?? await File(f.path!).readAsBytes(),
            mime: _mimeFor(f.extension),
          ),
      ];

  Future<void> _submit(Assignment a) async {
    final text = _text.text.trim();
    if (text.isEmpty && _files.isEmpty) {
      _toast('Add text or attach a file before submitting.');
      return;
    }
    if (_totalBytes >= _maxTotalMb * 1024 * 1024) {
      _toast('Together these are over $_maxTotalMb MB. Take some out.');
      return;
    }
    setState(() {
      _submitting = true;
      _progress = null;
    });
    try {
      if (_files.isEmpty) {
        // Text only: the pieces route needs a file.
        await ref
            .read(studentRepositoryProvider)
            .submitAssignment(id: widget.id, textContent: text);
      } else {
        final picked = await _read();
        try {
          await ref.read(assignmentWebProvider).uploader(widget.id).send(
            picked,
            answerText: text,
            add: _add && a.submission != null,
            onProgress: (p) {
              if (mounted) setState(() => _progress = p);
            },
          );
        } on NotFoundFailure {
          // A server without the pieces routes: one request, as before.
          await ref.read(studentRepositoryProvider).submitAssignment(
            id: widget.id,
            textContent: text.isEmpty ? null : text,
            attachments: [
              for (final f in picked)
                MultipartFile.fromBytes(f.bytes, filename: f.name),
            ],
          );
        }
      }
      if (!mounted) return;
      ref
          .read(appDataSyncProvider)
          .onAssignmentSubmitted(assignmentId: widget.id);
      _refreshAll();
      _text.clear();
      setState(() {
        _files.clear();
        _handInAgain = false;
      });
      _toast('Handed in.', success: true);
    } catch (e) {
      if (!mounted) return;
      _toast(e is AppFailure ? e.message : 'Your work could not be sent.');
    } finally {
      if (mounted) {
        setState(() {
          _submitting = false;
          _progress = null;
        });
      }
    }
  }

  Future<void> _removeHandedIn(int index, String name) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Remove this file?'),
        content: Text(
          'Remove "$name" from what you handed in? Your other files stay '
          'handed in.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() => _removing = true);
    try {
      await ref.read(assignmentWebProvider).removeHandedIn(widget.id, index);
      if (!mounted) return;
      _refreshAll();
      _toast('"$name" removed. The rest is still handed in.', success: true);
    } catch (e) {
      if (!mounted) return;
      _toast(e is AppFailure ? e.message : 'Could not remove that file.');
    } finally {
      if (mounted) setState(() => _removing = false);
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
    final extrasAsync = ref.watch(assignmentExtrasProvider(widget.id));
    final extras = extrasAsync.valueOrNull;
    // Both answers together, so nothing is slipped in between the cards.
    final loading = (assignmentAsync.isLoading && !assignmentAsync.hasValue) ||
        (extrasAsync.isLoading && !extrasAsync.hasValue);
    // The list the student came from already knows most of it.
    final known = (ref.read(assignmentsProvider(null)).valueOrNull ??
            const <Assignment>[])
        .where((a) => a.id == widget.id)
        .firstOrNull;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        leading: const AppBackButton(onDark: false),
        leadingWidth: 64,
      ),
      body: assignmentAsync.when(
        loading: () => _buildBody(known ?? Samples.assignment, null, true),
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
        data: (a) => _buildBody(
          extras == null ? a : a.withExtras(extras),
          extras,
          loading,
        ),
      ),
    );
  }

  Widget _buildBody(Assignment a, AssignmentExtras? x, bool loading) {
    final t = context.tokens;
    final exam = isExam(a);
    final hasSubmission = a.isSubmitted;
    final status = WorkStatus.of(context, a);
    final marking = a.submission?.marking;
    final released = a.submission?.released ?? false;
    final annotated = a.submission?.annotatedUrl?.isNotEmpty == true;
    final guest = a.guestOf;
    final progress = x?.markingProgress ?? 'none';
    final uploadClosed = guest?.canUpload == false;
    final graded = a.status == 'graded';
    final handedIn = x?.handedIn ?? const <HandedInPart>[];
    final showForm =
        !graded && !uploadClosed && (!hasSubmission || _handInAgain);

    final cards = <Widget>[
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
                if (guest != null)
                  ToneChip(
                    label: 'Guest exam',
                    icon: Icons.groups_outlined,
                    tone: t.info,
                  ),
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

      // ── Mark ─────────────────────────────────────────────────────────
      // Not released: no number, ever. The website says whether marking is
      // running now or done and being checked.
      if (!released && hasSubmission && progress == 'working')
        const _Notice(
          icon: Icons.autorenew_rounded,
          title: 'Being marked',
          message: 'Your paper is being marked now. This page updates when '
              'it is done.',
        )
      else if (!released && hasSubmission && progress == 'awaiting_release')
        const _Notice(
          icon: Icons.task_alt_rounded,
          title: 'Marked',
          message: 'Your paper has been marked. Your copy appears here once '
              'your teacher has finished checking it.',
          positive: true,
        )
      else if (a.awaitingRelease)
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
          gradeLetter: a.gradeLetter,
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

      // ── Pages done (homework nobody marks) ───────────────────────────
      if (a.completion != null && marking == null)
        _CompletionCard(completion: a.completion!),

      // ── Mark my paper ────────────────────────────────────────────────
      if (x?.selfMark?.allowed == true)
        SelfMarkCard(
          assignmentId: a.id,
          state: x!.selfMark!,
          onMarked: _refreshAll,
        ),

      // ── Comments ─────────────────────────────────────────────────────
      if (x != null && x.comments.isNotEmpty)
        CommentsCard(
          assignmentId: a.id,
          comments: x.comments,
          onChange: (_) => ref.invalidate(assignmentExtrasProvider(widget.id)),
        ),

      // ── Handed in ────────────────────────────────────────────────────
      if (hasSubmission)
        _HandedInCard(
          parts: handedIn,
          fallbackName: a.submission?.fileName,
          submittedAt: a.submission?.submittedAt,
          canRemove: !released && !graded && !_submitting && !_removing,
          onRemove: _removeHandedIn,
          onHandInAgain: graded || uploadClosed || _handInAgain
              ? null
              : () => setState(() => _handInAgain = true),
        ),

      if (uploadClosed)
        _Notice(
          icon: Icons.lock_outline_rounded,
          title: 'Uploading is closed',
          message: 'You sat this exam with ${guest!.className}.',
        )
      else if (showForm)
        SectionCard(
          title: hasSubmission ? 'Hand in again' : 'Hand in',
          trailing: hasSubmission
              ? TextButton(
                  onPressed: _submitting
                      ? null
                      : () => setState(() {
                            _handInAgain = false;
                            _files.clear();
                          }),
                  child: const Text('Cancel'),
                )
              : null,
          child: _SubmissionForm(
            controller: _text,
            files: _files,
            totalBytes: _totalBytes,
            maxTotalMb: _maxTotalMb,
            replacing: hasSubmission,
            adding: _add,
            onMode: (v) => setState(() => _add = v),
            onPick: _pickFiles,
            onRemoveFile: (f) => setState(() => _files.remove(f)),
            onSubmit: _submitting ? null : () => _submit(a),
            submitting: _submitting,
            progress: _progress,
          ),
        )
      else if (!hasSubmission)
        const SectionCard(
          title: 'Submission',
          child: EmptyState(
            title: 'Submissions closed',
            message: 'You can no longer submit this item.',
            icon: Icons.lock_outline_rounded,
          ),
        ),
    ];

    return PageScroll(
      onRefresh: () async {
        _refreshAll();
        await ref
            .read(assignmentProvider(widget.id).future)
            .catchError((_) => a);
      },
      children: [
        // The hero is never a shape: it shows what the list already knew, or
        // waits empty.
        a.id == Samples.id
            ? const BrandHero(
                title: ' ',
                subtitle: ' ',
                stat: kStatPending,
                portrait: false,
              )
            : BrandHero(
                title:
                    a.title.isNotEmpty ? a.title : (exam ? 'Exam' : 'Homework'),
                subtitle: guest != null
                    ? 'Sat with ${guest.className}'
                    : (a.subjectName?.isNotEmpty == true
                        ? a.subjectName
                        : null),
                stat: dueLine(a),
                portrait: false,
              ),
        for (final card in cards) Bones(loading: loading, child: card),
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

String? _mimeFor(String? ext) {
  switch ((ext ?? '').toLowerCase()) {
    case 'pdf':
      return 'application/pdf';
    case 'jpg':
    case 'jpeg':
      return 'image/jpeg';
    case 'png':
      return 'image/png';
    case 'webp':
      return 'image/webp';
    case 'heic':
      return 'image/heic';
    case 'doc':
      return 'application/msword';
    case 'docx':
      return 'application/vnd.openxmlformats-officedocument.wordprocessingml.document';
    default:
      return null;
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
  const _ScoreCard({
    this.score,
    this.maxScore,
    this.gradeLetter,
    this.feedback,
  });
  final num? score;
  final num? maxScore;

  /// A* to U, or 9 to 3: on exams with a released mark.
  final String? gradeLetter;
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
                  percent: pct,
                  size: 84,
                  stroke: 7,
                  color: t.success.fg,
                )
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
                    if (gradeLetter != null) ...[
                      const SizedBox(height: 6),
                      ToneChip(
                        label: 'Grade $gradeLetter',
                        tone: t.success,
                        outlined: false,
                      ),
                    ],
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

// ──────────────────────────── Pages done ────────────────────────────────────

class _CompletionCard extends StatelessWidget {
  const _CompletionCard({required this.completion});
  final WorkCompletion completion;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pct = completion.percent.toDouble();
    final done = pct >= 100;
    return SectionCard(
      title: 'Done',
      trailing: Text(
        '${pct.round()}%',
        style: Theme.of(context).textTheme.titleLarge?.copyWith(
          fontWeight: FontWeight.w700,
          fontFeatures: const [FontFeature.tabularFigures()],
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ProgressBar(
            value: pct / 100,
            color: done ? t.success.fg : t.primary,
          ),
          if (completion.pagesDone != null &&
              (completion.pagesTotal ?? 0) > 0) ...[
            const SizedBox(height: 8),
            MutedText(
              '${completion.pagesDone} of ${completion.pagesTotal} pages',
            ),
          ],
        ],
      ),
    );
  }
}

// ──────────────────────────── Handed in ─────────────────────────────────────

/// What the teacher sees: a chip per file handed in. With more than one,
/// each can be taken out on its own until the mark is released.
class _HandedInCard extends StatelessWidget {
  const _HandedInCard({
    required this.parts,
    required this.canRemove,
    required this.onRemove,
    this.fallbackName,
    this.submittedAt,
    this.onHandInAgain,
  });

  final List<HandedInPart> parts;
  final String? fallbackName;
  final DateTime? submittedAt;
  final bool canRemove;
  final void Function(int index, String name) onRemove;
  final VoidCallback? onHandInAgain;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final names = parts.isNotEmpty
        ? parts
        : [
            if (fallbackName?.isNotEmpty == true)
              HandedInPart(name: fallbackName!),
          ];
    final removable = canRemove && names.length > 1;
    final when = submittedAt == null
        ? ''
        : ' ${DateFormat('d MMM, HH:mm').format(submittedAt!.toLocal())}';
    return SectionCard(
      title: 'Handed in',
      trailing: ToneIcon(
        icon: Icons.check_rounded,
        tone: t.success,
        size: 32,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          MutedText(
            'Handed in$when. This is what your teacher sees.',
            maxLines: 2,
          ),
          if (names.isNotEmpty) ...[
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final (i, part) in names.indexed)
                  InputChip(
                    avatar: Icon(
                      Icons.insert_drive_file_outlined,
                      size: 18,
                      color: t.textSecondary,
                    ),
                    label: Text(
                      part.pages == null
                          ? part.name
                          : '${part.name} · ${part.pages} '
                              'page${part.pages == 1 ? '' : 's'}',
                      overflow: TextOverflow.ellipsis,
                    ),
                    onDeleted: removable ? () => onRemove(i, part.name) : null,
                    deleteButtonTooltipMessage:
                        'Remove from what you handed in',
                  ),
              ],
            ),
          ],
          if (onHandInAgain != null) ...[
            const SizedBox(height: 14),
            OutlinedButton.icon(
              onPressed: onHandInAgain,
              icon: const Icon(Icons.upload_file_rounded, size: 18),
              label: const Text('Hand in again'),
            ),
          ],
        ],
      ),
    );
  }
}

// ──────────────────────────── Submission form ───────────────────────────────

class _SubmissionForm extends StatelessWidget {
  const _SubmissionForm({
    required this.controller,
    required this.files,
    required this.totalBytes,
    required this.maxTotalMb,
    required this.replacing,
    required this.adding,
    required this.onMode,
    required this.onPick,
    required this.onRemoveFile,
    required this.onSubmit,
    required this.submitting,
    this.progress,
  });
  final TextEditingController controller;
  final List<PlatformFile> files;
  final int totalBytes;
  final int maxTotalMb;

  /// Handing in again, after something was handed in already.
  final bool replacing;

  /// Add after what was handed in (true) or replace it (false).
  final bool adding;
  final ValueChanged<bool> onMode;
  final VoidCallback onPick;
  final void Function(PlatformFile) onRemoveFile;
  final VoidCallback? onSubmit;
  final bool submitting;
  final UploadProgress? progress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final narrow = MediaQuery.sizeOf(context).width < 360;
    final over = totalBytes >= maxTotalMb * 1024 * 1024;
    final attach = OutlinedButton.icon(
      onPressed: submitting ? null : onPick,
      icon: const Icon(Icons.attach_file_rounded, size: 18),
      label: Text(files.isEmpty ? 'Add files' : 'Add more'),
      style: OutlinedButton.styleFrom(minimumSize: const Size(0, 48)),
    );
    final send = FilledButton.icon(
      onPressed: over ? null : onSubmit,
      icon: submitting
          ? SizedBox(
              width: 16,
              height: 16,
              child: BrandLoader(color: t.onPrimary),
            )
          : const Icon(Icons.send_rounded, size: 18),
      label: Text(
        submitting
            ? 'Sending…'
            : (!replacing
                ? 'Submit'
                : (adding ? 'Add to submission' : 'Replace submission')),
      ),
    );
    final p = progress;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (replacing) ...[
          SegmentedButton<bool>(
            showSelectedIcon: false,
            segments: const [
              ButtonSegment(value: true, label: Text('Add to it')),
              ButtonSegment(value: false, label: Text('Replace it')),
            ],
            selected: {adding},
            onSelectionChanged: submitting ? null : (v) => onMode(v.first),
          ),
          const SizedBox(height: 8),
          MutedText(
            adding
                ? 'These pages go after your earlier ones.'
                : 'Your earlier files are removed and only these are kept.',
            maxLines: 2,
          ),
          const SizedBox(height: 12),
        ],
        TextField(
          controller: controller,
          minLines: 4,
          maxLines: 10,
          inputFormatters: [LengthLimitingTextInputFormatter(5000)],
          textCapitalization: TextCapitalization.sentences,
          decoration: const InputDecoration(
            hintText: 'Type your answer (optional)',
          ),
        ),
        const SizedBox(height: 12),
        for (final f in files) ...[
          _FileChip(
            file: f,
            onRemove: submitting ? null : () => onRemoveFile(f),
          ),
          const SizedBox(height: 8),
        ],
        if (files.isNotEmpty) ...[
          Text(
            'Total ${_FileChip.humanSize(totalBytes)} of $maxTotalMb MB'
            '${over ? ' - this will not upload' : ''}',
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: over ? t.danger.fg : t.textSecondary,
                ),
          ),
          const SizedBox(height: 12),
        ],
        if (submitting && p != null) ...[
          _UploadBar(progress: p),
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
        MutedText(
          'Photos of your pages or PDFs, up to $maxTotalMb MB in all. '
          'A dropped connection carries on where it stopped.',
          maxLines: 3,
        ),
      ],
    );
  }
}

/// Bytes the server confirmed, then "Saving" while it checks and saves.
class _UploadBar extends StatelessWidget {
  const _UploadBar({required this.progress});
  final UploadProgress progress;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final pct = progress.saving ? 100 : (progress.fraction * 99).round();
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.info.bg,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.info.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  progress.saving
                      ? 'Saving your submission…'
                      : 'Uploading ${_FileChip.humanSize(progress.sent)} of '
                          '${_FileChip.humanSize(progress.total)}',
                  style: Theme.of(context)
                      .textTheme
                      .labelLarge
                      ?.copyWith(color: t.info.fg),
                ),
              ),
              Text(
                '$pct%',
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                  color: t.info.fg,
                  fontFeatures: const [FontFeature.tabularFigures()],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ProgressBar(
            value: progress.saving ? 1 : progress.fraction,
            color: t.info.fg,
          ),
        ],
      ),
    );
  }
}

class _FileChip extends StatelessWidget {
  const _FileChip({required this.file, required this.onRemove});
  final PlatformFile file;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 6, 4, 6),
      decoration: BoxDecoration(
        color: t.surface2,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          Icon(_iconFor(file.extension), color: t.primary, size: 22),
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
                MutedText(humanSize(file.size)),
              ],
            ),
          ),
          IconButton(
            onPressed: onRemove,
            icon: const Icon(Icons.close_rounded, size: 20),
            color: t.textSecondary,
            tooltip: 'Take out',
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
      case 'jpg':
      case 'jpeg':
      case 'png':
      case 'webp':
      case 'heic':
        return Icons.image_rounded;
      default:
        return Icons.insert_drive_file_rounded;
    }
  }

  static String humanSize(int bytes) {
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
                  child: BrandLoader(),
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
