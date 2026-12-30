import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/brand_loader.dart';
import '../../core/design/tokens.dart';
import '../../core/env/app_env.dart';
import '../../core/error/error_mapper.dart';
import '../../core/network/web_api.dart';
import '../../core/providers.dart';

/// Where a question is in its classified book, by position, as the website
/// sends it: the server reads the rest from the book.
class ClipPlace {
  const ClipPlace({
    required this.book,
    required this.chapter,
    required this.topic,
    required this.question,
  });

  /// "Past paper question" (website milestone 102): no book, only the clip.
  const ClipPlace.finder()
      : book = 'finder',
        chapter = 0,
        topic = 0,
        question = 0;

  final String book;
  final int chapter;
  final int topic;
  final int question;

  Map<String, dynamic> toJson() => {
        'book': book,
        if (book != 'finder') ...{
          'chapter': chapter,
          'topic': topic,
          'question': question,
        },
      };
}

/// What can be wrong, as the server names it (services/clip_reports.py).
const kClipReasons = [
  ('wrong_question', 'It solves a different question'),
  ('cut_badly', 'It starts late or cuts off'),
  ('wrong_number', 'The question number is wrong'),
  ('other', 'Something else'),
];

typedef SendClipReport = Future<void> Function(
  String code,
  ClipPlace? place,
  String reason,
  String note,
);

/// Sends a report to the school's "Reported clips" list: with its place when
/// it was opened from the book, by its code alone when a QR was scanned.
final sendClipReportProvider = Provider<SendClipReport>(
  (ref) => (code, place, reason, note) async {
    final body = {'reason': reason, 'note': note};
    if (place != null) {
      await ref.read(webApiProvider).post<void>(
            'classified/report',
            body: {...body, ...place.toJson(), 'code': code},
            parse: (_) {},
          );
      return;
    }
    try {
      await ref.read(apiClientProvider).dio.post<dynamic>(
            '${AppEnv.I.apiV1Prefix}/student/qr/${Uri.encodeComponent(code)}'
            '/report',
            data: body,
          );
    } catch (e) {
      throw ErrorMapper.fromObject(e);
    }
  },
);

/// "Report" under a question's video, as on the website: say what is wrong,
/// confirm, and it becomes "Report sent".
class ReportClipButton extends ConsumerStatefulWidget {
  const ReportClipButton({
    super.key,
    required this.code,
    required this.label,
    this.place,
  });

  final String code;

  /// The question, as the confirmation names it.
  final String label;
  final ClipPlace? place;

  @override
  ConsumerState<ReportClipButton> createState() => _ReportClipButtonState();
}

class _ReportClipButtonState extends ConsumerState<ReportClipButton> {
  bool _sent = false;

  Future<void> _open() async {
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (_) => _ReportSheet(
        label: widget.label,
        send: (reason, note) => ref.read(sendClipReportProvider)(
          widget.code,
          widget.place,
          reason,
          note,
        ),
      ),
    );
    if (mounted && sent == true) setState(() => _sent = true);
  }

  @override
  Widget build(BuildContext context) {
    // The player's page is dark in both modes.
    final t = AppTokens.dark;
    if (_sent) {
      return Semantics(
        liveRegion: true,
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.check_circle_rounded, size: 18, color: t.success.fg),
              const SizedBox(width: 6),
              Text(
                'Report sent',
                style: TextStyle(
                  color: t.success.fg,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      );
    }
    return TextButton.icon(
      style: TextButton.styleFrom(
        foregroundColor: t.textSecondary,
        minimumSize: const Size(48, 48),
      ),
      onPressed: _open,
      icon: const Icon(Icons.flag_outlined, size: 18),
      label: const Text('Report'),
    );
  }
}

class _ReportSheet extends StatefulWidget {
  const _ReportSheet({required this.label, required this.send});

  final String label;
  final Future<void> Function(String reason, String note) send;

  @override
  State<_ReportSheet> createState() => _ReportSheetState();
}

class _ReportSheetState extends State<_ReportSheet> {
  final _note = TextEditingController();
  String? _reason;
  bool _confirming = false;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  bool get _other => _reason == 'other';
  bool get _ready =>
      _reason != null && (!_other || _note.text.trim().isNotEmpty);

  Future<void> _send() async {
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.send(_reason!, _note.text.trim());
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _confirming = false;
        _error = ErrorMapper.fromObject(e).message;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final text = Theme.of(context).textTheme;
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        20,
        0,
        20,
        20 + MediaQuery.viewInsetsOf(context).bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: _confirming ? _confirm(text) : _ask(text),
      ),
    );
  }

  List<Widget> _ask(TextTheme text) {
    final t = context.tokens;
    return [
      Text('What is wrong with this video?', style: text.titleLarge),
      if (_error != null) ...[
        const SizedBox(height: 10),
        Text(
          _error!,
          style: text.bodyMedium?.copyWith(color: t.danger.fg),
        ),
      ],
      const SizedBox(height: 8),
      for (final (key, words) in kClipReasons)
        Semantics(
          inMutuallyExclusiveGroup: true,
          checked: _reason == key,
          child: InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: () => setState(() => _reason = key),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 48),
              child: Row(
                children: [
                  Icon(
                    _reason == key
                        ? Icons.radio_button_checked_rounded
                        : Icons.radio_button_off_rounded,
                    color: _reason == key ? t.primary : t.textSecondary,
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text(words, style: text.bodyLarge)),
                ],
              ),
            ),
          ),
        ),
      const SizedBox(height: 8),
      TextField(
        controller: _note,
        minLines: 2,
        maxLines: 4,
        maxLength: 500,
        onChanged: (_) => setState(() {}),
        decoration: InputDecoration(
          labelText: _other ? 'What is wrong?' : 'Note (optional)',
        ),
      ),
      const SizedBox(height: 8),
      FilledButton(
        onPressed: _ready
            ? () {
                FocusScope.of(context).unfocus();
                setState(() => _confirming = true);
              }
            : null,
        child: const Text('Send report'),
      ),
    ];
  }

  List<Widget> _confirm(TextTheme text) {
    final what = _other
        ? _note.text.trim()
        : kClipReasons.firstWhere((r) => r.$1 == _reason).$2;
    return [
      Text('Are you sure?', style: text.titleLarge),
      const SizedBox(height: 10),
      Text(
        'You are reporting the video of ${widget.label}: "$what".',
        style: text.bodyLarge,
      ),
      const SizedBox(height: 20),
      FilledButton(
        onPressed: _busy ? null : _send,
        child: _busy
            ? const SizedBox(width: 22, height: 22, child: BrandLoader())
            : const Text('Yes, send report'),
      ),
      const SizedBox(height: 4),
      TextButton(
        onPressed: _busy ? null : () => setState(() => _confirming = false),
        child: const Text('Back'),
      ),
    ];
  }
}
