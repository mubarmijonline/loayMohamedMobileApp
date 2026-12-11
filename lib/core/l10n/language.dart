import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' show Bidi;

import '../providers.dart';

/// Parents can use the app in Arabic (owner, 2026-12-12); students stay in
/// English. The choice is kept on the phone; until one is made, the phone's
/// own language decides.
final parentArabicProvider = StateProvider<bool>((ref) {
  final saved = ref.read(kvCacheProvider).getString(_key);
  if (saved != null) return saved == 'ar';
  return WidgetsBinding.instance.platformDispatcher.locale.languageCode == 'ar';
});

const _key = 'parent_language';

/// Switches the parent side's language and remembers it.
Future<void> setParentArabic(WidgetRef ref, bool arabic) async {
  ref.read(parentArabicProvider.notifier).state = arabic;
  await ref.read(kvCacheProvider).setString(_key, arabic ? 'ar' : 'en');
}

/// The words for the language the page is shown in: the English and the
/// Arabic side by side where they are used, so neither drifts from the other.
extension Tr on BuildContext {
  bool get isAr => Localizations.localeOf(this).languageCode == 'ar';

  String tr(String en, String ar) => isAr ? ar : en;
}

/// The app's own error messages (lib/core/error/failures.dart) in Arabic.
/// A message the server wrote is shown as it came.
const _failuresAr = {
  'No internet connection.': 'مفيش إنترنت.',
  'Request timed out.': 'الاتصال أخد وقت طويل. حاول تاني.',
  'Session expired. Please sign in again.':
      'انتهت الجلسة. سجّل الدخول تاني من فضلك.',
  'You do not have access to this resource.': 'حضرتك مش مسموح لك تفتح ده.',
  'Not found.': 'مش موجود.',
  'Server error. Please try again.': 'حصلت مشكلة عندنا. حاول تاني من فضلك.',
  'Something went wrong.': 'حصلت مشكلة.',
  'Local data unavailable.': 'البيانات مش متاحة على الموبايل دلوقتي.',
  'Your account has been blocked. Please contact support.':
      'الحساب ده متوقف. كلمنا من فضلك.',
  'You have been signed out. Please sign in again.':
      'اتعمل تسجيل خروج. سجّل الدخول تاني من فضلك.',
};

extension TrMessage on BuildContext {
  /// [message] in Arabic when it is one of the app's own; else unchanged.
  String trMessage(String message) => failureText(message, arabic: isAr);
}

/// [TrMessage.trMessage] without a context, for after an await.
String failureText(String message, {required bool arabic}) =>
    arabic ? _failuresAr[message] ?? message : message;

/// Words someone wrote (a teacher's note, a comment) read in their own
/// direction: an English note in the Arabic app keeps its full stop at the
/// end, an Arabic one in the English app starts on the right.
TextDirection proseDirection(String s) =>
    Bidi.detectRtlDirectionality(s) ? TextDirection.rtl : TextDirection.ltr;
