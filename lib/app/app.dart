import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:secure_application/secure_application.dart';

import '../core/design/app_theme.dart';
import '../core/error/failures.dart';
import '../core/l10n/language.dart';
import '../features/announcements/announcements_screen.dart';
import '../features/assignments/assignment_detail_screen.dart';
import '../features/assignments/assignments_screen.dart';
import '../features/attendance/attend_screen.dart';
import '../features/attendance/checkin.dart';
import '../features/auth/presentation/auth_controller.dart';
import '../features/auth/presentation/login_screen.dart';
import '../features/auth/presentation/register_screen.dart';
import '../features/auth/presentation/splash_screen.dart';
import '../features/content_player/content_player_screen.dart';
import '../features/content_player/qr_clip_player_screen.dart';
import '../features/library/classified.dart';
import '../features/library/classified_section.dart';
import '../features/library/library_repository.dart';
import '../features/library/past_papers_screen.dart';
import '../features/library/qr_scan_screen.dart';
import '../features/library/session_pdfs_screen.dart';
import '../features/notifications/notifications_controller.dart';
import '../features/notifications/notifications_screen.dart';
import '../features/onboarding/onboarding_screen.dart';
import '../features/notifications/push_service.dart';
import '../features/parent/first_password_screen.dart';
import '../features/parent/parent_home_screen.dart';
import '../features/providers.dart';
import '../features/sync/realtime_poll_service.dart';
import '../features/profile/profile_screen.dart';
import '../features/profile/complete_profile_screen.dart';
import '../features/settings/settings_screen.dart';
import '../features/subjects/subject_detail_screen.dart';
import '../features/subjects/join_class_screen.dart';
import '../features/subjects/subjects_screen.dart';
import '../features/subjects/web_courses.dart';
import 'app_shell.dart';
import 'site_links.dart';

class LoayMohamedApp extends ConsumerStatefulWidget {
  const LoayMohamedApp({super.key});
  @override
  ConsumerState<LoayMohamedApp> createState() => _LoayMohamedAppState();
}

/// The splash has been up long enough (2 s, for the logo to assemble).
final splashElapsedProvider = StateProvider<bool>((ref) => false);

