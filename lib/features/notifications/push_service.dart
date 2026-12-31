import 'dart:io';

import 'package:device_info_plus/device_info_plus.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:onesignal_flutter/onesignal_flutter.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/env/app_env.dart';
import '../../core/logging/app_logger.dart';
import '../../core/providers.dart';
import '../_shared/models.dart';
import '../auth/presentation/auth_controller.dart';
import '../notifications/notifications_controller.dart';
import '../providers.dart';
import '../sync/app_data_sync.dart';

/// Encapsulates OneSignal lifecycle: init, permission, identity, payload routing.
class PushService {
  PushService(this._ref);
  final Ref _ref;

  static const _kPlayerIdKey = 'push.player_id';
  static const _kAskedKey = 'push.asked';
  static const _kSwitchKey = 'settings.push';

  Future<bool>? _started;

  /// True once OneSignal has started and knows whether this phone lets us
  /// notify; false when it could not start. Every caller waits for the same
  /// start, so nobody reads the permission before it is known.
  Future<bool> init() => _started ??= _start();

  Future<bool> _start() async {
    try {
      OneSignal.Debug.setLogLevel(
        AppEnv.I.enableLogging ? OSLogLevel.warn : OSLogLevel.none,
      );
      final started = OneSignal.initialize(AppEnv.I.oneSignalAppId);

      OneSignal.Notifications.addForegroundWillDisplayListener((event) {
        // Show the OS banner; also push to local inbox for in-session UX.
        _onForeground(event.notification);
        event.notification.display();
      });

      OneSignal.Notifications.addClickListener((event) {
        _onTap(event.notification);
      });
      await started;
      return true;
    } catch (e) {
      AppLogger.I.w('OneSignal not started: $e');
      return false;
    }
  }

  /// Whether the home page says that notifications are off: this phone does
  /// not allow them, nobody switched them off here, and it was not answered
  /// with "Don't ask again" or in the last few days. Nothing asked until
  /// 2027, so an iPhone or a phone with Android 13 never got one.
  Future<bool> shouldAsk() async {
    if (!await init() || OneSignal.Notifications.permission) return false;
    final cache = _ref.read(kvCacheProvider);
    return cache.getBool(_kSwitchKey, defaultValue: true) &&
        mayAskAgain(cache.getString(_kAskedKey), DateTime.now());
  }

  /// "Ask me later", or "Don't ask again" when [never].
  Future<void> answered({required bool never}) {
    final said = never ? 'never' : DateTime.now().toIso8601String();
    return _ref.read(kvCacheProvider).setString(_kAskedKey, said);
  }

  /// The phone allows them and nobody switched them off here.
  bool get isOn =>
      OneSignal.Notifications.permission &&
      _ref.read(kvCacheProvider).getBool(_kSwitchKey, defaultValue: true);

  /// The phone's own question; once it was refused there, its settings page.
  /// Whether the phone allows them now.
  Future<bool> turnOn() async {
    await init();
    final allowed = await OneSignal.Notifications.requestPermission(true);
    await OneSignal.User.pushSubscription.optIn();
    final cache = _ref.read(kvCacheProvider);
    await cache.setBool(_kSwitchKey, true);
    final user = _ref.read(authControllerProvider).user;
    if (user != null && cache.getString(_kPlayerIdKey) == null) {
      await bindUser(user.id, user.role);
    }
    return allowed;
  }

  Future<void> turnOff() async {
    await init();
    await OneSignal.User.pushSubscription.optOut();
    await _ref.read(kvCacheProvider).setBool(_kSwitchKey, false);
  }

  bool get _isParent =>
      _ref.read(authControllerProvider).user?.isParent ?? false;

  /// The language notifications arrive in: the one the app is read in, not
  /// the phone's.
  Future<void> setLanguage({required bool arabic}) async {
    await init();
    await OneSignal.User.setLanguage(arabic ? 'ar' : 'en');
  }

  /// Bind OneSignal external user id to [userId] and register device on backend.
  /// [role] is forwarded as an OneSignal tag and as a field in the device
  /// registration payload so the backend can target parent vs student devices.
  Future<void> bindUser(String userId, String role) async {
    try {
      AppLogger.I.i('OneSignal.bindUser: login($userId) role=$role');
      OneSignal.login(userId);
      // Tag the device role so push campaigns can target role segments.
      OneSignal.User.addTagWithKey('role', role);
      // Wait for player id to be assigned. OneSignal v5 exposes pushSubscription.id.
      String? playerId = OneSignal.User.pushSubscription.id;
      if (playerId == null || playerId.isEmpty) {
        for (var i = 0; i < 5 && (playerId == null || playerId.isEmpty); i++) {
          await Future<void>.delayed(const Duration(milliseconds: 600));
          playerId = OneSignal.User.pushSubscription.id;
        }
      }
      if (playerId == null || playerId.isEmpty) {
        AppLogger.I.w(
          'OneSignal: no player_id after wait — likely simulator or '
          'permission not granted. Skipping backend register.',
        );
        return;
      }
      AppLogger.I.i(
        'OneSignal player_id=$playerId — registering with backend (role=$role)',
      );
      final cache = _ref.read(kvCacheProvider);
      await cache.setString(_kPlayerIdKey, playerId);

      final pkg = await PackageInfo.fromPlatform();
      final di = DeviceInfoPlugin();
      String? model;
      String? osVer;
      if (Platform.isAndroid) {
        final a = await di.androidInfo;
        model = a.model;
        osVer = 'Android ${a.version.release}';
      } else if (Platform.isIOS) {
        final i = await di.iosInfo;
        model = i.utsname.machine;
        osVer = 'iOS ${i.systemVersion}';
      }
      await _ref.read(studentRepositoryProvider).registerPushDevice(
            oneSignalPlayerId: playerId,
            platform: Platform.isIOS ? 'ios' : 'android',
            appVersion: '${pkg.version}+${pkg.buildNumber}',
            deviceModel: model,
            osVersion: osVer,
            role: role,
          );
      AppLogger.I.i('OneSignal device registered with backend ✓ (role=$role)');
    } catch (e, st) {
      AppLogger.I.w('OneSignal bind failed: $e\n$st');
    }
  }

