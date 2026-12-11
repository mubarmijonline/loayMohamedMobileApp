import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/core/design/tokens.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/splash_screen.dart';

/// Draws the iOS launch screen's images from the app's own splash, so the
/// phone's launch image and the app's first page are the same picture:
///
///   LAUNCH_OUT=<dir> flutter test test/tool/launch_assets_test.dart
///
/// writes header-{light,dark}@{2,3}x.png (the logo card, name and subjects,
/// on nothing) and gradient-{light,dark}.png (the brand wash at phone size),
/// and prints the header's size in points for the storyboard. Skipped
/// without LAUNCH_OUT. scripts/launch_assets.py puts them in Assets.xcassets.
Future<void> _loadFonts() async {
  final loader = FontLoader('GoogleSans');
  for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold']) {
    loader.addFont(
      File('assets/fonts/GoogleSans-$w.ttf')
          .readAsBytes()
          .then((b) => ByteData.view(b.buffer)),
    );
  }
  await loader.load();
}

void main() {
  final out = Platform.environment['LAUNCH_OUT'];

  Future<void> shoot(
    WidgetTester tester,
    GlobalKey key,
    String name,
    double ratio,
  ) async {
    await tester.runAsync(() async {
      final boundary =
          key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = await boundary.toImage(pixelRatio: ratio);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      File('$out/$name.png').writeAsBytesSync(png!.buffer.asUint8List());
    });
  }

  for (final dark in [false, true]) {
    final mode = dark ? 'dark' : 'light';
    testWidgets('launch images, $mode', skip: out == null, (tester) async {
      await tester.runAsync(_loadFonts);
      tester.view.physicalSize = const Size(390, 844);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final header = GlobalKey();
      final wash = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: dark ? AppTheme.dark() : AppTheme.light(),
          home: Builder(
            builder: (context) => Stack(
              children: [
                RepaintBoundary(
                  key: wash,
                  child: DecoratedBox(
                    decoration:
                        BoxDecoration(gradient: context.tokens.heroGradient),
                    child: const SizedBox(width: 390, height: 844),
                  ),
                ),
                Center(
                  child: RepaintBoundary(
                    key: header,
                    child: const SplashHeader(animated: false),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();
      final size = tester.getSize(find.byType(SplashHeader));
      // ignore: avoid_print
      print('header $mode: ${size.width} x ${size.height} pt');
      await shoot(tester, header, 'header-$mode@2x', 2);
      await shoot(tester, header, 'header-$mode@3x', 3);
      await shoot(tester, wash, 'gradient-$mode', 2);
    });
  }
}