class _LoayMohamedAppState extends ConsumerState<LoayMohamedApp>
    with WidgetsBindingObserver {
  /// One for the app's whole life: made in build, as it was, every rebuild
  /// replaced it and lost its locked/unlocked state. Secured from the start
  /// so Android's FLAG_SECURE is on throughout (no screenshots/recording).
  final _secure = SecureApplicationController(
    SecureApplicationState(secured: true, authenticated: true),
  );

  /// A website link waiting for the app to be ready (signed in, past the
  /// splash), as the app route to open; see [appRouteFor].
  String? _pendingLink;

  @override
  void initState() {
    super.initState();
    // Before MaterialApp's own observer, so a link the phone hands over is
    // taken here and opened when the app is ready, not pushed as a route.
    WidgetsBinding.instance.addObserver(this);
    // The launch page stays long enough for the logo's whole greeting
    // (owner, 2026-12-11: on a fast phone it barely showed).
    Future<void>.delayed(_splashTime).then((_) {
      if (!mounted) return;
      ref.read(splashElapsedProvider.notifier).state = true;
      _openPendingLink();
    });
    // Bootstrap auth on app start.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(authControllerProvider.notifier).bootstrap();
      // Activate push side-effect listener.
      ref.read(pushBootstrapProvider);
      // Activate realtime polling fallback (covers cases where push isn't
      // delivered, e.g. iOS simulator or denied permission).
      ref.read(realtimePollBootstrapProvider);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _secure.dispose();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Belt and braces for the cover: whatever path brought the app back,
    // it is visible again.
    if (state == AppLifecycleState.resumed && _secure.locked) {
      _secure.unlock();
    }
    if (state == AppLifecycleState.paused) {
      _awaySince ??= DateTime.now();
    } else if (state == AppLifecycleState.resumed) {
      final away = _awaySince;
      _awaySince = null;
      // Back after a while: iOS resumes the app where it was, with no launch
      // page, so the app shows its own over the screen for a moment.
      if (away != null &&
          DateTime.now().difference(away) >= _welcomeBackAfter &&
          ref.read(splashElapsedProvider)) {
        setState(() => _welcomeBack = true);
        Future<void>.delayed(_splashTime).then((_) {
          if (mounted) setState(() => _welcomeBack = false);
        });
      }
    }
  }

  /// How long the launch page shows: the logo's greeting and a breath.
  static const _splashTime = Duration(milliseconds: 2600);

  /// Away this long and the launch page greets the student again.
  static const _welcomeBackAfter = Duration(minutes: 10);

  DateTime? _awaySince;
  bool _welcomeBack = false;

  @override
  Future<bool> didPushRouteInformation(RouteInformation info) async {
    _takeLink(info.uri.toString());
    return true;
  }

  /// A website link opened the app (or was handed over while it ran).
  void _takeLink(String link) {
    final route = appRouteFor(link);
    if (route == null || route == '/') return;
    _pendingLink = route;
    _openPendingLink();
  }

  /// Opens the waiting link once a student is signed in and past the
  /// splash; until then it waits (a registration link opened while signed
  /// out joins the class right after signing in). Parents have none of the
  /// student pages, so their links just open the app.
  void _openPendingLink() {
    final route = _pendingLink;
    if (route == null) return;
    final auth = ref.read(authControllerProvider);
    if (auth.status != AuthStatus.authenticated ||
        !ref.read(splashElapsedProvider)) {
      return;
    }
    final user = auth.user;
    if (user == null || user.isParent) {
      _pendingLink = null;
      return;
    }
    if (!user.isProfileComplete) return;
    _pendingLink = null;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      ref.read(rootNavigatorKeyProvider).currentState?.pushNamed(route);
    });
  }

  @override
  Widget build(BuildContext context) {
    final navKey = ref.read(rootNavigatorKeyProvider);
    final themeMode = ref.watch(themeModeProvider);

    // Parents may read the app in Arabic: right to left, Arabic dates and
    // the system's own words (Copy, OK). Figures stay 0-9, as marks are
    // written on the website and on papers.
    final parent = ref.watch(
      authControllerProvider.select((a) => a.user?.isParent ?? false),
    );
    final arabic = parent && ref.watch(parentArabicProvider);
    final locale = Locale(arabic ? 'ar' : 'en');
    DateFormat.useNativeDigitsByDefaultFor('ar', false);
    Intl.defaultLocale = locale.languageCode;

    // Central logout handler — whenever auth transitions FROM authenticated (or
    // unknown) TO unauthenticated, push to /login and clear the entire stack.
    // This is the single source of truth for post-logout navigation so that
    // individual screens don't need their own navigation calls.
    ref.listen<AuthState>(authControllerProvider, (prev, next) {
      // ─── unauthenticated → authenticated (login / social sign-in) ───────
      // The MaterialApp.home: property has already rebuilt to the correct
      // post-auth screen (AppShell / ParentHomeScreen / CompleteProfile),
      // but it sits UNDER any routes we pushed while logged-out (e.g. the
      // pushed /login route after a previous logout). Pop everything down
      // to the root route to reveal it.
      if (next.status == AuthStatus.authenticated &&
          prev?.status != AuthStatus.authenticated) {
        // Home's data is asked for while the launch page still shows, so it
        // is usually there when Home opens.
        if (next.user?.isStudent ?? false) {
          ref
            ..read(studentClassesProvider)
            ..read(webCoursesProvider)
            ..read(assignmentsProvider(null))
            ..read(sessionPdfsProvider)
            ..read(pastPaperVideosProvider)
            ..read(notificationsControllerProvider);
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          navKey.currentState?.popUntil((r) => r.isFirst);
          _openPendingLink();
        });
        return;
      }

      if (next.status != AuthStatus.unauthenticated) return;
      // Only fire when we were previously in a non-unauthenticated state to
      // avoid re-navigating on every build while already on the login screen.
      if (prev?.status == AuthStatus.unauthenticated) return;

      WidgetsBinding.instance.addPostFrameCallback((_) {
        final ctx = navKey.currentContext;
        if (ctx == null) return;

        // Show an explanatory message for server-driven logouts.
        final err = next.error;
        if (err is AccountBlockedFailure) {
          showDialog<void>(
            context: ctx,
            barrierDismissible: false,
            builder: (dialogCtx) => AlertDialog(
              icon: Icon(
                Icons.block_rounded,
                color: Theme.of(dialogCtx).colorScheme.error,
                size: 36,
              ),
              title: const Text('Account blocked'),
              content: Text(err.message),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
        } else if (err is SessionRevokedFailure) {
          ScaffoldMessenger.maybeOf(ctx)
              ?.showSnackBar(SnackBar(content: Text(err.message)));
        }

        // Always navigate to /login and clear the stack, regardless of the
        // reason for logout (manual, token expiry, server revoke, blocked).
        // To the root, which shows sign-in now and the right home after it.
        Navigator.of(ctx).pushNamedAndRemoveUntil(
          Navigator.defaultRouteName,
          (_) => false,
        );
      });
    });

    return MaterialApp(
      navigatorKey: navKey,
      title: 'Loay Motawie',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light(),
      darkTheme: AppTheme.dark(),
      themeMode: themeMode,
      locale: locale,
      supportedLocales: const [Locale('en'), Locale('ar')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => SecureApplication(
        nativeRemoveDelay: 0,
        autoUnlockNative: true,
        secureApplicationController: _secure,
        // The black cover goes up when the app leaves the screen (so the
        // app switcher shows no lesson) and must come down when it returns.
        // Without this it never did: opening a marked paper in the phone's
        // viewer and coming back left a black screen nothing could leave.
        onNeedUnlock: (controller) async {
          controller?.authSuccess(unlock: true);
          return null;
        },
        child: SecureGate(
          blurr: 60,
          opacity: 1.0,
          lockedBuilder: (context, controller) => const ColoredBox(
            color: Colors.black,
            child: SizedBox.expand(),
          ),
          child: Stack(
            children: [
              child ?? const SizedBox.shrink(),
              // The launch page again, after a long time away; it fades out.
              Positioned.fill(
                child: IgnorePointer(
                  ignoring: !_welcomeBack,
                  child: AnimatedSwitcher(
                    duration: const Duration(milliseconds: 450),
                    // In at once (it stands for the launch), out with a fade.
                    reverseDuration: const Duration(milliseconds: 450),
                    transitionBuilder: (c, anim) => _welcomeBack
                        ? c
                        : FadeTransition(opacity: anim, child: c),
                    child: _welcomeBack
                        ? const SplashScreen(key: ValueKey('welcome'))
                        : const SizedBox.shrink(),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
      // The first route is always the root (splash, sign-in or home); a
      // website link the app was opened with waits for it (see _takeLink).
      onGenerateInitialRoutes: (initial) {
        if (initial != Navigator.defaultRouteName) _takeLink(initial);
        return [_rootRoute()];
      },
      onGenerateRoute: (settings) {
        final name = settings.name ?? '/';
        if (name == Navigator.defaultRouteName) return _rootRoute(settings);
        // A class registration link (/r/<token> on the website).
        if (name.startsWith('/join/') && name.length > '/join/'.length) {
          return MaterialPageRoute(
            builder: (_) => JoinClassScreen(
              token: Uri.decodeComponent(name.substring('/join/'.length)),
            ),
            settings: settings,
          );
        }
        // Subject detail: /subjects/:id
        if (name.startsWith('/subjects/') &&
            name.length > '/subjects/'.length) {
          final id = name.substring('/subjects/'.length);
          return MaterialPageRoute(
            builder: (_) => SubjectDetailScreen(subjectId: id),
            settings: settings,
          );
        }
        // Check-in from a QR link: /attend/<token>, or the website's own
        // /student/app/attend/<token>.
        if (name.startsWith('/attend/') ||
            name.contains('/student/app/attend/')) {
          final token = checkinTokenFrom(name);
          if (token != null) {
            return MaterialPageRoute(
              builder: (_) => AttendScreen(token: token),
              settings: settings,
            );
          }
        }
        // A classified book's QR (/q/<code>, as printed) plays its clip.
        if (name.startsWith('/q/') || name.contains('/q/')) {
          final code = qrCodeFrom(name);
          if (code != null) {
            return MaterialPageRoute(
              builder: (_) => QrClipPlayerScreen(code: code),
              settings: settings,
            );
          }
        }
        if (name == '/scan') {
          return MaterialPageRoute(
            builder: (_) => const QrScanScreen(),
            settings: settings,
          );
        }
        if (name == '/classified') {
          return MaterialPageRoute(
            builder: (_) => const ClassifiedScreen(),
            settings: settings,
          );
        }
        // Handouts and past papers, optionally for one course:
        // /pdfs, /past-papers, ?class=<id>.
        final uri = Uri.tryParse(name);
        if (uri != null &&
            (uri.path == '/pdfs' || uri.path == '/past-papers')) {
          final classId = uri.queryParameters['class'];
          return MaterialPageRoute(
            builder: (_) => uri.path == '/pdfs'
                ? SessionPdfsScreen(classId: classId)
                : PastPaperVideosScreen(classId: classId),
            settings: settings,
          );
        }
        if (name == '/attend') {
          return MaterialPageRoute(
            builder: (_) => const AttendScreen(),
            settings: settings,
          );
        }
        // Assignment detail: /assignments/:id
        if (name.startsWith('/assignments/') &&
            name.length > '/assignments/'.length) {
          final id = name.substring('/assignments/'.length);
          return MaterialPageRoute(
            builder: (_) => AssignmentDetailScreen(id: id),
            settings: settings,
          );
        }
        switch (name) {
          case '/parent/home':
            return MaterialPageRoute(
              builder: (_) =>
                  const TourThen(parent: true, child: ParentHomeScreen()),
              settings: settings,
            );
          case '/home':
            return MaterialPageRoute(
              builder: (_) => const TourThen(parent: false, child: AppShell()),
              settings: settings,
            );
          case '/login':
            return MaterialPageRoute(
              builder: (_) => const LoginScreen(),
              settings: settings,
            );
          case '/register':
            return MaterialPageRoute(
              builder: (_) => const RegisterScreen(),
              settings: settings,
            );
          case '/subjects':
            return MaterialPageRoute(
              builder: (_) => const SubjectsScreen(),
              settings: settings,
            );
          case '/assignments':
            return MaterialPageRoute(
              builder: (_) => const AssignmentsScreen(),
              settings: settings,
            );
          case '/quizzes':
            return MaterialPageRoute(
              builder: (_) => const AssignmentsScreen(type: 'quiz'),
              settings: settings,
            );
          case '/announcements':
            return MaterialPageRoute(
              builder: (_) => const AnnouncementsScreen(),
              settings: settings,
            );
          case '/notifications':
            return MaterialPageRoute(
              builder: (_) => const NotificationsScreen(),
              settings: settings,
            );
          case '/profile':
            return MaterialPageRoute(
              builder: (_) => const ProfileScreen(),
              settings: settings,
            );
          case '/complete-profile':
            return MaterialPageRoute(
              builder: (_) => const CompleteProfileScreen(),
              settings: settings,
            );
          case '/settings':
            return MaterialPageRoute(
              builder: (_) => const SettingsScreen(),
              settings: settings,
            );
          case '/player':
            final args = settings.arguments as Map?;
            if (args == null) return null;
            return MaterialPageRoute(
              builder: (_) => ContentPlayerScreen(
                contentId: args['contentId'].toString(),
                lessonId: args['lessonId']?.toString(),
                subjectId: args['subjectId'].toString(),
                title: args['title']?.toString(),
              ),
              settings: settings,
            );
          default:
            return null;
        }
      },
    );
  }
}

Route<dynamic> _rootRoute([RouteSettings? settings]) => MaterialPageRoute<void>(
      settings:
          settings ?? const RouteSettings(name: Navigator.defaultRouteName),
      builder: (_) => const _RootHome(),
    );

/// The app's first page: the splash while the session is resolved, then
/// sign-in, or the signed-in person's home.
class _RootHome extends ConsumerWidget {
  const _RootHome();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authControllerProvider);
    if (auth.status == AuthStatus.unknown ||
        !ref.watch(splashElapsedProvider)) {
      return const SplashScreen();
    }
    if (auth.status != AuthStatus.authenticated) return const LoginScreen();
    final user = auth.user;
    // Parents go to their own home screen, after choosing their own
    // password if they are still on the school's (the portal refuses
    // everything until then).
    if (user != null && user.isParent) {
      if (user.mustChangePassword) return const ParentFirstPasswordScreen();
      // The tour, once per phone, before the first home.
      return const TourThen(parent: true, child: ParentHomeScreen());
    }
    if (user != null && !user.isProfileComplete) {
      return const CompleteProfileScreen();
    }
    return const TourThen(parent: false, child: AppShell());
  }
}
