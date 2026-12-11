import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/brand_loader.dart';

/// The moving mark is drawn, not an image: it must still be the logo.
/// Set LOGO_OUT=<dir> to also write the compared images and some frames.
Future<Uint8List> _rgba(ui.Image image) async =>
    (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!
        .buffer
        .asUint8List();

Future<ui.Image> _draw(LogoFrame frame, {bool withText = true}) async {
  final recorder = ui.PictureRecorder();
  LogoPainter(frame, LogoColors.light, withText: withText)
      .paint(Canvas(recorder), const Size(256, 256));
  return recorder.endRecording().toImage(256, 256);
}

void main() {
  final out = Platform.environment['LOGO_OUT'];

  Future<void> save(ui.Image image, String name) async {
    if (out == null) return;
    final png = await image.toByteData(format: ui.ImageByteFormat.png);
    File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
  }

  testWidgets('the finished mark covers the logo image', (tester) async {
    await tester.runAsync(() async {
      final bytes = File('assets/images/loay-logo-256.webp').readAsBytesSync();
      final codec = await ui.instantiateImageCodec(bytes);
      final logo = (await codec.getNextFrame()).image;
      final drawn = await _draw(const LogoFrame(text: 1));
      await save(drawn, 'drawn');
      final a = await _rgba(logo);
      final b = await _rgba(drawn);
      // The face (above y 195) closely; LOAY's hairline letters loosely,
      // since a one-pixel shift of a 3-pixel stroke halves its overlap.
      double overlap(int fromRow, int toRow) {
        var both = 0, either = 0;
        for (var i = fromRow * 256 * 4 + 3; i < toRow * 256 * 4; i += 4) {
          final inA = a[i] > 128, inB = b[i] > 128;
          if (inA && inB) both++;
          if (inA || inB) either++;
        }
        return both / either;
      }

      final face = overlap(0, 195), text = overlap(195, 256);
      expect(face, greaterThan(0.9), reason: 'face overlap $face');
      expect(text, greaterThan(0.4), reason: 'text overlap $text');
    });
  });

  testWidgets('loader frames always show the face and never nothing',
      (tester) async {
    await tester.runAsync(() async {
      for (final t in [0.0, 0.1, 0.3, 0.5, 0.55, 0.7, 0.9, 0.999]) {
        final img = await _draw(loaderFrame(t), withText: false);
        await save(img, 'loader_${(t * 1000).round()}');
        final px = await _rgba(img);
        var ink = 0;
        for (var i = 3; i < px.length; i += 4) {
          if (px[i] > 128) ink++;
        }
        expect(ink, greaterThan(2000), reason: 'frame $t');
      }
      for (final t in [0.0, 0.2, 0.4, 0.6, 0.8, 1.0]) {
        await save(await _draw(introFrame(t)), 'intro_${(t * 100).round()}');
      }
    });
  });

  testWidgets('BrandLoader and BrandIntro run and stop cleanly',
      (tester) async {
    await tester.pumpWidget(
      const MaterialApp(
        home: Column(children: [BrandLoader(), BrandIntro()]),
      ),
    );
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(seconds: 2));
    expect(find.bySemanticsLabel('Loading'), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
  });
}
