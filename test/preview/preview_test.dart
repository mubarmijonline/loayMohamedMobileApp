// Screenshots of the real screens against a pretend server, for comparing
// the app with the website (docs/milestones/03-ui-revamp.md).
//
// Off by default. Run:
//   flutter test test/preview --dart-define=PREVIEW_OUT=/some/dir
// Writes <screen>-<phone|tablet>-<light|dark>.png there. Every name, mark and
// date below is made up.
import 'package:intl/intl.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:loay_mohamed_elearning/app/app_shell.dart';
import 'package:loay_mohamed_elearning/core/design/app_theme.dart';
import 'package:loay_mohamed_elearning/core/env/app_env.dart';
import 'package:loay_mohamed_elearning/core/network/api_client.dart';
import 'package:loay_mohamed_elearning/core/providers.dart';
import 'package:loay_mohamed_elearning/core/storage/secure_token_store.dart';
import 'package:loay_mohamed_elearning/features/assignments/assignment_detail_screen.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/auth_controller.dart';
import 'package:loay_mohamed_elearning/features/assignments/assignments_screen.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/forgot_password_screen.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/login_screen.dart';
import 'package:loay_mohamed_elearning/features/notifications/push_service.dart';
import 'package:loay_mohamed_elearning/features/onboarding/onboarding_screen.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/parent_otp_screen.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/register_screen.dart';
import 'package:loay_mohamed_elearning/features/auth/presentation/splash_screen.dart';
import 'package:loay_mohamed_elearning/features/announcements/announcements_screen.dart';
import 'package:loay_mohamed_elearning/features/parent/parent_home_screen.dart';
import 'package:loay_mohamed_elearning/features/profile/complete_profile_screen.dart';
import 'package:loay_mohamed_elearning/features/settings/settings_screen.dart';
import 'package:loay_mohamed_elearning/features/subjects/subject_detail_screen.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'areas/all.dart';

const _out = String.fromEnvironment('PREVIEW_OUT');

/// A phone that does not allow notifications yet: the home page says so.
class _Push extends PushService {
  _Push(super.ref);
  @override
  Future<bool> init() async => true;
  @override
  Future<bool> shouldAsk() async => true;
  @override
  bool get isOn => false;
}

/// Photograph the loading state instead: only the sign-in is answered.
///   --dart-define=PREVIEW_LOADING=true
const _loading = bool.fromEnvironment('PREVIEW_LOADING');

String _iso(int days) =>
    DateTime.now().toUtc().add(Duration(days: days)).toIso8601String();

const _cls = 'c1';
const _className = 'IGCSE Maths 4MA1 - Group A';

Map<String, dynamic> _assignment(
  String id,
  String title,
  String type,
  int due,
  String status, {
  num? grade,
  num max = 100,
}) =>
    {
      '_id': id,
      'title': title,
      'type': type,
      'description': 'Answer every question. Show your working.',
      'class_id': _cls,
      'class_name': _className,
      'due_at': _iso(due),
      'created_at': _iso(due - 5),
      'submission_status': status,
      'max_score': max,
      if (grade != null)
        'submission': {
          '_id': 's$id',
          'status': 'graded',
          'grade': grade,
          'released': true,
          'submitted_at': _iso(due - 1),
          'graded_at': _iso(due + 1),
        },
    };

final _assignments = [
  _assignment(
    'a1',
    'Homework 7: Circle theorems',
    'homework',
    2,
    'pending',
    max: 40,
  ),
  _assignment('a2', 'Homework 6: Vectors', 'homework', -1, 'overdue', max: 30),
  _assignment('a3', 'Exam 3: Paper 1H mock', 'quiz', -10, 'graded', grade: 82),
  _assignment(
    'a5',
    'Homework 5: Simultaneous equations',
    'homework',
    -12,
    'graded',
    grade: 27,
    max: 30,
  ),
  _assignment('a4', 'Exam 2: Paper 2H mock', 'quiz', -30, 'graded', grade: 74),
];

