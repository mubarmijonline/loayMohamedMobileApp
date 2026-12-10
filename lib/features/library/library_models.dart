import '../_shared/models.dart';

/// A session handout, as the website's `GET /api/student/session-pdfs` sends
/// it (`SessionPdf` in the portal's api.ts).
class SessionPdf {
  const SessionPdf({
    required this.id,
    required this.title,
    required this.groupTitle,
    required this.filename,
    required this.size,
    required this.classId,
    required this.className,
    required this.createdAt,
    required this.fileUrl,
    required this.thumbnailUrl,
  });

  final String id;
  final String title;

  /// The topic staff filed it under; empty for handouts from before topics.
  final String groupTitle;
  final String filename;
  final int size;
  final String? classId;
  final String className;
  final DateTime? createdAt;

  /// A website path (`/api/student/session-pdfs/<id>/file`); fetch it with
  /// `WebApi.bytes`, which follows the R2 redirect without the token.
  final String fileUrl;
  final String? thumbnailUrl;

  factory SessionPdf.fromJson(Map<String, dynamic> j) {
    final id = (j['_id'] ?? j['id'] ?? '').toString();
    final size = j['size'];
    return SessionPdf(
      id: id,
      title: (j['title'] ?? '').toString().trim().isEmpty
          ? 'Session PDF'
          : (j['title']).toString(),
      groupTitle: (j['group_title'] ?? '').toString().trim(),
      filename: (j['filename'] ?? '').toString(),
      size: size is num ? size.toInt() : int.tryParse('$size') ?? 0,
      classId: j['class_id']?.toString(),
      className: (j['class_name'] ?? '').toString().trim().isEmpty
          ? 'Course'
          : j['class_name'].toString(),
      createdAt: DateTime.tryParse((j['created_at'] ?? '').toString()),
      fileUrl:
          (j['file_url'] ?? '/api/student/session-pdfs/$id/file').toString(),
      thumbnailUrl: (j['thumbnail_url'] as String?)?.trim().isEmpty ?? true
          ? null
          : j['thumbnail_url'] as String,
    );
  }

  /// "1.2 MB", "340 KB", or empty when the server did not say.
  String get sizeLabel => fileSizeLabel(size);

  /// A safe name for the temporary copy the phone's viewer opens.
  String get safeFilename {
    final base = (filename.isNotEmpty ? filename : '$title.pdf')
        .replaceAll(RegExp(r'[^A-Za-z0-9._-]'), '_');
    return base.toLowerCase().endsWith('.pdf') ? base : '$base.pdf';
  }
}

String fileSizeLabel(int bytes) {
  if (bytes <= 0) return '';
  if (bytes >= 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  final kb = (bytes / 1024).round();
  return '${kb < 1 ? 1 : kb} KB';
}

/// How far the student got with a video, by the website's rule
/// (`VideoProgress.tsx`): watched at 90%, where the server sets `watched`.
enum WatchStage { notStarted, partWay, watched }

class WatchState {
  const WatchState(this.stage, this.percent);
  final WatchStage stage;

  /// 0 to 100; 100 once watched.
  final int percent;

  static WatchState of({required bool watched, num? completionPercent}) {
    final raw = completionPercent ?? (watched ? 100 : 0);
    final percent = raw.round().clamp(0, 100);
    if (watched || percent >= 90) {
      return const WatchState(WatchStage.watched, 100);
    }
    if (percent > 0) return WatchState(WatchStage.partWay, percent);
    return const WatchState(WatchStage.notStarted, 0);
  }

  /// "Watched", "46% watched", or empty.
  String get label => switch (stage) {
        WatchStage.watched => 'Watched',
        WatchStage.partWay => '$percent% watched',
        WatchStage.notStarted => '',
      };
}

/// A past paper video from the website's `GET /api/student/content?kind=
/// past_paper`: the lesson model the player and thumbnails already use,
/// plus how far through it the student is.
class LibraryVideo {
  const LibraryVideo({required this.item, this.completionPercent});

  final ContentItem item;
  final num? completionPercent;

  factory LibraryVideo.fromJson(Map<String, dynamic> j) => LibraryVideo(
        item: ContentItem.fromJson(j),
        completionPercent: j['completion_percent'] is num
            ? j['completion_percent'] as num
            : null,
      );

  WatchState get state => WatchState.of(
        watched: item.watched,
        completionPercent: completionPercent,
      );

  bool get isWatched => state.stage == WatchStage.watched;
}

/// A course's shelf: its topics in the order the server sent them.
class Shelf<T> {
  Shelf(this.course);
  final String course;
  final topics = <ShelfTopic<T>>[];

  int get count => topics.fold(0, (n, t) => n + t.items.length);
}

class ShelfTopic<T> {
  ShelfTopic(this.title);
  final String title;
  final items = <T>[];
}

/// Groups items into courses, then topics, the website's way: only the
/// course is sorted (by name, stably); inside a course the server's order
/// (the one staff arranged) is kept, and each topic sits where its first
/// item does.
List<Shelf<T>> shelve<T>(
  Iterable<T> items, {
  required String Function(T) course,
  required String Function(T) topic,
  required String fallbackTopic,
}) {
  final list = items.toList();
  final indexed = [for (var i = 0; i < list.length; i++) (i, list[i])];
  indexed.sort((a, b) {
    final byCourse = course(a.$2).compareTo(course(b.$2));
    return byCourse != 0 ? byCourse : a.$1.compareTo(b.$1);
  });
  final shelves = <String, Shelf<T>>{};
  for (final (_, item) in indexed) {
    final c = course(item);
    final shelf = shelves.putIfAbsent(c, () => Shelf<T>(c));
    final name =
        topic(item).trim().isEmpty ? fallbackTopic : topic(item).trim();
    var t = shelf.topics.where((x) => x.title == name).firstOrNull;
    if (t == null) {
      t = ShelfTopic<T>(name);
      shelf.topics.add(t);
    }
    t.items.add(item);
  }
  return shelves.values.toList();
}