  Future<void> unbind() async {
    try {
      final cache = _ref.read(kvCacheProvider);
      final playerId = cache.getString(_kPlayerIdKey);
      if (playerId != null) {
        await _ref
            .read(studentRepositoryProvider)
            .unregisterPushDevice(playerId);
      }
      await cache.remove(_kPlayerIdKey);
      await OneSignal.logout();
    } catch (e) {
      AppLogger.I.w('OneSignal unbind failed: $e');
    }
  }

  /// Local-only teardown, for after the account has been deleted.
  ///
  /// [unbind] calls `DELETE /devices/<id>` first, which cannot work here: the
  /// deletion has already revoked every token, so that call would 401. The
  /// server removes the account's device registrations as part of deleting it
  /// (docs/mobile/BACKEND_ACCOUNT_DELETION.md). All that is left on this side
  /// is to stop OneSignal treating the device as that user's.
  Future<void> clearLocal() async {
    try {
      await _ref.read(kvCacheProvider).remove(_kPlayerIdKey);
      await OneSignal.logout();
    } catch (e) {
      AppLogger.I.w('OneSignal local clear failed: $e');
    }
  }

  void _onForeground(OSNotification n) {
    // The list and the refresh below are the student's; a parent's list is
    // read from the website each time it is opened.
    if (_isParent) return;
    final data = n.additionalData == null
        ? null
        : Map<String, dynamic>.from(n.additionalData!);
    final item = NotificationItem(
      id: n.notificationId,
      title: n.title ?? '',
      body: n.body ?? '',
      createdAt: DateTime.now(),
      read: false,
      category: n.additionalData?['category']?.toString(),
      deepLink: n.additionalData?['deep_link']?.toString() ?? n.launchUrl,
      data: data,
    );
    _ref.read(notificationsControllerProvider.notifier).prepend(item);
    _ref.read(appDataSyncProvider).onRealtimeNotification(payload: data);
  }

  void _onTap(OSNotification n) {
    final data = n.additionalData == null
        ? null
        : Map<String, dynamic>.from(n.additionalData!);
    // Opened by NoticeGate once someone is signed in and past the launch
    // page: a tap that starts the app comes before there is a page to open on.
    if (_isParent) {
      _ref.read(tappedNoticeProvider.notifier).state = NoticeTap(
        studentId: data?['student_id']?.toString(),
        workId: data?['assignment_id']?.toString(),
      );
      return;
    }
    _ref.read(appDataSyncProvider).onRealtimeNotification(payload: data);
    _ref.read(tappedNoticeProvider.notifier).state =
        NoticeTap(route: _routeFor(n));
  }

  String? _routeFor(OSNotification n) {
    final deepLink = n.additionalData?['deep_link']?.toString();
    if (deepLink != null && deepLink.startsWith('/')) return deepLink;
    final category = n.additionalData?['category']?.toString();
    final id = n.additionalData?['id']?.toString();
    switch (category) {
      case 'announcement':
        return '/announcements';
      case 'assignment_due':
        return id == null ? '/assignments' : '/assignments/$id';
      case 'quiz_due':
        return id == null ? '/quizzes' : '/assignments/$id';
      case 'grade_posted':
        return id == null ? '/assignments' : '/assignments/$id';
      case 'enrollment_update':
        return '/subjects';
      default:
        return '/notifications';
    }
  }
}

/// What a tapped notification opens: a page of the student's app, or for a
/// parent the child it is about and the piece of work, if it is about one.
class NoticeTap {
  const NoticeTap({this.route, this.studentId, this.workId});
  final String? route;
  final String? studentId;
  final String? workId;
}

/// The notification that was tapped and not opened yet.
final tappedNoticeProvider = StateProvider<NoticeTap?>((ref) => null);

/// [asked] is "never", or when "Ask me later" was last said.
bool mayAskAgain(String? asked, DateTime now) {
  if (asked == 'never') return false;
  final when = DateTime.tryParse(asked ?? '');
  return when == null || now.difference(when) >= const Duration(days: 3);
}

/// Global navigator key, used by push routing.
final rootNavigatorKeyProvider =
    Provider<GlobalKey<NavigatorState>>((ref) => GlobalKey<NavigatorState>());

final pushServiceProvider = Provider<PushService>((ref) => PushService(ref));

/// Side-effect: when the user becomes authenticated, init/bind OneSignal;
/// when unauthenticated, tear down the local OneSignal session.
///
/// NOTE: the `DELETE /devices/<player_id>` call is NOT made here. This
/// listener fires *after* tokens are already cleared, so the request would
/// 401 and the device would stay registered. `AuthController.logout()` calls
/// [PushService.unbind] first, while the token is still valid — see
/// API_BRIEF §4. This branch is only the safety net for a forced logout
/// (session revoked / account blocked), where the token is dead anyway.
final pushBootstrapProvider = Provider<void>((ref) {
  ref.listen<AuthState>(authControllerProvider, (prev, next) async {
    final svc = ref.read(pushServiceProvider);
    if (next.status == AuthStatus.authenticated && next.user != null) {
      await svc.init();
      await svc.bindUser(next.user!.id, next.user!.role);
    } else if (next.status == AuthStatus.unauthenticated) {
      // No-op when logout() already unbound; clears local state otherwise.
      await svc.unbind();
    }
  });
});
