import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/core/providers.dart';
import 'package:loay_mohamed_elearning/features/auth/data/auth_repository.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/auth_controller.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/code_screen.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/login_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// The new sign-in screens: the code goes as soon as its sixth digit lands
/// and a wrong one says so; the Parent tab asks for what the server says.
Future<void> _pump(
  WidgetTester tester,
  Widget home, {
  SignInOptions? options,
}) async {
  tester.view.physicalSize = const Size(400, 1600);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        signInOptionsProvider
            .overrideWith((ref) async => options ?? const SignInOptions()),
      ],
      child: MaterialApp(theme: AppTheme.light(), home: home),
    ),
  );
  await tester.pump(const Duration(seconds: 1));
}

void main() {
  testWidgets('the sixth digit sends the code; a wrong one says so',
      (tester) async {
    final tried = <String>[];
    await _pump(
      tester,
      CodeScreen(
        destination: 'WhatsApp on +201•••••562',
        expiresIn: 300,
        resendAfter: 60,
        onVerify: (code, celebrate) async {
          tried.add(code);
          return false;
        },
        onResend: () async => (300, 60),
      ),
    );
    expect(find.text('6-digit code'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('code-field')), '12345');
    await tester.pump();
    expect(tried, isEmpty, reason: 'five digits are not sent');
    await tester.enterText(find.byKey(const Key('code-field')), '123456');
    await tester.pump(const Duration(milliseconds: 300));
    expect(tried, ['123456']);
    expect(find.text('That code did not work.'), findsOneWidget);
    await tester.pump(const Duration(seconds: 1));
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('parents get a code today, a password when the server says',
      (tester) async {
    await _pump(tester, const LoginScreen());
    await tester.tap(find.text('Parent'));
    // The tab change starts on the next frame and lasts 320 ms.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Send Verification Code'), findsOneWidget);
    expect(find.text('Password'), findsNothing);
    await tester.pumpWidget(const SizedBox.shrink());

    await _pump(
      tester,
      const LoginScreen(),
      options: const SignInOptions(parentPassword: true),
    );
    await tester.tap(find.text('Parent'));
    // The tab change starts on the next frame and lasts 320 ms.
    await tester.pump();
    await tester.pump(const Duration(seconds: 1));
    await tester.pump();
    expect(find.text('Password'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('a parent never sees the code form first on Android',
      (tester) async {
    tester.view.physicalSize = const Size(400, 1600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final prefs = await SharedPreferences.getInstance();
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          // The server has not answered yet.
          signInOptionsProvider
              .overrideWith((ref) => Completer<SignInOptions>().future),
        ],
        child: MaterialApp(theme: AppTheme.light(), home: const LoginScreen()),
      ),
    );
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.text('Parent'));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.text('Send Verification Code'), findsNothing);
      expect(find.textContaining('verification code'), findsNothing);
      expect(find.text('Password'), findsOneWidget);
    }
    await tester.pumpWidget(const SizedBox.shrink());
  });
}