final _content = [
  for (final (i, t, g, w) in [
    (0, 'Circle theorems part 1', 'Circles', true),
    (1, 'Circle theorems part 2', 'Circles', false),
    (2, 'Tangents and chords', 'Circles', false),
    (3, 'Quadratic equations', 'Algebra', true),
    (4, 'Completing the square', 'Algebra', false),
    (5, 'Simultaneous equations', 'Algebra', false),
  ])
    {
      '_id': 'v$i',
      'title': t,
      'type': 'video',
      'group_title': g,
      'class_id': _cls,
      'class_name': _className,
      'subject_id': _cls,
      'duration_seconds': 1500 + i * 120,
      'order_index': i,
      'provider': 'drive',
      'watched': w,
      'created_at': _iso(-20 + i),
    },
];

final _classRow = {
  '_id': _cls,
  'name': _className,
  'level': 'IGCSE',
  'subject': 'Mathematics',
  'teacher_name': 'Mr. Loay Motawie',
  'exam_board': 'june_2027',
  'is_active': true,
  'homework_total': 12,
  'homework_done': 9,
  'quiz_total': 4,
  'quiz_done': 3,
  'video_total': 6,
  'video_watched': 2,
  'lessons_count': 6,
  'pending_tasks': 8,
  'completed_tasks': 14,
  'total_tasks': 22,
  'completion_percent': 64,
};

final _notifications = [
  {
    '_id': 'n1',
    'title': 'New homework',
    'body': 'Homework 7: Circle theorems is due on Friday.',
    'type': 'assignment_due',
    'read': false,
    'created_at': _iso(0),
  },
  {
    '_id': 'n2',
    'title': 'Exam marked',
    'body': 'Exam 3: Paper 1H mock: 82/100, grade 8.',
    'type': 'grade_posted',
    'read': false,
    'created_at': _iso(-1),
  },
  {
    '_id': 'n3',
    'title': 'New video',
    'body': 'Tangents and chords was added to Circles.',
    'type': 'announcement',
    'read': true,
    'created_at': _iso(-2),
  },
];

const _user = {
  '_id': 'u1',
  'full_name': 'Sara Ahmed',
  'email': 'sara@example.test',
  'phone': '+201000000000',
  'parent_phone': '+201000000001',
  'school': 'Example School',
  'grade': '10',
  'role': 'student',
  'has_password': true,
};

/// Set per test: the parent previews sign in as a parent.
bool _asParent = false;

const _parent = {
  '_id': 'p1',
  'full_name': 'Ahmed Ali',
  'phone': '+201000000001',
  'role': 'parent',
  'linked_students': [
    {'_id': 'u1', 'full_name': 'Sara Ahmed', 'grade': '10'},
    {'_id': 'u2', 'full_name': 'Omar Ahmed', 'grade': '8'},
  ],
};

Object? _parentAnswer(String p) {
  if (p.endsWith('/assignments')) {
    return {
      'assignments': [
        {
          '_id': 'pa1',
          'title': 'Homework 7: Circle theorems',
          'subject': _className,
          'due_date': _iso(2),
          'status': 'pending',
        },
        {
          '_id': 'pa2',
          'title': 'Homework 6: Vectors',
          'subject': _className,
          'due_date': _iso(-1),
          'status': 'late',
        },
        {
          '_id': 'pa3',
          'title': 'Homework 5: Simultaneous equations',
          'subject': _className,
          'due_date': _iso(-12),
          'status': 'graded',
          'grade': 27,
          'max_grade': 30,
        },
      ],
    };
  }
  if (p.endsWith('/quizzes')) {
    return {
      'quizzes': [
        {
          '_id': 'pq1',
          'title': 'Exam 3: Paper 1H mock',
          'subject': _className,
          'due_date': _iso(-10),
          'status': 'graded',
          'grade': 82,
          'max_grade': 100,
        },
        {
          '_id': 'pq2',
          'title': 'Exam 4: Paper 2H mock',
          'subject': _className,
          'due_date': _iso(9),
          'status': 'pending',
        },
      ],
    };
  }
  if (p.endsWith('/progress')) {
    return {
      'overall_percent': 78.5,
      'subjects': [
        {
          '_id': 'c1',
          'name': _className,
          'grade_percent': 78.5,
          'absence_count': 1,
        },
      ],
    };
  }
  if (p.endsWith('/attendance')) {
    return {
      'month': '2026-12',
      'summary': {'present': 7, 'absent': 1, 'late': 1, 'total': 9},
      'attendance_rate': 78,
      'records': [
        {'date': '2026-12-08', 'status': 'present', 'subject_name': _className},
        {'date': '2026-12-03', 'status': 'late', 'subject_name': _className},
        {'date': '2026-12-01', 'status': 'absent', 'subject_name': _className},
      ],
    };
  }
  if (p.endsWith('/notifications')) {
    return {
      'notifications': [
        {
          '_id': 'pn1',
          'title': 'Exam marked',
          'body': 'Exam 3: 82/100.',
          'category': 'grade',
          'read': false,
          'created_at': _iso(-1),
        },
        {
          '_id': 'pn2',
          'title': 'Absent',
          'body': 'Sara missed the lesson on 1 Dec.',
          'category': 'attendance',
          'read': true,
          'created_at': _iso(-9),
        },
      ],
    };
  }
  return null;
}

