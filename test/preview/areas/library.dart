// Fake website answers and preview screens for the library area: session
// PDFs and past paper videos (milestone 06). Every name here is made up.
import 'package:flutter/widgets.dart';
import 'package:loay_mohamed_elearning/features/library/past_papers_screen.dart';
import 'package:loay_mohamed_elearning/features/library/session_pdfs_screen.dart';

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

Object? libraryWeb(String sub, Map<String, dynamic> q) {
  if (sub == 'session-pdfs') return libraryPdfs;
  if (sub == 'content' && q['kind'] == 'past_paper') return libraryPastPapers;
  return null;
}

final libraryScreens = <String, Widget Function()>{
  'pdfs': () => const SessionPdfsScreen(),
  'past-papers': () => const PastPaperVideosScreen(),
};
