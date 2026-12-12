import 'dart:async';
import 'dart:collection';
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show visibleForTesting;
import 'package:path_provider/path_provider.dart';

/// Card pictures kept on the phone (2026-12-12). The server log showed the
/// app asking for every lesson's picture at once (196 a second, 1,331
/// pictures in a minute) and again on every launch, slowing the website for
/// everyone. Now a picture is fetched once per version and kept, and at
/// most [concurrent] downloads run at a time.
///
/// One file per picture, named after its key; it starts with the version it
/// holds (one length byte, then the version), then the picture. No picture
/// at all (the website's placeholder) is kept as an empty picture, so it is
/// not asked for again either.
class ThumbStore {
  ThumbStore._([this._dir]);

  static final instance = ThumbStore._();

  /// A store keeping its pictures in [folder] (tests).
  @visibleForTesting
  factory ThumbStore.inFolder(Directory? folder) =>
      ThumbStore._(Future.value(folder));

  /// Downloads at once; the rest wait their turn.
  static const concurrent = 4;

  /// How long a picture whose version is not known is trusted (the server
  /// sends pictures with max-age 7 days).
  static const unknownMaxAge = Duration(days: 7);

  static const _unknown = 'u';

  Future<Directory?>? _dir;
  int _running = 0;
  final _waiting = Queue<Completer<void>>();

  Future<Directory?> _folder() => _dir ??= () async {
        try {
          final base = await getApplicationCacheDirectory();
          return await Directory('${base.path}/thumbs').create(recursive: true);
        } on Object {
          // No disk here (tests, a full phone): fetch without keeping.
          return null;
        }
      }();

  /// The picture for [key] at [version]: from the phone when it holds that
  /// version, else from [download] (null there: no picture), kept for next
  /// time. [version] null means not known: any kept version will do, or a
  /// picture of unknown version under [unknownMaxAge] old.
  ///
  /// A failed download returns null and keeps nothing, so it is tried again.
  Future<Uint8List?> get(
    String key,
    String? version,
    Future<Uint8List?> Function() download,
  ) async {
    final dir = await _folder();
    final file = dir == null
        ? null
        : File('${dir.path}/${key.replaceAll(RegExp(r'[^A-Za-z0-9_-]'), '_')}');
    if (file != null) {
      final kept = await _read(file, version);
      if (kept != null) return kept.isEmpty ? null : kept;
    }
    final Uint8List? bytes;
    try {
      bytes = await _limited(download);
    } on Object {
      return null;
    }
    if (file != null) {
      final v = utf8.encode(version ?? _unknown);
      final out = BytesBuilder(copy: false)
        ..addByte(v.length)
        ..add(v)
        ..add(bytes ?? const []);
      try {
        await file.writeAsBytes(out.takeBytes(), flush: true);
      } on Object {
        // Keeping is a nicety; the picture is still shown.
      }
    }
    return bytes;
  }

  /// The kept picture if it will do for [version] (empty: kept as none),
  /// else null.
  Future<Uint8List?> _read(File file, String? version) async {
    try {
      if (!await file.exists()) return null;
      final all = await file.readAsBytes();
      if (all.isEmpty) return null;
      final n = all[0];
      if (all.length < 1 + n) return null;
      final held = utf8.decode(all.sublist(1, 1 + n));
      final ok = version != null
          ? held == version
          : held != _unknown ||
              DateTime.now().difference(await file.lastModified()) <
                  unknownMaxAge;
      return ok ? Uint8List.sublistView(all, 1 + n) : null;
    } on Object {
      return null;
    }
  }

  Future<T> _limited<T>(Future<T> Function() run) async {
    if (_running >= concurrent) {
      final turn = Completer<void>();
      _waiting.add(turn);
      await turn.future;
    }
    _running++;
    try {
      return await run();
    } finally {
      _running--;
      if (_waiting.isNotEmpty) _waiting.removeFirst().complete();
    }
  }
}
