import 'dart:typed_data';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/network/web_api.dart';
import '../../core/storage/thumb_store.dart';
import 'library_models.dart';

/// Session PDFs and past paper videos, from the website's own routes through
/// the app's bridge (`/api/v1/web/...`), so the app shows exactly what the
/// website shows a student.
class LibraryRepository {
  LibraryRepository(this._web);
  final WebApi _web;

  List<Map<String, dynamic>> _rows(Object? data) => data is List
      ? [
          for (final r in data)
            if (r is Map) Map<String, dynamic>.from(r),
        ]
      : const [];

  /// Every handout of every course the student is in.
  Future<List<SessionPdf>> sessionPdfs() => _web.get(
        'session-pdfs',
        (d) => [for (final r in _rows(d)) SessionPdf.fromJson(r)],
      );

  /// The handout itself. R2's signed link is followed without the token.
  Future<Uint8List> pdf(SessionPdf p) => _web.bytes(p.fileUrl);

  /// The top of the first page as a picture, or null when the server cannot
  /// draw it (a missing cover is cosmetic, never a reason to fail the list).
  /// Kept on the phone for a week (the address carries no version) and
  /// fetched four at a time with the lesson pictures (see [ThumbStore]).
  Future<Uint8List?> pdfCover(String url) =>
      ThumbStore.instance.get('p_$url', null, () async {
        final bytes = await _web.bytes(url);
        return bytes.isEmpty ? null : bytes;
      });

  /// Past Paper Videos (milestone 61): their own list, not the lessons.
  Future<List<LibraryVideo>> pastPaperVideos() => _web.get(
        'content',
        (d) => [for (final r in _rows(d)) LibraryVideo.fromJson(r)],
        query: const {'kind': 'past_paper'},
      );
}

final libraryRepositoryProvider = Provider<LibraryRepository>(
  (ref) => LibraryRepository(ref.read(webApiProvider)),
);

final sessionPdfsProvider = FutureProvider<List<SessionPdf>>(
  (ref) => ref.read(libraryRepositoryProvider).sessionPdfs(),
);

/// Keyed by the cover's address, so a rebuilt list hits the cache.
final pdfCoverProvider = FutureProvider.autoDispose.family<Uint8List?, String>(
  (ref, url) => ref.read(libraryRepositoryProvider).pdfCover(url),
);

final pastPaperVideosProvider = FutureProvider<List<LibraryVideo>>(
  (ref) => ref.read(libraryRepositoryProvider).pastPaperVideos(),
);
