import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/features/library/library_models.dart';

/// Session PDFs and past paper videos read the website's own JSON
/// (`/api/student/session-pdfs`, `/api/student/content?kind=past_paper`).
void main() {
  group('SessionPdf', () {
    test('reads the website row', () {
      final p = SessionPdf.fromJson({
        '_id': 'p1',
        'title': 'Circles notes',
        'group_title': ' Circles ',
        'filename': 'Circles notes (v2).pdf',
        'size': 1572864,
        'class_id': 'c1',
        'class_name': 'IGCSE Maths',
        'created_at': '2026-12-01T10:00:00',
        'file_url': '/api/student/session-pdfs/p1/file',
        'thumbnail_url': '/api/student/session-pdfs/p1/thumbnail',
      });
      expect(p.groupTitle, 'Circles');
      expect(p.sizeLabel, '1.5 MB');
      expect(p.fileUrl, '/api/student/session-pdfs/p1/file');
      expect(p.thumbnailUrl, '/api/student/session-pdfs/p1/thumbnail');
      expect(p.safeFilename, 'Circles_notes__v2_.pdf');
    });

    test('fills what an old row leaves out', () {
      final p = SessionPdf.fromJson({'_id': 'p2', 'title': '', 'size': null});
      expect(p.title, 'Session PDF');
      expect(p.className, 'Course');
      expect(p.groupTitle, '');
      expect(p.sizeLabel, '');
      expect(p.fileUrl, '/api/student/session-pdfs/p2/file');
      expect(p.thumbnailUrl, isNull);
      expect(p.safeFilename, 'Session_PDF.pdf');
    });

    test('sizes read as the website writes them', () {
      expect(fileSizeLabel(0), '');
      expect(fileSizeLabel(300), '1 KB');
      expect(fileSizeLabel(348160), '340 KB');
      expect(fileSizeLabel(2 * 1024 * 1024), '2.0 MB');
    });
  });

  group('watch state, by the website rule', () {
    test('watched at 90% or when the server says so', () {
      final ninety = WatchState.of(watched: false, completionPercent: 90);
      expect(ninety.label, 'Watched');
      expect(WatchState.of(watched: true).percent, 100);
      final part = WatchState.of(watched: false, completionPercent: 46);
      expect(part.label, '46% watched');
      expect(WatchState.of(watched: false).stage, WatchStage.notStarted);
      final over = WatchState.of(watched: false, completionPercent: 140);
      expect(over.percent, 100);
    });

    test('a past paper video keeps its completion', () {
      final v = LibraryVideo.fromJson({
        '_id': 'v1',
        'title': '4MA1/1H June 2023',
        'group_title': 'Paper 1H',
        'class_id': 'c1',
        'class_name': 'IGCSE Maths',
        'duration_seconds': 1800,
        'watched': false,
        'completion_percent': 46,
        'kind': 'past_paper',
      });
      expect(v.item.id, 'v1');
      expect(v.item.classId, 'c1');
      expect(v.state.label, '46% watched');
      expect(v.isWatched, isFalse);
    });
  });

  test('shelves keep the server order inside a course', () {
    final rows = [
      ('Zed course', 'B', 1),
      ('Algebra course', 'X', 2),
      ('Zed course', 'A', 3),
      ('Zed course', 'B', 4),
      ('Algebra course', '', 5),
    ];
    final shelves = shelve<(String, String, int)>(
      rows,
      course: (r) => r.$1,
      topic: (r) => r.$2,
      fallbackTopic: 'Handouts',
    );
    expect(shelves.map((s) => s.course), ['Algebra course', 'Zed course']);
    expect(shelves[0].topics.map((t) => t.title), ['X', 'Handouts']);
    expect(shelves[1].topics.map((t) => t.title), ['B', 'A']);
    expect(shelves[1].topics[0].items.map((r) => r.$3), [1, 4]);
    expect(shelves[1].count, 3);
  });
}
