import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../core/design/layout.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../_shared/models.dart';
import 'assignment_web.dart';

/// What the team wrote to this student about one piece of work, with the
/// student's replies under each comment (website `AssignmentComments.tsx`).
/// Shown as soon as it is posted, before any mark exists.
class CommentsCard extends ConsumerStatefulWidget {
  const CommentsCard({
    super.key,
    required this.assignmentId,
    required this.comments,
    required this.onChange,
  });

  final String assignmentId;
  final List<AssignmentComment> comments;
  final void Function(List<AssignmentComment>) onChange;

  @override
  ConsumerState<CommentsCard> createState() => _CommentsCardState();
}

class _CommentsCardState extends ConsumerState<CommentsCard> {
  final _draft = TextEditingController();
  String? _replyTo;
  bool _busy = false;
  String? _error;
  late List<AssignmentComment> _comments = widget.comments;

  @override
  void didUpdateWidget(CommentsCard old) {
    super.didUpdateWidget(old);
    if (old.comments != widget.comments) _comments = widget.comments;
  }

  @override
  void dispose() {
    _draft.dispose();
    super.dispose();
  }

  Future<void> _run(
    Future<List<AssignmentComment>> Function() call,
    String failure,
  ) async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final threads = await call();
      if (!mounted) return;
      setState(() {
        _comments = threads;
        _replyTo = null;
        _draft.clear();
      });
      widget.onChange(threads);
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = e is AppFailure ? e.message : failure);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _send(AssignmentComment c) {
    final text = _draft.text.trim();
    if (text.isEmpty) return;
    _run(
      () => ref
          .read(assignmentWebProvider)
          .reply(widget.assignmentId, c.id, text),
      'Your reply could not be sent. Please try again.',
    );
  }

  void _delete(AssignmentComment reply) => _run(
        () => ref
            .read(assignmentWebProvider)
            .deleteReply(widget.assignmentId, reply.id),
        'That reply could not be deleted.',
      );

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    if (_comments.isEmpty) return const SizedBox.shrink();
    return SectionCard(
      title: 'Comments',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: t.danger.bg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: t.danger.line),
              ),
              child: Text(_error!, style: TextStyle(color: t.danger.fg)),
            ),
            const SizedBox(height: 12),
          ],
          for (final (i, c) in _comments.indexed) ...[
            if (i > 0) const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: t.hover,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _Line(item: c),
                  for (final r in c.replies)
                    Container(
                      margin: const EdgeInsets.only(top: 10, left: 12),
                      padding: const EdgeInsets.only(left: 10),
                      decoration: BoxDecoration(
                        border: Border(
                          left: BorderSide(color: t.border, width: 2),
                        ),
                      ),
                      child: _Line(
                        item: r,
                        onDelete: r.mine && !_busy ? () => _delete(r) : null,
                      ),
                    ),
                  const SizedBox(height: 6),
                  if (_replyTo == c.id) ...[
                    const SizedBox(height: 6),
                    TextField(
                      controller: _draft,
                      autofocus: true,
                      minLines: 2,
                      maxLines: 6,
                      inputFormatters: [LengthLimitingTextInputFormatter(2000)],
                      textCapitalization: TextCapitalization.sentences,
                      decoration: InputDecoration(
                        hintText: 'Reply to ${c.authorName}',
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      children: [
                        TextButton(
                          onPressed: _busy
                              ? null
                              : () => setState(() {
                                    _replyTo = null;
                                    _draft.clear();
                                  }),
                          child: const Text('Cancel'),
                        ),
                        FilledButton(
                          onPressed: _busy || _draft.text.trim().isEmpty
                              ? null
                              : () => _send(c),
                          child: const Text('Send reply'),
                        ),
                      ],
                    ),
                  ] else
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: _busy
                            ? null
                            : () => setState(() {
                                  _replyTo = c.id;
                                  _draft.clear();
                                }),
                        icon: const Icon(Icons.reply_rounded, size: 18),
                        label: const Text('Reply'),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.item, this.onDelete});
  final AssignmentComment item;
  final VoidCallback? onDelete;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final text = Theme.of(context).textTheme;
    final when = item.createdAt == null
        ? ''
        : ' · ${DateFormat('d MMM, HH:mm').format(item.createdAt!.toLocal())}';
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Flexible(
              child: Text(
                item.mine ? 'You' : item.authorName,
                style: text.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                '${item.authorRole}$when',
                style: text.bodySmall?.copyWith(color: t.textSecondary),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            if (onDelete != null)
              IconButton(
                onPressed: onDelete,
                icon: const Icon(Icons.delete_outline_rounded, size: 20),
                tooltip: 'Delete your reply',
                color: t.textSecondary,
              ),
          ],
        ),
        const SizedBox(height: 4),
        SelectableText(item.text, style: text.bodyMedium),
      ],
    );
  }
}
