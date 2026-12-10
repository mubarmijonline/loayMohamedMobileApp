// Fake website answers and preview screens for the parent side (milestones
// 10 to 12). Owned by that area's work; see test/preview/areas/all.dart.
// Every name, mark and date here is made up.
import 'package:flutter/widgets.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/attendance_screen.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/child_screen.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/learning_screen.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/models.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/profile_screen.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/work_detail_screen.dart';
import 'package:loay_mohamed_elearning/features/parent/portal/work_screens.dart';

String _iso(int days) =>
    DateTime.now().toUtc().add(Duration(days: days)).toIso8601String();

const _child = {
  'id': 'u1',
  'name': 'Sara Ahmed',
  'first_name': 'Sara',
  'course_line': 'IGCSE Maths · June 2027',
  'classes': [
    {'id': 'c1', 'name': 'IGCSE Maths A', 'course_line': 'IGCSE Maths'},
    {'id': 'c2', 'name': 'AS Maths B', 'course_line': 'AS Maths'},
  ],
  'contacts': [
    {
      'id': 'k1',
      'name': 'Mona Hassan',
      'phone': '+201000000009',
      'class_id': 'c1',
      'class_name': 'IGCSE Maths A',
    },
  ],
};

Map<String, dynamic> _row(
  String id,
  String title,
  String kind,
  int due,
  List<String> states, {
  num? grade,
  num max = 100,
  String note = '',
  Map<String, dynamic>? completion,
}) =>
    {
      'id': id,
      'title': title,
      'kind': kind,
      'class_name': 'IGCSE Maths A',
      'due_at': _iso(due),
      'submitted_at': states.contains('submitted') ? _iso(due - 1) : null,
      'states': states,
      'score': grade == null
          ? null
          : {
              'grade': grade,
              'max': max,
              'percent': (100 * grade / max).round(),
            },
      'has_sheet': true,
      'completion': completion,
      'value': grade != null
          ? (100 * grade / max).round()
          : (completion == null ? null : completion['percent']),
      'note_preview': note,
    };

final _rows = [
  _row(
    'a3',
    'Exam 3: Paper 1H mock',
    'exam',
    -10,
    ['submitted', 'graded'],
    grade: 82,
    note: 'A strong paper. Circle theorem reasons cost marks.',
  ),
  _row(
    'a4',
    'Exam 2: Paper 2H mock',
    'exam',
    -30,
    ['submitted', 'graded'],
    grade: 74,
    note: 'Good progress on algebra.',
  ),
  _row('a6', 'Exam 4: Paper 1H', 'exam', 9, ['pending']),
  _row('a1', 'Homework 7: Circle theorems', 'homework', 2, ['pending']),
  _row('a2', 'Homework 6: Vectors', 'homework', -1, ['overdue']),
  _row(
    'a5',
    'Homework 5: Simultaneous equations',
    'homework',
    -12,
    ['submitted', 'graded'],
    grade: 27,
    max: 30,
  ),
  _row(
    'a7',
    'Homework 4: Indices',
    'homework',
    -19,
    ['submitted'],
    completion: {'percent': 80, 'pages_done': 4, 'pages_total': 5},
  ),
];

final _lessons = [
  for (final (i, t, p) in [
    (0, 'Circle theorems part 1', 100),
    (1, 'Circle theorems part 2', 46),
    (2, 'Tangents and chords', 0),
  ])
    {
      'id': 'v$i',
      'title': t,
      'group': 'Circles',
      'class_id': 'c1',
      'class_name': 'IGCSE Maths A',
      'duration_seconds': 1500 + i * 120,
      'percent': p,
      'watched': p >= 90,
      'last_watched_at': p > 0 ? _iso(-i - 1) : null,
      'thumbnail_url': '',
      'added_at': _iso(-20 + i),
    },
];

final _pdfs = [
  for (final (i, t) in [
    'Circles notes',
    'Algebra worksheet',
    'Vectors summary',
  ].indexed)
    {
      'id': 'p$i',
      'title': t,
      'group': 'Notes',
      'class_id': 'c1',
      'class_name': 'IGCSE Maths A',
      'added_at': _iso(-i * 3),
      'size': 300000,
      'file_url': '/api/parent/children/u1/session-pdfs/p$i/file',
      'thumbnail_url': '',
    },
];

const _note = 'Sara did well on algebra. Please ask her to give a reason for '
    'every circle theorem step; that cost her five marks.';