Object? _answer(String path, Map<String, dynamic> q) {
  final p = path.replaceFirst(RegExp(r'^.*/api/v1'), '');
  // The website's own API through the app's bridge: each area answers its own.
  if (p.startsWith('/web/')) return webAnswer(p.substring(5), q);
  if (p == '/auth/me') return _asParent ? _parent : _user;
  if (p.startsWith('/parent/students/')) return _parentAnswer(p);
  if (p == '/student/profile') return {'user': _user};
  if (p == '/student/dashboard') {
    return {
      'classes': [_classRow],
      'homework_assignments':
          _assignments.where((a) => a['type'] == 'homework').toList(),
      'quiz_assignments':
          _assignments.where((a) => a['type'] == 'quiz').toList(),
      'content_items': _content,
      'announcements': const [],
      'kpis': {'not_submitted': 2, 'total_content': 6},
      'unread_notifications': 2,
    };
  }
  if (p == '/student/classes') return [_classRow];
  if (p == '/student/subjects') {
    return {
      'subjects': [
        {..._classRow, 'title': _className, 'enrollment_status': 'enrolled'},
      ],
      'counts': {'total': 1, 'enrolled': 1, 'pending': 0, 'available': 0},
    };
  }
  if (p == '/student/enrollments') {
    return [
      {'_id': 'e1', 'subject_id': _cls, 'status': 'approved'},
    ];
  }
  if (p == '/student/content') return _content;
  if (p.startsWith('/student/subjects/') && p.endsWith('/lessons')) {
    return const [];
  }
  if (p == '/student/assignments' || p == '/student/quizzes') {
    final type = p.endsWith('quizzes') ? 'quiz' : q['type'];
    return type == null
        ? _assignments
        : _assignments.where((a) => a['type'] == type).toList();
  }
  if (p.startsWith('/student/assignments/a1')) {
    return {'assignment': _assignments[0], 'submission': null};
  }
  if (p.startsWith('/student/assignments/')) {
    final a = Map<String, dynamic>.of(_assignments[2]);
    final sub = Map<String, dynamic>.from(a.remove('submission') as Map);
    sub['feedback'] =
        'Strong algebra. Give a reason for every circle theorem step.';
    sub['marking'] = {
      'parts': [
        {'label': 'Q1', 'topic': 'Number', 'max': 4, 'awarded': 4, 'ok': true},
        {
          'label': 'Q2',
          'topic': 'Algebra',
          'max': 6,
          'awarded': 5,
          'comment': 'Sign slip in the last line',
          'ok': false,
        },
        {
          'label': 'Q3',
          'topic': 'Circles',
          'max': 5,
          'awarded': 2,
          'comment': 'Reason missing',
          'ok': false,
        },
      ],
      'total_awarded': 82,
      'total_max': 100,
      'percentage': 82,
      'strengths': ['Algebraic manipulation', 'Number work'],
      'priorities': ['Give reasons for circle theorems'],
      'target': 'Grade 9 by June',
    };
    return {'assignment': a, 'submission': sub};
  }
  if (p == '/notifications') {
    return {'notifications': _notifications, 'unread_count': 2};
  }
  if (p == '/notifications/latest') {
    return {'items': _notifications, 'unread_count': 2};
  }
  if (p == '/announcements') {
    return [
      {
        '_id': 'an1',
        'title': 'Mock exams next week',
        'body': 'Paper 1H on Monday and Paper 2H on Thursday, both in class.',
        'created_at': _iso(-1),
      },
      {
        '_id': 'an2',
        'title': 'Holiday',
        'body': 'No lessons on Friday. Homework 8 is due Monday instead.',
        'created_at': _iso(-6),
      },
    ];
  }
  return null;
}

