import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/layout.dart';
import '../../core/design/surfaces.dart';
import '../../core/network/web_api.dart';
import '../content_player/content_player_screen.dart';
import '../content_player/qr_clip_player_screen.dart';
import '../content_player/report_clip.dart';

/// "Past paper question" (website milestone 102): the exact paper and question,
/// its solution and the class recordings it is solved in. The website's
/// `/api/student/past-papers/find` decides what a student gets.
class FoundClip {
  const FoundClip({required this.code, this.parts = ''});
  final String code;

  /// "Part (a)", only when several clips share the question.
  final String parts;
}

class FoundRecording {
  const FoundRecording({
    required this.contentId,
    required this.start,
    required this.title,
  });
  final String contentId;

  /// Seconds into the recording where the question starts.
  final int start;
  final String title;

  String get clock {
    String two(int v) => v.toString().padLeft(2, '0');
    final h = start ~/ 3600, m = start ~/ 60 % 60, s = two(start % 60);
    return h > 0 ? '$h:${two(m)}:$s' : '$m:$s';
  }
}

class FoundQuestion {
  const FoundQuestion({
    required this.n,
    this.topic = '',
    this.clips = const [],
    this.recordings = const [],
  });
  final int n;
  final String topic;
  final List<FoundClip> clips;
  final List<FoundRecording> recordings;
}

class FoundPaper {
  const FoundPaper({
    required this.session,
    required this.paper,
    required this.questions,
  });
  final String session;
  final String paper;
  final List<FoundQuestion> questions;
}

class FoundLevel {
  const FoundLevel({required this.title, required this.papers});
  final String title;
  final List<FoundPaper> papers;

  List<String> get sessions => {for (final p in papers) p.session}.toList();

  static List<Map<String, dynamic>> _maps(Object? rows) => [
        for (final r in (rows as List?) ?? const [])
          if (r is Map) Map<String, dynamic>.from(r),
      ];

  static String _text(Object? v) => (v ?? '').toString().trim();
  static int _int(Object? v) => (v as num?)?.toInt() ?? 0;

  static List<FoundLevel> listFrom(Object? data) => [
        for (final l in _maps(data is Map ? data['levels'] : null))
          FoundLevel(
            title: _text(l['title']),
            papers: [
              for (final p in _maps(l['papers']))
                FoundPaper(
                  session: _text(p['session']),
                  paper: _text(p['paper']),
                  questions: [
                    for (final q in _maps(p['questions']))
                      FoundQuestion(
                        n: _int(q['n']),
                        topic: _text(q['topic']),
                        clips: [
                          for (final c in _maps(q['clips']))
                            FoundClip(
                              code: _text(c['code']),
                              parts: _text(c['parts']),
                            ),
                        ],
                        recordings: [
                          for (final r in _maps(q['recordings']))
                            FoundRecording(
                              contentId: _text(r['content_id']),
                              start: _int(r['start']),
                              title: _text(r['title']),
                            ),
                        ],
                      ),
                  ],
                ),
            ],
          ),
      ];
}

/// Whether the student's level has it: Home and the Library ask only this,
/// the list itself loads on the past papers page. An error reads as "no".
final paperFinderOpenProvider = FutureProvider<bool>((ref) async {
  try {
    return await ref.read(webApiProvider).get(
          'dashboard/summary',
          (d) => d is Map && d['paper_finder'] == true,
        );
  } on Object {
    return false;
  }
});

final paperFinderProvider = FutureProvider<List<FoundLevel>>((ref) async {
  if (!await ref.watch(paperFinderOpenProvider.future)) return const [];
  try {
    return await ref
        .read(webApiProvider)
        .get('past-papers/find', FoundLevel.listFrom);
  } on Object {
    return const [];
  }
});

/// The pickers: course (only when there are several), session, paper, then
/// question with its topic beside the number. Its solution opens at once;
/// a question with more to choose from lists it below.
class FindQuestionSection extends StatefulWidget {
  const FindQuestionSection({
    super.key,
    required this.levels,
    this.onClip,
    this.onRecording,
  });
  final List<FoundLevel> levels;

  /// Open a clip or a recording; the players unless a test asks.
  final void Function(FoundClip clip, String title)? onClip;
  final void Function(FoundRecording recording)? onRecording;

  @override
  State<FindQuestionSection> createState() => _FindQuestionSectionState();
}

