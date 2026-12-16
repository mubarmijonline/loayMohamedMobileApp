import 'models.dart';

/// Made-up content of the usual shape and length for the parent pages'
/// loading state (see `core/design/bones.dart`): never readable, and with no
/// pictures or addresses, so it asks the server for nothing.
class ParentSamples {
  ParentSamples._();

  static const id = 'sample';
  static const _course = 'IGCSE Maths course';

  static WorkRow work(int i, {bool exam = false, bool done = true}) => WorkRow(
        id: '$id$i',
        title: exam ? 'Monthly exam paper' : 'Homework on algebra',
        kind: exam ? 'exam' : 'homework',
        className: _course,
        dueAt: DateTime.now().add(Duration(days: done ? -7 * (i + 1) : 3 + i)),
        submittedAt:
            done ? DateTime.now().subtract(Duration(days: 7 * (i + 1))) : null,
        states: done ? const ['submitted', 'graded'] : const ['pending'],
        score: done ? const Score(grade: 80, max: 100, percent: 80) : null,
      );

  static final works = [
    for (var i = 0; i < 3; i++) work(i, exam: true),
    for (var i = 3; i < 7; i++) work(i),
    work(8, done: false),
  ];

  static final detail = WorkDetail(
    row: work(0, exam: true),
    released: true,
    parentNote: 'Good work this month, and a clear improvement in algebra.',
    marking: ParentMarking(
      parts: [
        for (var i = 1; i < 5; i++)
          MarkPart(label: '$i', topic: 'Algebra', max: 10, awarded: 8),
      ],
    ),
  );

  static final lessons = [
    for (var i = 0; i < 4; i++)
      Lesson(
        id: '$id$i',
        title: 'Lesson ${i + 1}: solving equations',
        group: 'Algebra',
        className: _course,
        durationSeconds: 2400,
        percent: 50,
      ),
  ];

  static final learning = Learning(lessons: lessons);

  static final summary = Summary(
    examsAverage: 80,
    examsMarked: 3,
    homeworkAverage: 80,
    homeworkHandedIn: 8,
    homeworkDue: 10,
    attendanceRate: 90,
    attendanceCounts: const {'absent': 1},
    lessonsWatched: 12,
    lessonsTotal: 24,
    examTrend: [
      for (var i = 0; i < 4; i++)
        TrendPoint(
          id: '$id$i',
          title: 'Exam ${i + 1}',
          percent: 60 + i * 8,
          classAverage: 60,
        ),
    ],
    latestExam: work(0, exam: true),
    comingUp: [work(8, done: false), work(9, done: false)],
    latestVideos: lessons.take(3).toList(),
  );

  static final attendance = Attendance(
    rate: 90,
    counts: const {'present': 9, 'absent': 1, 'late': 1, 'excused': 1},
    sessions: [
      for (var i = 0; i < 6; i++)
        AttendanceSession(
          id: '$id$i',
          date: DateTime.now().subtract(Duration(days: 7 * i)),
          title: 'Lesson ${6 - i}',
          className: _course,
          status: 'present',
        ),
    ],
  );

  static const me = ParentMe(
    id: id,
    name: 'Parent of a student',
    phone: '+20 100 000 0000',
    email: 'parent@example.com',
    relation: 'mother',
  );

  static const children = [
    ParentChild(
      id: id,
      name: 'Student full name',
      firstName: 'Student',
      courseLine: 'IGCSE Maths',
    ),
    ParentChild(
      id: '${id}2',
      name: 'Student full name',
      firstName: 'Student',
      courseLine: 'IGCSE Maths',
    ),
  ];
}