class _Server implements HttpClientAdapter {
  @override
  Future<ResponseBody> fetch(
    RequestOptions o,
    Stream<List<int>>? body,
    Future<void>? cancel,
  ) async {
    if (_loading && !o.path.contains('/auth/')) {
      return Completer<ResponseBody>().future;
    }
    final data = _answer(o.path, o.queryParameters);
    if (data == null) {
      return ResponseBody.fromString(
        '{"success":false}',
        404,
        headers: {
          Headers.contentTypeHeader: [Headers.jsonContentType],
        },
      );
    }
    return ResponseBody.fromString(
      jsonEncode({'success': true, 'data': data}),
      200,
      headers: {
        Headers.contentTypeHeader: [Headers.jsonContentType],
      },
    );
  }

  @override
  void close({bool force = false}) {}
}

class _Tokens implements SecureTokenStore {
  @override
  Future<void> clear() async {}
  @override
  bool get isEphemeral => false;
  @override
  Future<TokenBundle?> read() async =>
      const TokenBundle(accessToken: 'a', refreshToken: 'r');
  @override
  Future<void> save(TokenBundle b) async {}
}

Future<void> _loadFonts() async {
  Future<void> family(String name, List<String> files) async {
    final loader = FontLoader(name);
    for (final f in files) {
      loader.addFont(
        File(f).readAsBytes().then((b) => ByteData.view(b.buffer)),
      );
    }
    await loader.load();
  }

  await family('GoogleSans', [
    for (final w in ['Regular', 'Medium', 'SemiBold', 'Bold'])
      'assets/fonts/GoogleSans-$w.ttf',
  ]);
  final sdk = Platform.environment['FLUTTER_ROOT'] ?? '/development/flutter';
  await family('MaterialIcons', [
    '$sdk/bin/cache/artifacts/material_fonts/MaterialIcons-Regular.otf',
  ]);
  // A phone draws Arabic with its own font. Here one is lent to a family the
  // app already falls back to, or Arabic comes out as boxes.
  const arabic = '/usr/share/fonts/truetype/noto/NotoSansArabic';
  if (File('$arabic-Regular.ttf').existsSync()) {
    await family('Noto Color Emoji', [
      '$arabic-Regular.ttf',
      '$arabic-Bold.ttf',
    ]);
  }
}