Object? parentWeb(String sub, Map<String, dynamic> q) {
  if (sub == 'me') {
    return {
      'parent': {
        'id': 'p1',
        'name': 'Ahmed Ali',
        'phone': '01000000001',
        'email': 'ahmed@example.test',
        'relation': 'father',
        'language': 'en',
      },
      'missing': <String>[],
      'children': [
        _child,
        {
          'id': 'u2',
          'name': 'Omar Ahmed',
          'first_name': 'Omar',
          'course_line': 'IGCSE Maths · June 2028',
          'classes': [
            {'id': 'c3', 'name': 'IGCSE Maths C', 'course_line': 'IGCSE'},
          ],
          'contacts': <Object>[],
        },
      ],
    };
  }
  if (!sub.startsWith('children/')) return null;
  final rest = sub.split('/').skip(2).join('/');
  if (rest == 'summary') {
    return {
      'exams': {'average': 78, 'marked': 2, 'best': 82},
      'homework': {'handed_in': 9, 'due': 12, 'average': 72, 'marked': 5},
      'attendance': {
        'rate': 92,
        'counts': {'present': 11, 'absent': 1},
        'total': 12,
        'online_this_week': {
          'attended': 1,
          'per_week': 2,
          'label': 'This week',
        },
      },
      'lessons': {'watched': 15, 'total': 24},
      'exam_trend': [
        {'id': 'a8', 'title': 'Exam 1', 'percent': 61},
        {'id': 'a4', 'title': 'Exam 2', 'percent': 74},
        {'id': 'a3', 'title': 'Exam 3', 'percent': 82},
      ],
      'latest_exam': {..._rows.first, 'parent_note': _note},
      'coming_up': [_rows[3], _rows[2]],
      'session_pdfs': _pdfs,
      'latest_pdfs': _pdfs.take(2).toList(),
      'latest_videos': _lessons.take(2).toList(),
      'contacts': _child['contacts'],
      'missed_streak': {
        'count': 2,
        'class_name': 'IGCSE Maths A',
        'missed': [
          {'title': 'Homework 6: Vectors', 'due_at': _iso(-1)},
          {'title': 'Homework 3: Ratio', 'due_at': _iso(-8)},
        ],
      },
    };
  }
  if (rest == 'assignments') return _rows;
  if (rest.startsWith('assignments/')) {
    return {
      ..._rows.first,
      'description': 'Paper 1H, calculator not allowed.',
      'released': true,
      'parent_note': _note,
      'feedback': '',
      'paper_url': '/api/parent/children/u1/assignments/a3/paper.pdf',
      'sheet_url': '/api/parent/children/u1/assignments/a3/sheet',
      'marking': {
        'parts': [
          {
            'label': 'Q1',
            'topic': 'Number',
            'max': 4,
            'awarded': 4,
            'comment': '',
          },
          {
            'label': 'Q2',
            'topic': 'Algebra',
            'max': 6,
            'awarded': 5,
            'comment': 'Sign slip in the last line',
          },
          {
            'label': 'Q3',
            'topic': 'Circles',
            'max': 5,
            'awarded': 2,
            'comment': 'Reason missing',
          },
        ],
        'strengths': ['Algebraic manipulation', 'Number work'],
        'priorities': ['Give reasons for circle theorems'],
        'target': 'Grade 9 by June',
      },
      'comments': [
        {
          'id': 'm1',
          'text': 'Well done, look at Q3 again.',
          'author_name': 'Mr. Loay',
          'created_at': _iso(-9),
          'replies': <Object>[],
        },
      ],
      'comparison': {
        'average': 71,
        'rank': {'position': 3, 'of': 24},
        'highest': 97,
        'spread': {
          'bands': [0, 0, 1, 2, 3, 5, 6, 4, 2, 1],
          'child_band': 8,
        },
      },
    };
  }
  if (rest == 'learning') {
    return {
      'lessons': _lessons,
      'past_papers': [
        {
          ..._lessons.first,
          'id': 'pp1',
          'title': 'June 2023 Paper 1H',
          'group': 'Past papers',
        },
      ],
      'session_pdfs': _pdfs,
      'sheets': [
        {
          'id': 'a1',
          'title': 'Homework 7: Circle theorems',
          'kind': 'homework',
          'class_name': 'IGCSE Maths A',
          'due_at': _iso(2),
          'file_url': '/api/parent/children/u1/assignments/a1/sheet',
        },
      ],
    };
  }
  if (rest == 'attendance') {
    return {
      'sessions': [
        for (final (i, s) in [
          'present',
          'present',
          'late',
          'absent',
          'excused',
        ].indexed)
          {
            'id': 's$i',
            'date': _iso(-i * 3),
            'title': 'Lesson ${12 - i}',
            'class_id': 'c1',
            'class_name': 'IGCSE Maths A',
            'status': s,
          },
      ],
      'counts': {'present': 11, 'late': 1, 'absent': 1, 'excused': 1},
      'total': 14,
      'rate': 92,
      'online': [
        {'week_start': _iso(-7), 'label': '', 'attended': 2, 'per_week': 2},
        {'week_start': _iso(-14), 'label': '', 'attended': 1, 'per_week': 2},
      ],
    };
  }
  if (rest == 'absences') {
    return {
      'requests': [
        {
          'id': 'r1',
          'class_id': 'c1',
          'class_name': 'IGCSE Maths A',
          'dates': [_iso(-6).substring(0, 10)],
          'reason': 'illness',
          'note': 'Fever',
          'status': 'approved',
          'decline_reason': '',
          'created_at': _iso(-6),
          'has_photo': false,
        },
      ],
      'classes': [
        {'id': 'c1', 'name': 'IGCSE Maths A'},
      ],
      'min_date': _iso(-7).substring(0, 10),
      'max_date': null,
    };
  }
  if (rest == 'notifications') return <Object>[];
  return null;
}

final _sara = ParentChild.fromJson(Map<String, dynamic>.from(_child));

/// Extra previews: name -> screen. Names starting with "parent" sign in as
/// the parent.
final parentScreens = <String, Widget Function()>{
  'parent-page': () => ParentChildScreen(child: _sara),
  'parent-exams': () => ParentExamsScreen(child: _sara),
  'parent-exam-detail': () =>
      ParentWorkDetailScreen(child: _sara, workId: 'a3'),
  'parent-assignments': () => ParentHomeworkScreen(child: _sara),
  'parent-learning': () => ParentLearningScreen(child: _sara),
  'parent-attendance': () => ParentAttendanceScreen(child: _sara),
  'parent-profile': () => const ParentProfileScreen(),
};
