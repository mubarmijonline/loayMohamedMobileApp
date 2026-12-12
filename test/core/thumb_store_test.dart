import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/near_screen.dart';
import 'package:loay_mohamed_elearning/core/storage/thumb_store.dart';

/// Card pictures (2026-12-12): the app asked for every lesson's picture at
/// once and again on every launch. Kept on the phone per version, four
/// downloads at a time, and asked for only near the screen.
void main() {
  late Directory dir;
  setUp(() => dir = Directory.systemTemp.createTempSync('thumbs'));
  tearDown(() => dir.deleteSync(recursive: true));

  final jpeg = Uint8List.fromList([0xff, 0xd8, 1, 2, 3]);

  test('a picture is downloaded once per version and kept', () async {
    var asked = 0;
    Future<Uint8List?> download() async {
      asked++;
      return jpeg;
    }

    // As after a restart: a new store over the same folder.
    expect(await ThumbStore.inFolder(dir).get('c_1', '7', download), jpeg);
    expect(await ThumbStore.inFolder(dir).get('c_1', '7', download), jpeg);
    expect(asked, 1, reason: 'kept across launches');
    await ThumbStore.inFolder(dir).get('c_1', '8', download);
    expect(asked, 2, reason: 'a replaced picture is fetched once');
    await ThumbStore.inFolder(dir).get('c_1', '8', download);
    expect(asked, 2);
    expect(
      await ThumbStore.inFolder(dir).get('c_1', null, download),
      jpeg,
      reason: 'the player, not knowing the version, takes the kept one',
    );
    expect(asked, 2);
  });

  test('no picture is remembered; a failure is tried again', () async {
    var asked = 0;
    final store = ThumbStore.inFolder(dir);
    expect(
      await store.get('c_2', '1', () async => asked++ < 0 ? jpeg : null),
      isNull,
    );
    expect(await store.get('c_2', '1', () async => jpeg), isNull);
    expect(asked, 1, reason: 'the placeholder is not asked for again');

    expect(
      await store.get('c_3', '1', () async => throw Exception('offline')),
      isNull,
    );
    expect(await store.get('c_3', '1', () async => jpeg), jpeg);
  });

  test('at most four downloads run at once', () async {
    final store = ThumbStore.inFolder(null);
    var running = 0, most = 0;
    final gates = List.generate(12, (_) => Completer<void>());
    final all = [
      for (var i = 0; i < 12; i++)
        store.get('c_$i', '1', () async {
          running++;
          most = running > most ? running : most;
          await gates[i].future;
          running--;
          return jpeg;
        }),
    ];
    await pumpEventQueue();
    expect(running, ThumbStore.concurrent);
    for (final g in gates) {
      g.complete();
      await pumpEventQueue();
    }
    await Future.wait(all);
    expect(most, ThumbStore.concurrent);
  });

  testWidgets('only cards near the screen ask', (tester) async {
    final near = <int>{};
    await tester.pumpWidget(
      MaterialApp(
        home: SingleChildScrollView(
          child: Column(
            children: [
              for (var i = 0; i < 200; i++)
                SizedBox(
                  height: 100,
                  child: NearScreen(
                    builder: (context, isNear) {
                      if (isNear) near.add(i);
                      return const SizedBox.expand();
                    },
                  ),
                ),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
    await tester.pump();
    // A 600-high screen: the first 6 cards and 1.5 screens (9 more) ahead.
    expect(near.length, lessThan(20));
    expect(near, containsAll([0, 5, 12]));
    expect(near.contains(100), isFalse);

    await tester.drag(
      find.byType(SingleChildScrollView),
      const Offset(0, -9000),
    );
    await tester.pump();
    await tester.pump();
    expect(near.contains(100), isTrue, reason: 'asked as it comes close');
    expect(near.contains(199), isFalse);
  });
}
