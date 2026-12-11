/// The website's links, opened in the app.
///
/// A link to loaymotawie.com (a lesson's attendance QR, a classified book's
/// QR, a class registration link, a homework link from a notification...)
/// opens the app when it is installed: iOS and Android hand it over (the
/// server's `/.well-known` files say which paths), and the in-app scanner
/// reads the same links. [appRouteFor] turns one into the app's own route.
library;

/// The website's hosts. A link to any other host is not ours.
const siteHosts = {'loaymotawie.com', 'www.loaymotawie.com'};

/// The app route for a website link (a full URL or just its path), or null
/// when it is not one of the site's pages the app knows. Website pages the
/// app has no screen for, under the student or parent portal, open the app's
/// home rather than nothing.
String? appRouteFor(String link) {
  final text = link.trim();
  if (text.isEmpty) return null;
  final uri = Uri.tryParse(text);
  if (uri == null) return null;
  if (uri.hasScheme) {
    if (uri.scheme != 'https' && uri.scheme != 'http') return null;
    if (!siteHosts.contains(uri.host.toLowerCase())) return null;
  } else if (!text.startsWith('/')) {
    return null;
  }
  final parts = uri.pathSegments.where((s) => s.isNotEmpty).toList();
  if (parts.isEmpty) return null;

  String one(int i) => Uri.encodeComponent(parts[i]);
  final classId = uri.queryParameters['class'];
  final classQuery =
      classId == null || classId.isEmpty ? '' : '?class=$classId';

  // A classified book's printed QR: /q/<code>.
  if (parts[0] == 'q' && parts.length == 2) return '/q/${one(1)}';
  // A class registration link: /r/<token>.
  if (parts[0] == 'r' && parts.length == 2) return '/join/${one(1)}';
  // Attendance, with or without the portal prefix.
  if (parts[0] == 'attend') {
    return parts.length >= 2 ? '/attend/${one(1)}' : '/attend';
  }

  if (parts[0] == 'parent') return '/';
  if (parts[0] != 'student') return null;

  // /student/app/<page> (the portal) or the older /student/<page>.
  final rest = parts.length > 1 && parts[1] == 'app'
      ? parts.sublist(2)
      : parts.sublist(1);
  if (rest.isEmpty) return '/';
  final page = rest[0];
  final id = rest.length > 1 ? Uri.encodeComponent(rest[1]) : null;
  switch (page) {
    case 'attend':
      return id == null ? '/attend' : '/attend/$id';
    case 'classes':
    case 'subjects':
      return id == null ? '/subjects' : '/subjects/$id';
    case 'assignments':
      return id == null ? '/assignments' : '/assignments/$id';
    case 'exams':
    case 'quizzes':
      return id == null ? '/quizzes' : '/assignments/$id';
    case 'notifications':
      return '/notifications';
    case 'profile':
      return '/profile';
    case 'pdfs':
      return '/pdfs$classQuery';
    case 'past-papers':
      return '/past-papers$classQuery';
    case 'classified':
      return '/classified';
    case 'qr':
      return id == null ? '/' : '/q/$id';
    default:
      return '/';
  }
}
