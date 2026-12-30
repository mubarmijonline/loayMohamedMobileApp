import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/features/content_player/report_clip.dart';
import 'package:loay_mohamed_elearning/features/library/find_question.dart';

/// Owner, 2026-12-25: students search the exact paper and question on the
/// past papers page (website milestone 102).
void main() {
  final levels = FoundLevel.listFrom({
    'levels': [
      {
        'title': 'AS Edexcel',
        'papers': [
          {
            'session': 'January 2024',
            'paper': 'P1',
            'questions': [
              {
                'n': 3,
                'topic': 'Indices',
                'clips': [
                  {'code': 'A1', 'parts': ''},
                ],
                'recordings': <Object>[],
              },
              {
                'n': 4,
                'topic': 'Quadratics',
                'clips': [
                  {'code': 'B1', 'parts': 'Part (a)'},
                  {'code': 'B2', 'parts': 'Part (b)'},
                ],
                'recordings': [
                  {'content_id': 'c9', 'start': 372, 'title': 'P1 Jan 2024'},
                ],
              },
            ],
          },
        ],
      },
      {
        'title': 'A2 Edexcel',
        'papers': [
          {
            'session': 'June 2023',
            'paper': 'P3',
            'questions': [
              {'n': 1, 'topic': 'Vectors', 'clips': <Object>[]},
            ],
          },
        ],
      },
    ],
  });

  testWidgets('session, the only paper, question, its parts and recordings',
      (tester) async {
    final clips = <String>[], recordings = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: SingleChildScrollView(
            child: FindQuestionSection(
              levels: levels,
              onClip: (c, title) => clips.add('${c.code} $title'),
              onRecording: (r) => recordings.add('${r.contentId} ${r.start}'),
            ),
          ),
        ),
      ),
    );

    Future<void> pick(String label, String value) async {
      await tester.tap(find.text(label).first);
      await tester.pumpAndSettle();
      await tester.tap(find.text(value).last);
      await tester.pumpAndSettle();
    }

    // The session has one paper, so the question comes next.
    await pick('Session', 'January 2024');
    expect(find.text('P1'), findsOneWidget);
    await pick('Question', 'Q3  Indices');
    expect(clips, ['A1 P1 January 2024, Q3']); // one clip opens at once
    expect(find.text('Watch the solution'), findsOneWidget);

    await pick('Q3  Indices', 'Q4  Quadratics');
    expect(clips, hasLength(1)); // several parts: the student chooses
    await tester.tap(find.text('Watch Part (b)'));
    expect(clips.last, 'B2 P1 January 2024, Q4');
    await tester.tap(find.text('P1 Jan 2024, from 6:12'));
    expect(recordings, ['c9 372']);

    // Another course starts the pickers over.
    await pick('AS Edexcel', 'A2 Edexcel');
    expect(find.text('Watch Part (b)'), findsNothing);
    await tester.tap(find.text('Session').first);
    await tester.pumpAndSettle();
    expect(find.text('June 2023'), findsWidgets);
    expect(find.text('January 2024'), findsNothing);
  });

  test('a report from here names no book place', () {
    expect(const ClipPlace.finder().toJson(), {'book': 'finder'});
  });

  test('an empty or odd answer gives no levels', () {
    expect(FoundLevel.listFrom(null), isEmpty);
    expect(FoundLevel.listFrom({'levels': <Object>[]}), isEmpty);
  });
}
