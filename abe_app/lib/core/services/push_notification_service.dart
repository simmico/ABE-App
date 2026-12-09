import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';

import 'firebase_backend_service.dart';

/// Foreground push payload surfaced as an in-app notice.
class ForegroundPushNotice {
  const ForegroundPushNotice({
    required this.title,
    required this.body,
  });

  final String title;
  final String body;
}

/// Lean Firebase Cloud Messaging (FCM) helper for booking confirmations,
/// cancellation alerts, and 24-hour / 2-hour appointment reminders.
///
/// Safely no-ops when Firebase is not initialised (such as in `flutter test`)
/// or when notification permission is denied.
class PushNotificationService {
  PushNotificationService._();

  static final PushNotificationService instance = PushNotificationService._();

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  String? _activeUid;

  /// Requests permission, fetches the device FCM token, and persists it to
  /// `users/{uid}` when [bookingRemindersEnabled] is true. Clears the token if false.
  Future<String?> syncTokenForUser({
    required String uid,
    required bool bookingRemindersEnabled,
    void Function(ForegroundPushNotice notice)? onForegroundNotice,
  }) async {
    if (!FirebaseBackendService.instance.isReady || uid.trim().isEmpty) {
      return null;
    }
    _activeUid = uid;

    if (!bookingRemindersEnabled) {
      await FirebaseBackendService.instance.saveFcmToken(
        uid: uid,
        fcmToken: '',
        bookingRemindersEnabled: false,
      );
      return null;
    }

    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      final authorised =
          settings.authorizationStatus == AuthorizationStatus.authorized ||
              settings.authorizationStatus == AuthorizationStatus.provisional;
      if (!authorised) return null;

      await messaging.setForegroundNotificationPresentationOptions(
        alert: true,
        badge: true,
        sound: true,
      );

      _tokenRefreshSub ??= messaging.onRegistered.listen((newToken) {
        final targetUid = _activeUid;
        if (targetUid != null && newToken.trim().isNotEmpty) {
          FirebaseBackendService.instance.saveFcmToken(
            uid: targetUid,
            fcmToken: newToken,
            bookingRemindersEnabled: true,
          );
        }
      });

      await messaging.register();

      if (onForegroundNotice != null) {
        await _foregroundSub?.cancel();
        _foregroundSub = FirebaseMessaging.onMessage.listen((message) {
          final title = message.notification?.title?.trim();
          final body = message.notification?.body?.trim();
          if ((title != null && title.isNotEmpty) ||
              (body != null && body.isNotEmpty)) {
            onForegroundNotice(
              ForegroundPushNotice(
                title: title ?? 'Booking Update',
                body: body ?? '',
              ),
            );
          }
        });
      }

      return null;
    } catch (_) {
      // Non-fatal on unsupported platforms or when web VAPID key is not yet set.
      return null;
    }
  }

  /// Clears the stored FCM token on sign-out so signed-out devices stop receiving alerts.
  Future<void> clearTokenForUser(String? uid) async {
    _activeUid = null;
    if (uid == null || uid.trim().isEmpty) return;
    await FirebaseBackendService.instance.saveFcmToken(
      uid: uid,
      fcmToken: '',
    );
  }
}