const _sizes = {
  'phone': Size(390, 844),
  'tablet': Size(820, 1180),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUpAll(() async {
    await AppEnv.load(Flavor.dev);
    await _loadFonts();
  });

  final screens = <String, Widget Function()>{
    'home': () => const AppShell(),
    'courses': () => const AppShell(initialIndex: 1),
    'tasks': () => const AppShell(initialIndex: 2),
    'profile': () => const AppShell(initialIndex: 4),
    'course': () => const SubjectDetailScreen(subjectId: _cls),
    'exam': () => const AssignmentDetailScreen(id: 'a3'),
    'homework': () => const AssignmentDetailScreen(id: 'a1'),
    'exams-list': () => const AssignmentsScreen(type: 'quiz'),
    'onboarding-student-0': () =>
        const OnboardingScreen(parent: false, initialPage: 0),
    'onboarding-student-1': () =>
        const OnboardingScreen(parent: false, initialPage: 1),
    'onboarding-student-2': () =>
        const OnboardingScreen(parent: false, initialPage: 2),
    'onboarding-student-3': () =>
        const OnboardingScreen(parent: false, initialPage: 3),
    'onboarding-student-4': () =>
        const OnboardingScreen(parent: false, initialPage: 4),
    'onboarding-parent-0': () =>
        const OnboardingScreen(parent: true, initialPage: 0),
    'onboarding-parent-ar-0': () => const OnboardingScreen(
          parent: true,
          initialPage: 0,
          arabic: true,
        ),
    'onboarding-parent-ar-1': () => const OnboardingScreen(
          parent: true,
          initialPage: 1,
          arabic: true,
        ),
    'onboarding-parent-ar-2': () => const OnboardingScreen(
          parent: true,
          initialPage: 2,
          arabic: true,
        ),
    'onboarding-parent-ar-3': () => const OnboardingScreen(
          parent: true,
          initialPage: 3,
          arabic: true,
        ),
    'onboarding-parent-1': () =>
        const OnboardingScreen(parent: true, initialPage: 1),
    'onboarding-parent-2': () =>
        const OnboardingScreen(parent: true, initialPage: 2),
    'onboarding-parent-3': () =>
        const OnboardingScreen(parent: true, initialPage: 3),
    'login': () => const LoginScreen(),
    'forgot-password': () => const ForgotPasswordScreen(),
    'sign-in-code': () => const ParentOtpScreen(
          phone: '+201001234562',
          expiresIn: 300,
          resendAfter: 45,
        ),
    'register': () => const RegisterScreen(),
    'splash': () => const SplashScreen(),
    'settings': () => const SettingsScreen(),
    'complete-profile': () => const CompleteProfileScreen(),
    'announcements': () => const AnnouncementsScreen(),
    'parent-home': () => const ParentHomeScreen(),
    ...areaScreens,
  };
  // The parent side again in Arabic, right to left: 'parent-home@ar'.
  screens.addAll({
    for (final e in screens.entries.toList())
      if (e.key.startsWith('parent')) '${e.key}@ar': e.value,
  });

  for (final screen in screens.entries) {
    for (final size in _sizes.entries) {
      for (final dark in [false, true]) {
        final name = '${screen.key}-${size.key}-${dark ? 'dark' : 'light'}';
        testWidgets(
          name,
          (tester) async {
            SharedPreferences.setMockInitialValues({});
            final prefs = await SharedPreferences.getInstance();
            final tokens = _Tokens();
            final client = ApiClient(
              tokenStore: tokens,
              onForceLogout: ({String? reason, String? message}) async {},
            );
            client.dio.httpClientAdapter = _Server();
            final container = ProviderContainer(
              overrides: [
                sharedPreferencesProvider.overrideWithValue(prefs),
                tokenStoreProvider.overrideWithValue(tokens),
                apiClientProvider.overrideWithValue(client),
                pushServiceProvider.overrideWith(_Push.new),
              ],
            );
            addTearDown(container.dispose);
            await tester.runAsync(
              () {
                _asParent = screen.key.startsWith('parent');
                return container
                    .read(authControllerProvider.notifier)
                    .bootstrap();
              },
            );

            tester.view.physicalSize = size.value * 3;
            tester.view.devicePixelRatio = 3;
            tester.view.padding = const FakeViewPadding(top: 141, bottom: 102);
            addTearDown(tester.view.reset);

            final boundary = GlobalKey();
            // As the app does for an Arabic parent (lib/app/app.dart).
            DateFormat.useNativeDigitsByDefaultFor('ar', false);
            Intl.defaultLocale = screen.key.endsWith('@ar') ? 'ar' : 'en';
            await tester.pumpWidget(
              UncontrolledProviderScope(
                container: container,
                child: RepaintBoundary(
                  key: boundary,
                  child: MaterialApp(
                    debugShowCheckedModeBanner: false,
                    theme: AppTheme.light(),
                    darkTheme: AppTheme.dark(),
                    themeMode: dark ? ThemeMode.dark : ThemeMode.light,
                    locale: Locale(screen.key.endsWith('@ar') ? 'ar' : 'en'),
                    supportedLocales: const [Locale('en'), Locale('ar')],
                    localizationsDelegates:
                        GlobalMaterialLocalizations.delegates,
                    home: screen.value(),
                  ),
                ),
              ),
            );
            // Let the fake server answer and the images decode.
            for (var i = 0; i < 6; i++) {
              await tester.runAsync(
                () => Future<void>.delayed(const Duration(milliseconds: 60)),
              );
              await tester.pump(const Duration(milliseconds: 300));
            }
            for (final e in find.byType(Image).evaluate()) {
              final img = (e.widget as Image).image;
              await tester.runAsync(() => precacheImage(img, e));
            }
            await tester.pump(const Duration(seconds: 2));
            final ro = boundary.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final bytes = await tester.runAsync(() async {
              final image = await ro.toImage(pixelRatio: 2);
              final png =
                  await image.toByteData(format: ui.ImageByteFormat.png);
              return png!.buffer.asUint8List();
            });
            File('$_out/$name.png').writeAsBytesSync(bytes!);
          },
          skip: _out.isEmpty,
        );
      }
    }
  }
}
