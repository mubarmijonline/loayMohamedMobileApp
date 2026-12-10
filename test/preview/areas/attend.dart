// Fake website answers and preview screens for check-in (milestone 07) and
// the website's course list and profile (milestone 09). Made-up data.
import 'package:flutter/widgets.dart';
import 'package:loay_mohamed_elearning/features/attendance/attend_screen.dart';

String _iso(int days) =>
    DateTime.now().toUtc().add(Duration(days: days)).toIso8601String();

final _courses = [
  {
    '_id': 'c1',
    'name': 'IGCSE Maths 4MA1 - Group A',
    'level': 'IGCSE',
    'subject': 'Mathematics',
    'teacher_name': 'Mr. Loay Motawie',
    'exam_board': 'june_2027',
    'board': 'edexcel',
    'is_active': true,
    'homework_total': 12,
    'homework_done': 9,
    'quiz_total': 4,
    'quiz_done': 3,
    'video_total': 6,
    'video_watched': 2,
    'video_in_progress': 1,
    'past_paper_total': 30,
    'past_paper_watched': 8,
    'past_paper_in_progress': 2,
    'past_paper_percent': 27,
    'pending_tasks': 8,
    'completed_tasks': 14,
    'total_tasks': 22,
    'completion_percent': 64,
  },
  {
    '_id': 'c9',
    'name': 'IGCSE Further Pure - Group C',
    'level': 'IGCSE',
    'subject': 'Mathematics',
    'teacher_name': 'Mr. Loay Motawie',
    'exam_board': 'june_2027',
    'board': 'edexcel',
    'is_active': true,
    'awaiting_approval': true,
    'registered_at': _iso(-3),
  },
];

const _profile = {
  '_id': 'u1',
  'full_name': 'Sara Ahmed',
  'email': 'sara@example.test',
  'phone': '+201000000000',
  'parent_phone': '+201000000001',
  'parent_name': 'Ahmed Ali',
  'school': 'Example School',
  'grade': 10,
  'grades': [9, 10, 11, 12],
  'has_password': true,
  'member_since': '2025-09-14T10:00:00Z',
  'classes': [
    {'_id': 'c1', 'name': 'IGCSE Maths 4MA1 - Group A'},
  ],
};

/// The website route's `data` for `/api/v1/web/<sub>`, or null if this
/// area does not answer it.
Object? attendWeb(String sub, Map<String, dynamic> q) {
  if (sub == 'checkins/open') {
    return [
      {
        'session_id': 's1',
        'class_id': 'c1',
        'class_name': 'IGCSE Maths 4MA1 - Group A',
        'title': 'Lesson 12: Vectors',
        'opened_at': _iso(0),
        'checked_in': false,
      },
    ];
  }
  if (sub == 'classes') return _courses;
  if (sub == 'profile') return _profile;
  if (sub.startsWith('attend/')) {
    return {
      'status': 'present',
      'already': false,
      'session_title': 'Lesson 12: Vectors',
      'class_name': 'IGCSE Maths 4MA1 - Group A',
      'checked_in_at': _iso(0),
    };
  }
  return null;
}

/// Extra previews: name -> screen.
final attendScreens = <String, Widget Function()>{
  'attend-code': () => const AttendScreen(sessionId: 's1'),
  'attend-token': () => const AttendScreen(token: 'qr-token'),
};
