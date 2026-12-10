// Fake website answers and preview screens for homework and exams
// (milestones 04, 05, 08). Every name, mark and date is made up.
import 'package:flutter/widgets.dart';

String _iso(int days) =>
    DateTime.now().toUtc().add(Duration(days: days)).toIso8601String();

const _cls = 'c1';
const _className = 'IGCSE Maths 4MA1 - Group A';

Map<String, dynamic> _row(
  String id,
  String title,
  String type,
  int due,
  String status, {
  num? grade,
  String? letter,
  num max = 100,
  Map<String, dynamic>? completion,
  Map<String, dynamic>? guest,
}) =>
    {
      '_id': id,
      'title': title,
      'type': type,
      'description': 'Answer every question. Show your working.',
      'class_id': guest == null ? _cls : 'c9',
      'class_name': guest == null ? _className : 'IGCSE Maths - Group B',
      'due_at': _iso(due),
      'created_at': _iso(due - 5),
      'submission_status': status,
      'submission_states': [
        if (status == 'graded') 'submitted',
        status,
      ],
      'grade': grade,
      'grade_letter': letter,
      'max_score': max,
      'is_graded': true,
      if (completion != null) 'completion': completion,
      if (guest != null) 'guest_of': guest,
    };

final _list = [
  _row('a1', 'Homework 7: Circle theorems', 'homework', 2, 'pending', max: 40),
  _row('a2', 'Homework 6: Vectors', 'homework', -1, 'overdue', max: 30),
  _row(
    'a3',
    'Exam 3: Paper 1H mock',
    'quiz',
    -10,
    'graded',
    grade: 82,
    letter: '8',
  ),
  _row(
    'a5',
    'Homework 5: Simultaneous equations',
    'homework',
    -12,
    'submitted',
    max: 30,
    completion: {'percent': 60, 'pages_done': 3, 'pages_total': 5},
  ),
  _row(
    'a4',
    'Exam 2: Paper 2H mock',
    'quiz',
    -30,
    'graded',
    grade: 74,
    letter: '7',
  ),
  _row(
    'a6',
    'Exam 1: Mixed topics',
    'quiz',
    -45,
    'graded',
    grade: 66,
    letter: '6',
    guest: {'class_id': 'c9', 'class_name': 'IGCSE Maths - Group B'},
  ),
];

Map<String, dynamic> _comment(
  String id,
  String text,
  String who,
  String role,
  int days, {
  bool mine = false,
  List<Map<String, dynamic>> replies = const [],
}) =>
    {
      'id': id,
      'text': text,
      'author_name': who,
      'author_role': role,
      'created_at': _iso(days),
      'mine': mine,
      'replies': replies,
    };

/// The website route's `data` for `/api/v1/web/<sub>`, or null.
Object? examsWeb(String sub, Map<String, dynamic> q) {
  if (sub == 'assignments') {
    final type = q['type'];
    return type == null
        ? _list
        : _list.where((a) => a['type'] == type).toList();
  }
  if (sub == 'assignments/a3') {
    return {
      ..._list[2],
      'marking_progress': 'none',
      'self_mark': {
        'allowed': false,
        'status': 'available',
        'can_mark': false,
      },
      'comments': [
        _comment(
          'm1',
          'Good work. Look at Q3 again: name the theorem you use.',
          'Mr. Loay Motawie',
          'Teacher',
          -9,
          replies: [
            _comment(
              'r1',
              'I will, thank you.',
              'Sara Ahmed',
              'Student',
              -8,
              mine: true,
            ),
          ],
        ),
      ],
      'submission': {
        'released': true,
        'files': [
          {
            'filename': 'Exam 3 answers.pdf',
            'parts': [
              {'name': 'Exam 3 answers.pdf', 'pages': 6},
            ],
          },
        ],
      },
    };
  }
  if (sub == 'assignments/a1') {
    return {
      ..._list[0],
      'marking_progress': 'none',
      'self_mark': {'allowed': true, 'status': 'available', 'can_mark': true},
      'comments': [
        _comment(
          'm2',
          'Remember to photograph every page, in order.',
          'Ms. Hana',
          'Assistant',
          -1,
        ),
      ],
    };
  }
  return null;
}

/// Extra previews: name -> screen.
final examsScreens = <String, Widget Function()>{};
