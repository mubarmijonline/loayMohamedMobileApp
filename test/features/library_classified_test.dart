import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/features/library/classified.dart';

void main() {
  group('qrCodeFrom: the code printed in a classified book', () {
    test('reads the book link, any host, with or without the scheme', () {
      expect(qrCodeFrom('https://loaymotawie.com/q/1Jan23RB06'), '1Jan23RB06');
      expect(qrCodeFrom('http://example.test/q/1Jan23RB06/'), '1Jan23RB06');
      expect(qrCodeFrom('loaymotawie.com/q/1Jan23RB06'), '1Jan23RB06');
      expect(
        qrCodeFrom('https://loaymotawie.com/q/1Jan23RB06?src=book'),
        '1Jan23RB06',
      );
      expect(qrCodeFrom('/q/2Jun19RB07'), '2Jun19RB07');
      expect(qrCodeFrom('  1Jan23RB06  '), '1Jan23RB06', reason: 'a bare code');
    });

    test('anything else is not a book QR', () {
      expect(qrCodeFrom(''), isNull);
      expect(qrCodeFrom('https://loaymotawie.com/student/app'), isNull);
      expect(qrCodeFrom('hello world'), isNull);
      expect(qrCodeFrom('WIFI:S:home;T:WPA;P:secret;;'), isNull);
      expect(
        qrCodeFrom('justletters'),
        isNull,
        reason: 'a word with no digits is not a clip code',
      );
    });
  });

  group('ClassifiedLibrary: the website\'s classified books', () {
    final json = {
      'books': [
        {
          'book': 'ol-1h',
          'title': 'OL Modular 1H',
          'videos': 2,
          'chapters': [
            {
              'name': 'Number',
              'topics': [
                {
                  'name': 'Fractions',
                  'questions': [
                    {'n': 1, 'source': '4MA1/1H June 2019 Q1', 'code': 'A1'},
                    {'n': 2, 'source': '4MA1/1H Jan 2020 Q3', 'code': null},
                  ],
                },
              ],
            },
            {
              'name': 'Algebra',
              'topics': [
                {
                  'name': 'Equations',
                  'questions': [
                    {'n': 7, 'source': '', 'code': 'B7'},
                  ],
                },
              ],
            },
          ],
        },
        {
          'book': 'ol-2h',
          'title': 'OL Modular 2H',
          'videos': 0,
          'chapters': [],
        },
      ],
      'watermark': 'Sara · +20',
    };

    test('books, chapters, topics and questions in printed order', () {
      final lib = ClassifiedLibrary.fromJson(json);
      expect(lib.books.map((b) => b.title), ['OL Modular 1H', 'OL Modular 2H']);
      final book = lib.books.first;
      expect(book.videos, 2);
      expect(book.chapters.map((c) => c.name), ['Number', 'Algebra']);
      final fractions = book.chapters.first.topics.single;
      expect(fractions.videos, 1);
      expect(fractions.questions.map((q) => q.n), ['1', '2']);
      expect(fractions.questions.first.hasVideo, isTrue);
      expect(
        fractions.questions.last.hasVideo,
        isFalse,
        reason: 'a question without a clip yet shows but cannot play',
      );
      expect(lib.watermark, 'Sara · +20');
    });

    test('shown only when some book has a video (website rule)', () {
      expect(ClassifiedLibrary.fromJson(json).hasVideos, isTrue);
      expect(
        ClassifiedLibrary.fromJson({
          'books': [
            {'book': 'x', 'title': 'X', 'videos': 0, 'chapters': []},
          ],
        }).hasVideos,
        isFalse,
      );
      expect(ClassifiedLibrary.fromJson(null).hasVideos, isFalse);
      expect(ClassifiedLibrary.fromJson({'books': []}).hasVideos, isFalse);
    });
  });
}
