import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/design/bones.dart';
import '../../core/design/tokens.dart';
import '../../core/network/web_api.dart';

/// The student's courses as the website lists them
/// (`/api/student/classes?include=awaiting`): progress per course, the exam
/// board, past paper videos as a completion of their own, and the courses
/// registered for through the class form and not yet approved.
class WebCourse {
  const WebCourse({
    required this.id,
    required this.name,
    this.level = '',
    this.subject = '',
    this.teacherName = '',
    this.examBoard = '',
    this.board = '',
    this.isActive = true,
    this.awaitingApproval = false,
    this.registeredAt,
    this.homeworkDone = 0,
    this.homeworkTotal = 0,
    this.quizDone = 0,
    this.quizTotal = 0,
    this.videoWatched = 0,
    this.videoTotal = 0,
    this.videoInProgress = 0,
    this.pastPaperWatched = 0,
    this.pastPaperTotal = 0,
    this.pastPaperPercent = 0,
    this.pendingTasks = 0,
    this.completionPercent = 0,
  });

  final String id;
  final String name;
  final String level;
  final String subject;
  final String teacherName;

  /// The sitting, e.g. `june_2027`.
  final String examBoard;

  /// The board itself: `edexcel`, `cambridge` or `cnise`.
  final String board;
  final bool isActive;

  /// Registered through the class form, waiting for the team.
  final bool awaitingApproval;
  final DateTime? registeredAt;
  final int homeworkDone;
  final int homeworkTotal;
  final int quizDone;
  final int quizTotal;
  final int videoWatched;
  final int videoTotal;
  final int videoInProgress;
  final int pastPaperWatched;
  final int pastPaperTotal;
  final int pastPaperPercent;
  final int pendingTasks;
  final int completionPercent;

  static int _i(Object? v) =>
      v is num ? v.round() : int.tryParse('${v ?? ''}') ?? 0;

  factory WebCourse.fromJson(Map<String, dynamic> j) => WebCourse(
        id: (j['_id'] ?? j['id'] ?? '').toString(),
        name: (j['name'] ?? 'Class').toString(),
        level: (j['level'] ?? '').toString(),
        subject: (j['subject'] ?? '').toString(),
        teacherName: (j['teacher_name'] ?? '').toString(),
        examBoard: (j['exam_board'] ?? '').toString(),
        board: (j['board'] ?? '').toString().toLowerCase(),
        isActive: j['is_active'] != false,
        awaitingApproval: j['awaiting_approval'] == true,
        registeredAt: DateTime.tryParse((j['registered_at'] ?? '').toString()),
        homeworkDone: _i(j['homework_done']),
        homeworkTotal: _i(j['homework_total']),
        quizDone: _i(j['quiz_done']),
        quizTotal: _i(j['quiz_total']),
        videoWatched: _i(j['video_watched']),
        videoTotal: _i(j['video_total']),
        videoInProgress: _i(j['video_in_progress']),
        pastPaperWatched: _i(j['past_paper_watched']),
        pastPaperTotal: _i(j['past_paper_total']),
        pastPaperPercent: _i(j['past_paper_percent']),
        pendingTasks: _i(j['pending_tasks']),
        completionPercent: _i(j['completion_percent']),
      );

  static List<WebCourse> listFrom(Object? data) => [
        if (data is List)
          for (final row in data)
            if (row is Map) WebCourse.fromJson(Map<String, dynamic>.from(row)),
      ];

  /// The board's full name, or null when the course has none we know.
  String? get boardName => boardFullName(board);
}

/// The website's names for the boards (`Dashboard.tsx` BOARD_FULL).
String? boardFullName(String board) => switch (board.toLowerCase()) {
      'edexcel' => 'Pearson Edexcel',
      'cambridge' => 'Cambridge',
      'cnise' => 'Nile (CNISE)',
      _ => null,
    };

/// The board's mark, cut from the boards' own papers.
String? boardMarkAsset(String board) => boardFullName(board) == null
    ? null
    : 'assets/images/boards/${board.toLowerCase()}.png';

final webCoursesProvider = FutureProvider<List<WebCourse>>(
  (ref) => ref.read(webApiProvider).get(
    '/classes',
    WebCourse.listFrom,
    query: const {'include': 'awaiting'},
  ),
);

/// Our mark beside the board's on a white badge, as the website's course
/// tile. Just ours when the course has no known board.
class BoardBadge extends StatelessWidget {
  const BoardBadge({super.key, required this.board, this.height = 34});

  final String board;
  final double height;

  @override
  Widget build(BuildContext context) {
    final mark = boardMarkAsset(board);
    final bones = isBones(context);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        // White in both modes: the marks are printed artwork.
        color: bones ? context.tokens.surface2 : Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: bones
            ? null
            : const [
                BoxShadow(
                  color: Color(0x1A0A1E3C),
                  blurRadius: 2,
                  offset: Offset(0, 1),
                ),
                BoxShadow(
                  color: Color(0x1A0A1E3C),
                  blurRadius: 18,
                  offset: Offset(0, 6),
                ),
              ],
      ),
      // While loading, one plain shape of the same size.
      child: Visibility(
        visible: !bones,
        maintainSize: true,
        maintainState: true,
        maintainAnimation: true,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset(
              'assets/images/loay-logo-128.webp',
              height: height,
              semanticLabel: 'Loay Motawie',
            ),
            if (mark != null) ...[
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text(
                  '×',
                  style: TextStyle(
                    color: Color(0xFF8A97A8),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
              ),
              Image.asset(
                mark,
                height: height,
                semanticLabel: boardFullName(board),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
