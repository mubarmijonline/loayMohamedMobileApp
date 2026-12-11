import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/app/site_links.dart';

void main() {
  test('the attendance QR opens check-in, as the server prints it', () {
    // teacher/__init__.py attendance_qr_svg: url_for('student_v2.spa',
    // path='attend/<token>') -> /student/app/attend/<token>.
    const token = '6b1bd5756e807d54b0e53bab.29871234.0a1b2c3d4e5f60718293';
    expect(
      appRouteFor('https://loaymotawie.com/student/app/attend/$token'),
      '/attend/$token',
    );
    expect(appRouteFor('/attend/$token'), '/attend/$token');
    expect(
      appRouteFor('https://www.loaymotawie.com/student/app/attend'),
      '/attend',
    );
  });

  test('a registration link joins its class; a book QR plays its clip', () {
    expect(
      appRouteFor('https://loaymotawie.com/r/AbC_123-xyz789QWE'),
      '/join/AbC_123-xyz789QWE',
    );
    expect(appRouteFor('https://loaymotawie.com/q/7PQ2K'), '/q/7PQ2K');
  });

  test('portal pages open their app screens', () {
    expect(
      appRouteFor('https://loaymotawie.com/student/app/classes/abc'),
      '/subjects/abc',
    );
    expect(
      appRouteFor('https://loaymotawie.com/student/assignments/a1'),
      '/assignments/a1',
    );
    expect(
      appRouteFor('https://loaymotawie.com/student/app/exams/e1'),
      '/assignments/e1',
    );
    expect(
      appRouteFor('https://loaymotawie.com/student/app/exams'),
      '/quizzes',
    );
    expect(
      appRouteFor('https://loaymotawie.com/student/app/pdfs?class=c9'),
      '/pdfs?class=c9',
    );
    expect(
      appRouteFor('https://loaymotawie.com/student/app/notifications'),
      '/notifications',
    );
    // Pages the app has no screen for still open the app.
    expect(appRouteFor('https://loaymotawie.com/student/app/chat'), '/');
    expect(appRouteFor('https://loaymotawie.com/parent/children/x'), '/');
  });

  test('anything else is not ours', () {
    expect(appRouteFor('https://example.com/r/AbC_123-xyz789QWE'), isNull);
    expect(appRouteFor('https://loaymotawie.com/'), isNull);
    expect(appRouteFor('https://loaymotawie.com/register'), isNull);
    expect(appRouteFor('mailto:someone@loaymotawie.com'), isNull);
    expect(appRouteFor('hello there'), isNull);
    expect(appRouteFor(''), isNull);
  });
}
