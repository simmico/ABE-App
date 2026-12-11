import 'dart:async';

import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart' show visibleForTesting;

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

typedef FcmTokenSaver = Future<FirebaseWriteResult> Function({
  required String uid,
  required String fcmToken,
  bool? bookingRemindersEnabled,
});

/// Lean Firebase Cloud Messaging (FCM) helper for booking confirmations,
/// cancellation alerts, and 24-hour / 2-hour appointment reminders.
///
/// Safely no-ops when Firebase is not initialised (such as in `flutter test`)
/// or when notification permission is denied.
class PushNotificationService {
  PushNotificationService._({
    this._isReady,
    this._requestPermissionAndConfigure,
    this._getToken,
    this._onTokenRefresh,
    this._onForegroundMessage,
    this._saveToken,
  });

  static final PushNotificationService instance = PushNotificationService._();

  @visibleForTesting
  factory PushNotificationService.forTesting({
    bool Function()? isReady,
    Future<bool> Function()? requestPermissionAndConfigure,
    Future<String?> Function()? getToken,
    Stream<String> Function()? onTokenRefresh,
    Stream<RemoteMessage> Function()? onForegroundMessage,
    FcmTokenSaver? saveToken,
  }) {
    return PushNotificationService._(
      isReady: isReady ?? () => true,
      requestPermissionAndConfigure:
          requestPermissionAndConfigure ?? () async => true,
      getToken: getToken,
      onTokenRefresh: onTokenRefresh,
      onForegroundMessage: onForegroundMessage,
      saveToken: saveToken,
    );
  }

  final bool Function()? _isReady;
  final Future<bool> Function()? _requestPermissionAndConfigure;
  final Future<String?> Function()? _getToken;
  final Stream<String> Function()? _onTokenRefresh;
  final Stream<RemoteMessage> Function()? _onForegroundMessage;
  final FcmTokenSaver? _saveToken;

  StreamSubscription<String>? _tokenRefreshSub;
  StreamSubscription<RemoteMessage>? _foregroundSub;
  String? _activeUid;

  bool get _ready => _isReady?.call() ?? FirebaseBackendService.instance.isReady;

  Future<FirebaseWriteResult> _persistToken({
    required String uid,
    required String fcmToken,
    bool? bookingRemindersEnabled,
  }) {
    final saver = _saveToken ?? FirebaseBackendService.instance.saveFcmToken;
    return saver(
      uid: uid,
      fcmToken: fcmToken,
      bookingRemindersEnabled: bookingRemindersEnabled,
    );
  }

  /// Requests permission, fetches the device FCM token, and persists it to
  /// `users/{uid}` when [bookingRemindersEnabled] is true. Clears the token if false.
  Future<String?> syncTokenForUser({
    required String uid,
    required bool bookingRemindersEnabled,
    void Function(ForegroundPushNotice notice)? onForegroundNotice,
  }) async {
    final cleanUid = uid.trim();
    if (!_ready || cleanUid.isEmpty) {
      return null;
    }

    if (!bookingRemindersEnabled) {
      _activeUid = null;
      await _tokenRefreshSub?.cancel();
      _tokenRefreshSub = null;
      await _persistToken(
        uid: cleanUid,
        fcmToken: '',
        bookingRemindersEnabled: false,
      );
      return null;
    }

    _activeUid = cleanUid;

    try {
      final authorised = await (_requestPermissionAndConfigure?.call() ??
          _requestMessagingPermission());
      if (!authorised) return null;

      final refreshStream = _onTokenRefresh?.call() ??
          // firebase_messaging 17.1.0 marks onTokenRefresh deprecated in favour
          // of FID registration, but Cloud Functions messaging.send({token})
          // requires the device FCM registration token.
          // ignore: deprecated_member_use
          FirebaseMessaging.instance.onTokenRefresh;

      _tokenRefreshSub ??= refreshStream.listen((newToken) {
        final targetUid = _activeUid;
        final trimmed = newToken.trim();
        if (targetUid != null && trimmed.isNotEmpty) {
          _persistToken(
            uid: targetUid,
            fcmToken: trimmed,
            bookingRemindersEnabled: true,
          );
        }
      });

      final rawToken = await (_getToken?.call() ??
          // ignore: deprecated_member_use
          FirebaseMessaging.instance.getToken());
      final cleanToken = rawToken?.trim();
      if (cleanToken != null && cleanToken.isNotEmpty) {
        await _persistToken(
          uid: cleanUid,
          fcmToken: cleanToken,
          bookingRemindersEnabled: true,
        );
      }

      if (onForegroundNotice != null) {
        await _foregroundSub?.cancel();
        final foregroundStream =
            _onForegroundMessage?.call() ?? FirebaseMessaging.onMessage;
        _foregroundSub = foregroundStream.listen((message) {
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

      return (cleanToken != null && cleanToken.isNotEmpty) ? cleanToken : null;
    } catch (_) {
      // Non-fatal on unsupported platforms or when web VAPID key is not yet set.
      return null;
    }
  }

  static Future<bool> _requestMessagingPermission() async {
    final messaging = FirebaseMessaging.instance;
    final settings = await messaging.requestPermission(
      alert: true,
      badge: true,
      sound: true,
    );
    final authorised =
        settings.authorizationStatus == AuthorizationStatus.authorized ||
            settings.authorizationStatus == AuthorizationStatus.provisional;
    if (!authorised) return false;

    await messaging.setForegroundNotificationPresentationOptions(
      alert: true,
      badge: true,
      sound: true,
    );
    return true;
  }

  /// Clears the stored FCM token on sign-out so signed-out devices stop receiving alerts.
  Future<void> clearTokenForUser(String? uid) async {
    _activeUid = null;
    await _tokenRefreshSub?.cancel();
    _tokenRefreshSub = null;
    await _foregroundSub?.cancel();
    _foregroundSub = null;
    if (uid == null || uid.trim().isEmpty) return;
    await _persistToken(
      uid: uid.trim(),
      fcmToken: '',
    );
  }
}
