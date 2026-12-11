import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/design/tokens.dart';
import '../../core/error/failures.dart';
import '../_shared/models.dart';
import 'assignment_web.dart';
import '../../core/design/brand_loader.dart';

/// "Mark my paper": a student marks their own homework against the mark
/// scheme, once, or again when the teacher approves another attempt
/// (website `SelfMarkCard.tsx`; server `self-mark` routes). Exams are never
/// self-marked; the server decides when this shows.
class SelfMarkCard extends ConsumerStatefulWidget {
  const SelfMarkCard({
    super.key,
    required this.assignmentId,
    required this.state,
    required this.onMarked,
  });

  final String assignmentId;
  final SelfMarkState state;
  final VoidCallback onMarked;

  @override
  ConsumerState<SelfMarkCard> createState() => _SelfMarkCardState();
}

class _SelfMarkCardState extends ConsumerState<SelfMarkCard> {
  bool _busy = false;
  bool _asked = false;
  String? _error;
  String? _held;

  Future<void> _mark() async {
    final s = widget.state;
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Mark this paper now?'),
        content: Text(
          s.status == 'granted'
              ? 'This uses the extra attempt your teacher approved.'
              : 'This is your one attempt for this assignment. Make sure you '
                  'have uploaded your final work before you continue.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Mark my paper'),
          ),
        ],
      ),
    );
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final held =
          await ref.read(assignmentWebProvider).selfMark(widget.assignmentId);
      if (!mounted) return;
      setState(() => _held = held);
      widget.onMarked();
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error =
            e is AppFailure ? e.message : 'Marking failed. Please try again.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _askAgain() async {
    final reason = TextEditingController();
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: const Text('Ask to mark again'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Tell your teacher why you would like another attempt.'),
            const SizedBox(height: 12),
            TextField(
              controller: reason,
              autofocus: true,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(
                hintText: 'I re-uploaded my working for question 4…',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(c, true),
            child: const Text('Send request'),
          ),
        ],
      ),
    );
    final text = reason.text;
    reason.dispose();
    if (ok != true || !mounted) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref
          .read(assignmentWebProvider)
          .requestSelfMark(widget.assignmentId, text);
      if (mounted) setState(() => _asked = true);
    } catch (e) {
      if (!mounted) return;
      setState(
        () => _error =
            e is AppFailure ? e.message : 'Could not send your request.',
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final s = widget.state;
    if (!s.allowed) return const SizedBox.shrink();
    final pending = s.status == 'pending' || _asked;

    Widget box(Tone tone, String text) => Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: tone.bg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: tone.line),
          ),
          child: Text(text, style: TextStyle(color: tone.fg)),
        );

    return SectionCard(
      title: 'Mark my paper',
      trailing: s.status == 'granted'
          ? ToneChip(
              label: 'Another attempt approved',
              tone: t.success,
              outlined: false,
            )
          : Icon(Icons.auto_awesome_rounded, color: t.primary),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_error != null) ...[
            box(t.danger, _error!),
            const SizedBox(height: 12),
          ],
          if (_held != null) ...[
            box(t.info, _held!),
            const SizedBox(height: 12),
          ],
          if (_busy)
            const Row(
              children: [
                SizedBox(
                  width: 20,
                  height: 20,
                  child: BrandLoader(),
                ),
                SizedBox(width: 12),
                Expanded(
                  child: MutedText(
                    'Marking your paper against the mark scheme. This takes '
                    'about a minute.',
                    maxLines: 3,
                  ),
                ),
              ],
            )
          else if (s.canMark) ...[
            MutedText(
              'Get your paper marked now against the official mark scheme, '
              'with your marks, corrections on every page and written '
              'feedback.${s.status == 'available' ? ' You can do this once.' : ''}',
              maxLines: 5,
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _mark,
              icon: const Icon(Icons.auto_awesome_rounded, size: 18),
              label: const Text('Mark my paper'),
            ),
          ] else if (pending)
            box(
              t.info,
              'You have asked to mark this again. Your teacher or an '
              'assistant will review the request.',
            )
          else ...[
            const MutedText(
              'You have already marked this assignment. If you have changed '
              'your work, or something looks wrong, you can ask to mark it '
              'again.',
              maxLines: 5,
            ),
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: _askAgain,
              child: const Text('Ask to mark again'),
            ),
          ],
        ],
      ),
    );
  }
}
