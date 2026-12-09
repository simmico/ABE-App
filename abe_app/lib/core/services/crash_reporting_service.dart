import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

import 'firebase_backend_service.dart';

/// Lean Firebase Crashlytics wrapper for Android and iOS crash reporting.
///
/// Automatically no-ops on Web (`kIsWeb`) and inside offline `flutter test`
/// runs where Firebase is not initialised.
class CrashReportingService {
  CrashReportingService._();

  static final CrashReportingService instance = CrashReportingService._();

  bool _enabled = false;

  bool get isEnabled => _enabled;

  /// Returns whether Crashlytics is supported in the current runtime.
  static bool isSupportedPlatform({
    required bool isWeb,
    required bool firebaseReady,
  }) {
    return !isWeb && firebaseReady;
  }

  /// Registers Flutter and platform uncaught error handlers with Crashlytics.
  Future<bool> initialise() async {
    if (!isSupportedPlatform(
      isWeb: kIsWeb,
      firebaseReady: FirebaseBackendService.instance.isReady,
    )) {
      _enabled = false;
      return false;
    }

    try {
      final crashlytics = FirebaseCrashlytics.instance;
      await crashlytics.setCrashlyticsCollectionEnabled(!kDebugMode);
      FlutterError.onError = crashlytics.recordFlutterFatalError;
      PlatformDispatcher.instance.onError = (error, stack) {
        crashlytics.recordError(error, stack, fatal: true);
        return true;
      };
      _enabled = true;
      return true;
    } catch (_) {
      _enabled = false;
      return false;
    }
  }

  /// Tags crash reports with the anonymous Firebase Auth UID (zero PII).
  Future<void> setUserIdentifier(String uid) async {
    if (!_enabled) return;
    try {
      await FirebaseCrashlytics.instance.setUserIdentifier(uid.trim());
    } catch (_) {
      // Non-fatal.
    }
  }

  /// Records a non-fatal error when Crashlytics is active.
  Future<void> recordNonFatalError(
    Object error,
    StackTrace stack, {
    String? reason,
  }) async {
    if (!_enabled) return;
    try {
      await FirebaseCrashlytics.instance.recordError(
        error,
        stack,
        reason: reason,
        fatal: false,
      );
    } catch (_) {
      // Non-fatal.
    }
  }
}
