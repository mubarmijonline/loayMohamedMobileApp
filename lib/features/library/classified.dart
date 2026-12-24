import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/web_api.dart';

/// Classified question videos (website milestone 76): the classified books of
/// the student's levels, in printed order, and each question's clip. The
/// website's `/api/student/classified` (through the bridge) decides which
/// books a student sees; a question has a `code` only when its clip is
/// loaded. A clip plays by its code (`/api/v1/student/qr/<code>`), the same
/// code printed as a QR in the book.
class ClassifiedQuestion {
  const ClassifiedQuestion({
    required this.n,
    this.source = '',
    this.code,
    this.page,
  });

  /// The question's number as printed.
  final String n;

  /// The printed page, only in a book without question numbers.
  final int? page;

  /// What a student looks for in the book: "Q7", or "Page 54".
  String get label => page == null ? 'Q$n' : 'Page $page';

  /// The paper it came from ("4MA1/1H June 2019 Q7").
  final String source;

  /// The clip's code, or null while it has no video.
  final String? code;

  bool get hasVideo => code != null && code!.isNotEmpty;

  factory ClassifiedQuestion.fromJson(Map<String, dynamic> j) {
    final code = j['code']?.toString().trim();
    return ClassifiedQuestion(
      n: (j['n'] ?? '').toString(),
      source: (j['source'] ?? '').toString(),
      code: code == null || code.isEmpty ? null : code,
      page: (j['page'] as num?)?.toInt(),
    );
  }
}

class ClassifiedTopic {
  const ClassifiedTopic({required this.name, required this.questions});
  final String name;
  final List<ClassifiedQuestion> questions;

  int get videos => questions.where((q) => q.hasVideo).length;

  factory ClassifiedTopic.fromJson(Map<String, dynamic> j) => ClassifiedTopic(
        name: (j['name'] ?? '').toString(),
        questions: [
          for (final q in (j['questions'] as List?) ?? const [])
            if (q is Map)
              ClassifiedQuestion.fromJson(Map<String, dynamic>.from(q)),
        ],
      );
}

class ClassifiedChapter {
  const ClassifiedChapter({required this.name, required this.topics});
  final String name;
  final List<ClassifiedTopic> topics;

  int get videos => topics.fold(0, (s, t) => s + t.videos);

  /// "pages 2 to 12", in a book without question numbers; else empty.
  String get pages {
    final all = [
      for (final t in topics)
        for (final q in t.questions)
          if (q.page != null) q.page!,
    ]..sort();
    if (all.isEmpty) return '';
    return all.first == all.last
        ? 'page ${all.first}'
        : 'pages ${all.first} to ${all.last}';
  }

  factory ClassifiedChapter.fromJson(Map<String, dynamic> j) =>
      ClassifiedChapter(
        name: (j['name'] ?? '').toString(),
        topics: [
          for (final t in (j['topics'] as List?) ?? const [])
            if (t is Map)
              ClassifiedTopic.fromJson(Map<String, dynamic>.from(t)),
        ],
      );
}

class ClassifiedBook {
  const ClassifiedBook({
    required this.book,
    required this.title,
    required this.chapters,
    required this.videos,
    this.byPage = false,
  });

  final String book;
  final String title;
  final List<ClassifiedChapter> chapters;

  /// Questions with a clip, as the server counts them.
  final int videos;

  /// A past papers book: each chapter is one exam (the website's rule).
  bool get byPaper => title.toLowerCase().contains('past papers');

  /// An old book that prints no question numbers: a question is picked by its
  /// topic, then its printed page (the server says which books).
  final bool byPage;

  factory ClassifiedBook.fromJson(Map<String, dynamic> j) {
    final chapters = [
      for (final c in (j['chapters'] as List?) ?? const [])
        if (c is Map) ClassifiedChapter.fromJson(Map<String, dynamic>.from(c)),
    ];
    final counted = j['videos'];
    return ClassifiedBook(
      book: (j['book'] ?? '').toString(),
      title: (j['title'] ?? j['book'] ?? 'Classified').toString(),
      chapters: chapters,
      videos: counted is num
          ? counted.toInt()
          : chapters.fold(0, (s, c) => s + c.videos),
      byPage: j['by_page'] == true,
    );
  }
}

class ClassifiedLibrary {
  const ClassifiedLibrary({this.books = const [], this.watermark = ''});
  final List<ClassifiedBook> books;
  final String watermark;

  /// The website shows the classified videos only when some book has one.
  bool get hasVideos => books.any((b) => b.videos > 0);

  factory ClassifiedLibrary.fromJson(Object? data) {
    if (data is! Map) return const ClassifiedLibrary();
    return ClassifiedLibrary(
      books: [
        for (final b in (data['books'] as List?) ?? const [])
          if (b is Map) ClassifiedBook.fromJson(Map<String, dynamic>.from(b)),
      ],
      watermark: (data['watermark'] ?? '').toString(),
    );
  }
}

/// The student's classified books. An error reads as "none": the section is
/// optional on the website too, and must never break a page.
final classifiedProvider = FutureProvider<ClassifiedLibrary>((ref) async {
  try {
    return await ref
        .read(webApiProvider)
        .get('classified', ClassifiedLibrary.fromJson);
  } on Object {
    return const ClassifiedLibrary();
  }
});

/// A clip code from what a QR scan read, or null when it is not a book's QR.
///
/// The books print links like `https://loaymotawie.com/q/1Jan23RB06`; any
/// host is accepted, with or without the scheme, as is a bare code.
String? qrCodeFrom(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return null;
  final m =
      RegExp(r'(?:^|/)q/([A-Za-z0-9_-]{3,64})/?(?:[?#].*)?$').firstMatch(text);
  if (m != null) return m.group(1);
  if (RegExp(r'^[A-Za-z0-9_-]{4,64}$').hasMatch(text) &&
      RegExp(r'\d').hasMatch(text)) {
    return text;
  }
  return null;
}
