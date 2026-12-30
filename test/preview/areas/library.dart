// Fake website answers and preview screens for the library area: session
// PDFs and past paper videos (milestone 06). Every name here is made up.
import 'package:flutter/material.dart';
import 'package:loay_mohamed_elearning/app/app_shell.dart';
import 'package:loay_mohamed_elearning/features/library/classified_section.dart';
import 'package:loay_mohamed_elearning/features/library/find_question.dart';
import 'package:loay_mohamed_elearning/features/library/past_papers_screen.dart';
import 'package:loay_mohamed_elearning/features/library/session_pdfs_screen.dart';
import 'package:loay_mohamed_elearning/features/notifications/notifications_screen.dart';

const _course = 'IGCSE Maths 4MA1 - Group A';
const _course2 = 'AS Pure 1 - Group B';

Map<String, dynamic> _pdf(
  String id,
  String title,
  String group,
  int kb, [
  String course = _course,
]) =>
    {
      '_id': id,
      'title': title,
      'group_title': group,
      'filename': '$title.pdf',
      'size': kb * 1024,
      'class_id': course == _course ? 'c1' : 'c2',
      'class_name': course,
      'created_at': '2026-12-01T10:00:00',
      'file_url': '/api/student/session-pdfs/$id/file',
      // No thumbnail answers in the preview: the plain PDF tile shows.
      'thumbnail_url': '/api/student/session-pdfs/$id/thumbnail',
    };

final libraryPdfs = [
  _pdf('p1', 'Circle theorems notes', 'Circles', 820),
  _pdf('p2', 'Circle theorems worksheet', 'Circles', 340),
  _pdf('p3', 'Tangents practice', 'Circles', 1900),
  _pdf('p4', 'Quadratics summary', 'Algebra', 410),
  _pdf('p5', 'Completing the square drill', 'Algebra', 260),
  _pdf('p6', 'Differentiation notes', 'Calculus', 1200, _course2),
];

Map<String, dynamic> _video(
  String id,
  String title,
  String group,
  int pct, {
  bool watched = false,
  String course = _course,
  int minutes = 28,
}) =>
    {
      '_id': id,
      'title': title,
      'type': 'video',
      'group_title': group,
      'class_id': course == _course ? 'c1' : 'c2',
      'class_name': course,
      'duration_seconds': minutes * 60,
      'order_index': 0,
      'provider': 'drive',
      'watched': watched,
      'completion_percent': pct,
      'created_at': '2026-11-20T10:00:00',
      'kind': 'past_paper',
    };

final libraryPastPapers = [
  _video('pp1', '4MA1/1H June 2023', 'Paper 1H', 100, watched: true),
  _video('pp2', '4MA1/1H January 2023', 'Paper 1H', 46, minutes: 31),
  _video('pp3', '4MA1/1H June 2022', 'Paper 1H', 0, minutes: 26),
  _video('pp4', '4MA1/2H June 2023', 'Paper 2H', 12, minutes: 34),
  _video('pp5', '4MA1/2H January 2023', 'Paper 2H', 0, minutes: 29),
  _video('pp6', '9709/12 May 2024', 'Paper 1', 0, course: _course2),
];

Map<String, dynamic> _q(int n, String source, {bool clip = true}) =>
    {'n': n, 'source': source, 'code': clip ? 'C$n' : null};

/// A classified book as the website's `/api/student/classified` sends it.
final libraryClassified = {
  'books': [
    {
      'book': 'ol-1h',
      'title': 'OL Modular 1H',
      'videos': 6,
      'chapters': [
        {
          'name': 'Number',
          'topics': [
            {
              'name': 'Fractions and decimals',
              'questions': [
                _q(1, '4MA1/1H June 2019 Q1'),
                _q(2, '4MA1/1H Jan 2020 Q3'),
                _q(3, '4MA1/1H June 2021 Q2', clip: false),
              ],
            },
            {
              'name': 'Percentages',
              'questions': [
                _q(4, '4MA1/1H Nov 2020 Q5'),
                _q(5, '4MA1/1H June 2022 Q4'),
              ],
            },
          ],
        },
        {
          'name': 'Algebra',
          'topics': [
            {
              'name': 'Simultaneous equations',
              'questions': [
                _q(6, '4MA1/1H Jan 2023 Q9'),
                _q(7, '4MA1/1H June 2023 Q8'),
                _q(8, '4MA1/1H Jan 2024 Q11', clip: false),
              ],
            },
          ],
        },
        {
          'name': 'Geometry',
          'topics': [
            {
              'name': 'Circle theorems',
              'questions': [_q(9, '4MA1/1H June 2024 Q14', clip: false)],
            },
          ],
        },
      ],
    },
  ],
  'watermark': 'Sara Ahmed · +201000000000',
};

/// "Past paper question", as `/api/student/past-papers/find` sends it.
final libraryFinder = {
  'levels': [
    {
      'level': 'as-edexcel',
      'title': 'AS Edexcel',
      'papers': [
        {
          'session': 'January 2024',
          'paper': 'P1 (WMA11/01)',
          'questions': [
            {
              'n': 4,
              'topic': 'Quadratics',
              'clips': [
                {'code': 'B1', 'parts': 'Part (a)'},
                {'code': 'B2', 'parts': 'Part (b)'},
              ],
              'recordings': [
                {'content_id': 'pp2', 'start': 372, 'title': 'P1 January 2024'},
              ],
            },
          ],
        },
      ],
    },
  ],
};

Object? libraryWeb(String sub, Map<String, dynamic> q) {
  if (sub == 'dashboard/summary') return {'paper_finder': true};
  if (sub == 'past-papers/find') return libraryFinder;
  if (sub == 'classified') return libraryClassified;
  if (sub == 'session-pdfs') return libraryPdfs;
  if (sub == 'content' && q['kind'] == 'past_paper') return libraryPastPapers;
  return null;
}

final libraryScreens = <String, Widget Function()>{
  'pdfs': () => const SessionPdfsScreen(),
  'past-papers': () => const PastPaperVideosScreen(),
  'find-question': () => Scaffold(
        body: SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(16),
            child: FindQuestionSection(
              levels: FoundLevel.listFrom(libraryFinder),
            ),
          ),
        ),
      ),
  'library': () => const AppShell(initialIndex: 3),
  'classified': () => const ClassifiedScreen(),
  'notifications': () => const _Pushed(NotificationsScreen()),
};

/// A screen as it looks pushed over the app (with its back bar), not as a
/// tab.
class _Pushed extends StatelessWidget {
  const _Pushed(this.child);
  final Widget child;

  @override
  Widget build(BuildContext context) => Navigator(
        onGenerateRoute: (_) =>
            MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
        onGenerateInitialRoutes: (navigator, _) => [
          MaterialPageRoute<void>(builder: (_) => const SizedBox.shrink()),
          MaterialPageRoute<void>(builder: (_) => child),
        ],
      );
}
