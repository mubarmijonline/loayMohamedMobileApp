import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/features/content_player/report_clip.dart';
import 'package:loay_mohamed_elearning/features/library/classified.dart';
import 'package:loay_mohamed_elearning/features/library/classified_section.dart';

/// Owner, 2026-12-22: a past papers book is picked by exam, then by question
/// with its topic's name beside the number.
void main() {
  final book = ClassifiedBook.fromJson({
    'book': 'l2-past-papers',
    'title': 'Nile L2 Past Papers',
    'chapters': [
      {
        'name': 'May/June 2016 Paper 1',
        'topics': [
          {
            'name': 'Vectors',
            'questions': [
              {'n': 1, 'code': 'A1'},
            ],
          },
        ],
      },
      {
        'name': 'May/June 2017 Paper 1',
        'topics': [
          {
            'name': 'Radians',
            'questions': [
              {'n': 1, 'code': null},
            ],
          },
          {
            'name': 'Logs',
            'questions': [
              {'n': 2, 'code': 'B2'},
            ],
          },
        ],
      },
    ],
  });

  test('only a past papers book is picked by exam', () {
    expect(book.byPaper, isTrue);
    expect(
      ClassifiedBook.fromJson({'title': 'Nile L2 Classified Paper 1'}).byPaper,
      isFalse,
    );
  });

  testWidgets('the exam, then its question beside its topic, plays the clip',
      (tester) async {
    ClassifiedQuestion? played;
    ClipPlace? at;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: PaperPickers(
            book: book,
            onPlay: (q, place) {
              played = q;
              at = place;
            },
          ),
        ),
      ),
    );
    await tester.tap(find.text('Exam'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('May/June 2017 Paper 1').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Question'));
    await tester.pumpAndSettle();
    expect(find.text('Q1  Radians (no video yet)'), findsWidgets);
    await tester.tap(find.text('Q2  Logs').last);
    await tester.pumpAndSettle();
    expect(played?.code, 'B2');
    expect(at?.toJson(), {
      'book': 'l2-past-papers',
      'chapter': 1,
      'topic': 1,
      'question': 0,
    });
    expect(find.text('Watch the solution'), findsOneWidget);
  });

  testWidgets('a book without question numbers: the topic, then its page',
      (tester) async {
    final old = ClassifiedBook.fromJson({
      'book': 'a2-camb-pure-2',
      'title': 'A2 Cambridge Classified Pure Part 2',
      'by_page': true,
      'chapters': [
        {
          'name': 'Integration',
          'topics': [
            {
              'name': 'Integration',
              'questions': [
                {
                  'n': '7, page 40',
                  'page': 40,
                  'source': '9709/31/O/N/16 Q7',
                  'code': 'C3',
                },
                {
                  'n': '6, page 41',
                  'page': 41,
                  'source': '9709/33/O/N/16 Q6',
                  'code': null,
                },
              ],
            },
          ],
        },
      ],
    });
    expect(old.byPage, isTrue);
    expect(book.byPage, isFalse);
    ClassifiedQuestion? played;
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light(),
        home: Scaffold(
          body: PaperPickers(book: old, onPlay: (q, _) => played = q),
        ),
      ),
    );
    await tester.tap(find.text('Topic'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Integration, pages 40 to 41').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Page'));
    await tester.pumpAndSettle();
    expect(
      find.text('Page 41  9709/33/O/N/16 Q6 (no video yet)'),
      findsWidgets,
    );
    await tester.tap(find.text('Page 40  9709/31/O/N/16 Q7').last);
    await tester.pumpAndSettle();
    expect(played?.code, 'C3');
  });
}