class _FindQuestionSectionState extends State<FindQuestionSection> {
  int _level = 0;
  String? _session;
  FoundPaper? _paper;
  FoundQuestion? _question;

  void _clip(FoundClip c) {
    final title = '${_paper!.paper} ${_paper!.session}, Q${_question!.n}';
    final open = widget.onClip;
    if (open != null) return open(c, title);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => QrClipPlayerScreen(
          code: c.code,
          title: title,
          place: const ClipPlace.finder(),
        ),
      ),
    );
  }

  void _recording(FoundRecording r) {
    final open = widget.onRecording;
    if (open != null) return open(r);
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ContentPlayerScreen(
          contentId: r.contentId,
          subjectId: '',
          title: r.title,
          startAt: r.start,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final levels = widget.levels;
    final level = levels[_level < levels.length ? _level : 0];
    final papers = [
      for (final p in level.papers)
        if (p.session == _session) p,
    ];
    final q = _question;
    Text line(String s) => Text(s, overflow: TextOverflow.ellipsis);
    return Glass(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const MutedText(
            'Choose the exam session, the paper and the question to watch '
            'its solution.',
            maxLines: 3,
          ),
          const SizedBox(height: 14),
          if (levels.length > 1) ...[
            DropdownButtonFormField<int>(
              isExpanded: true,
              initialValue: _level < levels.length ? _level : 0,
              decoration: const InputDecoration(labelText: 'Course'),
              items: [
                for (final (i, l) in levels.indexed)
                  DropdownMenuItem(value: i, child: line(l.title)),
              ],
              onChanged: (v) => setState(() {
                _level = v ?? 0;
                _session = null;
                _paper = null;
                _question = null;
              }),
            ),
            const SizedBox(height: 14),
          ],
          DropdownButtonFormField<String>(
            // A new choice above starts the ones below empty.
            key: ValueKey('session $_level'),
            isExpanded: true,
            initialValue: _session,
            decoration: const InputDecoration(labelText: 'Session'),
            items: [
              for (final s in level.sessions)
                DropdownMenuItem(value: s, child: line(s)),
            ],
            onChanged: (v) => setState(() {
              _session = v;
              final only = level.papers.where((p) => p.session == v).toList();
              _paper = only.length == 1 ? only.first : null;
              _question = null;
            }),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<FoundPaper>(
            key: ValueKey('paper $_level $_session'),
            isExpanded: true,
            initialValue: papers.contains(_paper) ? _paper : null,
            decoration: const InputDecoration(labelText: 'Paper'),
            items: papers.isEmpty
                ? null
                : [
                    for (final p in papers)
                      DropdownMenuItem(value: p, child: line(p.paper)),
                  ],
            onChanged: (v) => setState(() {
              _paper = v;
              _question = null;
            }),
          ),
          const SizedBox(height: 14),
          DropdownButtonFormField<FoundQuestion>(
            key: ValueKey('question $_level $_session ${_paper?.paper}'),
            isExpanded: true,
            initialValue: q,
            decoration: const InputDecoration(labelText: 'Question'),
            items: _paper == null
                ? null
                : [
                    for (final x in _paper!.questions)
                      DropdownMenuItem(
                        value: x,
                        child: line('Q${x.n}  ${x.topic}'.trim()),
                      ),
                  ],
            onChanged: (v) {
              if (v == null) return;
              setState(() => _question = v);
              if (v.clips.length == 1) _clip(v.clips.first);
            },
          ),
          if (q != null) ...[
            for (final c in q.clips) ...[
              const SizedBox(height: 14),
              FilledButton.icon(
                onPressed: () => _clip(c),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text(
                  c.parts.isEmpty ? 'Watch the solution' : 'Watch ${c.parts}',
                ),
              ),
            ],
            if (q.recordings.isNotEmpty) ...[
              const SizedBox(height: 18),
              Text(
                q.clips.isEmpty
                    ? 'Solved in your class videos'
                    : 'Also solved in your class videos',
                style: Theme.of(context).textTheme.titleSmall,
              ),
              for (final r in q.recordings) ...[
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () => _recording(r),
                  icon: const Icon(Icons.play_circle_outline_rounded),
                  label: Text('${r.title}, from ${r.clock}'),
                ),
              ],
            ],
          ],
        ],
      ),
    );
  }
}
