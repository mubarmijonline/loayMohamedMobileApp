import '../library/classified.dart';
import '../library/library_models.dart';
import '../subjects/web_courses.dart';
import 'models.dart';

/// Made-up content of the usual shape and length, for the loading state only
/// ([Bones] draws it as grey shapes; it is never readable). Nothing here has a
/// picture or an address, so drawing it asks the server for nothing.
class Samples {
  Samples._();

  static const id = 'sample';

  static List<StudentClass> classes(int n) => [
        for (var i = 0; i < n; i++)
          StudentClass(
            id: '$id$i',
            name: 'IGCSE Maths course',
            level: 'OL',
            subject: 'Mathematics',
            teacherName: 'Mr. Loay Motawie',
            examBoard: 'june_2027',
            videoTotal: 24,
            videoWatched: 12,
          ),
      ];

  static const courses = [
    WebCourse(
      id: id,
      name: 'IGCSE Maths course',
      level: 'OL',
      subject: 'Mathematics',
      teacherName: 'Mr. Loay Motawie',
      examBoard: 'june_2027',
      board: 'edexcel',
      homeworkDone: 8,
      homeworkTotal: 12,
      quizDone: 3,
      quizTotal: 4,
      videoWatched: 12,
      videoTotal: 24,
      completionPercent: 60,
    ),
  ];

  static Assignment _work(
    int i, {
    required String type,
    bool done = false,
    String? grade = 'A',
  }) {
    final now = DateTime.now();
    return Assignment(
      id: '$id$i',
      title: type == 'quiz' ? 'Monthly exam paper' : 'Homework on algebra',
      type: type,
      subjectName: 'IGCSE Maths course',
      dueAt: now.add(Duration(days: done ? -10 * (i + 1) : 2 + i)),
      status: done ? 'graded' : 'pending',
      maxScore: 100,
      listedGrade: done ? 80 + i : null,
      gradeLetter: done ? grade : null,
    );
  }

  static List<Assignment> work(int n, {String type = 'homework'}) =>
      [for (var i = 0; i < n; i++) _work(i, type: type)];

  static List<Assignment> marked(int n, {String? grade = 'A'}) => [
        for (var i = 0; i < n; i++)
          _work(i, type: 'quiz', done: true, grade: grade),
      ];

  /// The Tasks page: some to do, some done.
  static List<Assignment> tasks({required bool exams}) => exams
      ? [..._one('quiz'), ...marked(4)]
      : [
          ...work(2),
          for (var i = 0; i < 3; i++)
            _work(i + 5, type: 'homework', done: true),
        ];

  static List<Assignment> _one(String type) => [_work(9, type: type)];

  static final assignment = Assignment(
    id: id,
    title: 'Homework on algebra',
    type: 'homework',
    subjectName: 'IGCSE Maths course',
    description: 'Answer every question and show your working out clearly.',
    dueAt: DateTime.now().add(const Duration(days: 3)),
    status: 'pending',
    maxScore: 100,
  );

  static ContentItem _lesson(int i) => ContentItem(
        id: '$id$i',
        title: 'Lesson ${i + 1}: solving equations',
        type: 'video',
        className: 'IGCSE Maths course',
        groupTitle: 'Algebra',
        duration: const Duration(minutes: 42),
        thumbnailVersion: ContentItem.noPicture,
      );

  static final sections = [
    ContentSection(
      classId: id,
      className: 'IGCSE Maths course',
      groups: [
        ContentGroup(
          title: 'Algebra',
          items: [for (var i = 0; i < 4; i++) _lesson(i)],
        ),
      ],
    ),
  ];

  static final papers = [
    for (var i = 0; i < 4; i++)
      LibraryVideo(item: _lesson(i), completionPercent: i * 30),
  ];

  static final pdfs = [
    for (var i = 0; i < 4; i++)
      SessionPdf(
        id: '$id$i',
        title: 'Session ${i + 1} handout',
        groupTitle: 'Algebra',
        filename: 'handout.pdf',
        size: 1400000,
        classId: null,
        className: 'IGCSE Maths course',
        createdAt: DateTime(2026, 10, 12),
        fileUrl: '',
        thumbnailUrl: null,
      ),
  ];

  static final classified = ClassifiedLibrary(
    books: [
      ClassifiedBook(
        book: id,
        title: 'Classified Part 1',
        videos: 12,
        chapters: [
          ClassifiedChapter(
            name: 'Numbers',
            topics: [
              ClassifiedTopic(
                name: 'Fractions and decimals',
                questions: [
                  for (final n in ['1', '2', '3', '4', '5', '6', '7', '8'])
                    ClassifiedQuestion(n: n, code: 'x'),
                ],
              ),
            ],
          ),
          for (final name in ['Algebra', 'Geometry', 'Statistics'])
            ClassifiedChapter(name: name, topics: const [_topic]),
        ],
      ),
    ],
  );

  static const _topic = ClassifiedTopic(
    name: 'Equations',
    questions: [ClassifiedQuestion(n: '1', code: 'x')],
  );

  static List<NotificationItem> notifications(int n) => [
        for (var i = 0; i < n; i++)
          NotificationItem(
            id: '$id$i',
            title: 'New homework is set',
            body: 'Homework on algebra is due on Saturday.',
            createdAt: DateTime.now(),
            read: true,
            category: 'assignment_due',
          ),
      ];

  static final announcements = [
    for (var i = 0; i < 2; i++)
      Announcement(
        id: '$id$i',
        title: 'Mock exams next week',
        body: 'Paper 1 is on Monday and Paper 2 on Thursday, both in class. '
            'Bring your calculator.',
        publishedAt: DateTime(2026, 10, 12, 18, 30),
      ),
  ];
}
