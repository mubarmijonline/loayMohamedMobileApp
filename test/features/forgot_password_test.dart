import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/core/error/failures.dart';
import 'package:loay_mohamed_elearning/core/providers.dart';
import 'package:loay_mohamed_elearning/features/auth/data/auth_repository.dart';
import 'package:loay_mohamed_elearning/features/auth/domain/student_user.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/auth_controller.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/login_screen.dart';
import 'package:mocktail/mocktail.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _Repo extends Mock implements AuthRepository {}

PasswordRequest _request(String status, {String? reason}) => PasswordRequest(
      token: 'tok',
      code: 'R-4K7P',
      status: status,
      reason: reason,
    );

/// Forgot password, from the sign-in page to the app being open.
void main() {
  late _Repo repo;

  Future<void> open(WidgetTester tester) async {
    repo = _Repo();
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(repo),
          signInOptionsProvider.overrideWith(
            (ref) async => const SignInOptions(parentPassword: true),
          ),
        ],
        child: MaterialApp(
          theme: AppTheme.light(),
          home: const LoginScreen(),
          routes: {'/home': (_) => const Scaffold(body: Text('the app'))},
        ),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
  }

  Future<void> settle(WidgetTester tester) async {
    for (var i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 100));
    }
  }

  testWidgets('ask, wait for the team, choose a password, signed in',
      (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextFormField).first, '1001234562');
    await tester.tap(find.text('Forgot password?'));
    await settle(tester);

    when(() => repo.askPasswordReset('+201001234562'))
        .thenAnswer((_) async => _request('pending'));
    when(() => repo.passwordRequest('tok'))
        .thenAnswer((_) async => _request('pending'));
    await tester.tap(find.text('Send request'));
    await settle(tester);
    expect(find.text('R-4K7P'), findsOneWidget);
    verify(() => repo.askPasswordReset('+201001234562')).called(1);

    // Approved while the student waits: the form comes by itself.
    when(() => repo.passwordRequest('tok'))
        .thenAnswer((_) async => _request('approved'));
    await tester.pump(const Duration(seconds: 8));
    await settle(tester);
    await tester.enterText(find.byKey(const Key('new-password')), 'new-pass-9');
    await tester.enterText(find.byKey(const Key('new-password-again')), 'nope');
    await tester.tap(find.text('Save and sign in'));
    await tester.pump();
    expect(find.text('The two do not match'), findsOneWidget);

    when(() => repo.resetPassword('tok', 'new-pass-9')).thenAnswer(
      (_) async => StudentUser.fromJson(
        const {'id': '1', 'full_name': 'A Student', 'role': 'student'},
      ),
    );
    await tester.enterText(
      find.byKey(const Key('new-password-again')),
      'new-pass-9',
    );
    await tester.tap(find.text('Save and sign in'));
    await settle(tester);
    expect(find.text('the app'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a number no account uses says so; a declined one says why',
      (tester) async {
    await open(tester);
    await tester.enterText(find.byType(TextFormField).first, '1001234562');
    await tester.tap(find.text('Forgot password?'));
    await settle(tester);

    when(() => repo.askPasswordReset(any()))
        .thenThrow(const NotFoundFailure('No account uses that number.'));
    await tester.tap(find.text('Send request'));
    await settle(tester);
    expect(find.text('No account uses that number.'), findsOneWidget);

    when(() => repo.askPasswordReset(any())).thenAnswer(
      (_) async => _request('declined', reason: 'Call the centre.'),
    );
    await tester.tap(find.text('Send request'));
    await settle(tester);
    expect(find.text('Call the centre.'), findsOneWidget);
    expect(find.text('Send a new request'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('parents are not offered it', (tester) async {
    await open(tester);
    expect(find.text('Forgot password?'), findsOneWidget);
    await tester.tap(find.text('Parent'));
    await settle(tester);
    await settle(tester);
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Forgot password?'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
