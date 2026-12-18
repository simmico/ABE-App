import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform, kIsWeb;

import '../../core/utils/input_sanitiser.dart';

/// Build flavours for Glossit (unified Firebase project `abe-beauty-sa-6cc5a`).
enum AbeBuildFlavor {
  dev('dev', 'co.za.abe.abe_app.dev', 'abe-beauty-sa-6cc5a', 'Glossit Dev'),
  staging(
    'staging',
    'co.za.abe.abe_app.staging',
    'abe-beauty-sa-6cc5a',
    'Glossit Staging',
  ),
  prod(
    'prod',
    'co.za.abe.abe_app',
    'abe-beauty-sa-6cc5a',
    'Glossit',
  );

  const AbeBuildFlavor(
    this.code,
    this.applicationId,
    this.firebaseProjectId,
    this.displayName,
  );

  final String code;
  final String applicationId;
  final String firebaseProjectId;
  final String displayName;

  static AbeBuildFlavor fromCode(String rawCode) {
    final normalised =
        InputSanitiser.sanitiseText(rawCode, maxLength: 32).toLowerCase();
    for (final flavor in AbeBuildFlavor.values) {
      if (flavor.code == normalised) return flavor;
    }
    if (normalised == 'production') return AbeBuildFlavor.prod;
    throw ArgumentError.value(
      rawCode,
      'ABE_ENV',
      'Unsupported build flavour. Expected dev, staging, or prod.',
    );
  }
}

/// App Check attestation provider configuration per platform.
enum AbeAppCheckAndroidProvider {
  debug,
  playIntegrity,
}

enum AbeAppCheckAppleProvider {
  debug,
  appAttestWithDeviceCheckFallback,
}

enum AbeAppCheckWebProvider {
  debug,
  reCaptchaV3,
}

/// Compile-time and runtime environment configuration for iOS, Android, and Web.
class AbeEnvironmentConfig {
  AbeEnvironmentConfig({
    required this.flavor,
    required String peachEntityId,
    required String functionsBaseUrl,
    required String reCaptchaV3SiteKey,
    required this.appCheckEnabled,
    required this.appCheckAndroidProvider,
    required this.appCheckAppleProvider,
    required this.appCheckWebProvider,
    required this.remoteConfigMinimumFetchInterval,
    this.useFirebaseEmulators = false,
    this.allowDevSwitcher = false,
  }) : peachEntityId =
            InputSanitiser.sanitiseText(peachEntityId, maxLength: 128),
        functionsBaseUrl =
            InputSanitiser.sanitiseText(functionsBaseUrl, maxLength: 240),
        reCaptchaV3SiteKey =
            InputSanitiser.sanitiseText(reCaptchaV3SiteKey, maxLength: 160) {
    _rejectForbiddenClientSecret(this.peachEntityId, field: 'PEACH_ENTITY_ID');
    if (!this.functionsBaseUrl.startsWith('https://')) {
      throw ArgumentError('functionsBaseUrl must use HTTPS.');
    }
    if (flavor == AbeBuildFlavor.prod) {
      if (allowDevSwitcher) {
        throw StateError(
          'ALLOW_DEV_SWITCHER is prohibited in production builds.',
        );
      }
      if (useFirebaseEmulators) {
        throw StateError(
          'Firebase Emulators are prohibited in production builds.',
        );
      }
      if (!appCheckEnabled) {
        throw StateError(
          'Production builds must enable Firebase App Check attestation.',
        );
      }
      if (appCheckAndroidProvider == AbeAppCheckAndroidProvider.debug ||
          appCheckAppleProvider == AbeAppCheckAppleProvider.debug ||
          appCheckWebProvider == AbeAppCheckWebProvider.debug) {
        throw StateError(
          'Debug App Check providers are prohibited in production builds.',
        );
      }
      final lowerEntity = this.peachEntityId.toLowerCase();
      if (this.peachEntityId.isEmpty ||
          lowerEntity.contains('sandbox') ||
          lowerEntity.contains('replace_with')) {
        throw StateError(
          'Production builds require a live PEACH_ENTITY_ID via --dart-define.',
        );
      }
      if (this.reCaptchaV3SiteKey.isEmpty) {
        throw StateError(
          'Production builds require RECAPTCHA_V3_SITE_KEY for Web App Check.',
        );
      }
    }
  }

  static void _rejectForbiddenClientSecret(
    String value, {
    required String field,
  }) {
    final lower = value.toLowerCase();
    if (value.startsWith('sk_') ||
        value.startsWith('whsec_') ||
        lower.contains('webhook_secret') ||
        lower.contains('access_token') ||
        lower.contains('payout_api_key') ||
        lower.contains('secret')) {
      throw ArgumentError(
        'Security Violation: Server payment secrets ($field / sk_*) are forbidden in Flutter client builds.',
      );
    }
  }

  /// Resolves configuration from `--dart-define` values cleanly without secret leakage.
  factory AbeEnvironmentConfig.fromDartDefines({
    String? envOverride,
    String? peachEntityIdOverride,
    String? reCaptchaSiteKeyOverride,
    String? peachWebhookSecretOverride,
    String? peachAccessTokenOverride,
    String? paystackSecretOverride,
    bool? useFirebaseEmulatorsOverride,
    bool? allowDevSwitcherOverride,
  }) {
    const rawAbeEnv = String.fromEnvironment('ABE_ENV', defaultValue: '');
    const rawAppEnv = String.fromEnvironment('APP_ENV', defaultValue: '');
    final rawEnv = rawAbeEnv.isNotEmpty
        ? rawAbeEnv
        : (rawAppEnv.isNotEmpty ? rawAppEnv : 'dev');
    const rawUseEmulators = bool.fromEnvironment(
      'USE_FIREBASE_EMULATORS',
      defaultValue: false,
    );
    const rawAllowDevSwitcher = bool.fromEnvironment(
      'ALLOW_DEV_SWITCHER',
      defaultValue: false,
    );
    const rawPeach = String.fromEnvironment(
      'PEACH_ENTITY_ID',
      defaultValue: '8ac7a4ca_abe_sandbox_entity',
    );
    const rawReCaptcha = String.fromEnvironment(
      'RECAPTCHA_V3_SITE_KEY',
      defaultValue: '',
    );
    const rawForbiddenPaystackSecret = String.fromEnvironment(
      'PAYSTACK_SECRET_KEY',
      defaultValue: '',
    );
    const rawForbiddenPeachAccess = String.fromEnvironment(
      'PEACH_ACCESS_TOKEN',
      defaultValue: '',
    );
    const rawForbiddenPeachWebhook = String.fromEnvironment(
      'PEACH_WEBHOOK_SECRET',
      defaultValue: '',
    );

    final forbiddenPaystack = paystackSecretOverride ?? rawForbiddenPaystackSecret;
    final forbiddenAccess = peachAccessTokenOverride ?? rawForbiddenPeachAccess;
    final forbiddenWebhook =
        peachWebhookSecretOverride ?? rawForbiddenPeachWebhook;
    if (forbiddenPaystack.isNotEmpty ||
        forbiddenAccess.isNotEmpty ||
        forbiddenWebhook.isNotEmpty) {
      throw ArgumentError(
        'Security Violation: Paystack secrets (sk_*) and Peach webhook/access secrets are forbidden in Flutter client builds.',
      );
    }

    final flavor = AbeBuildFlavor.fromCode(envOverride ?? rawEnv);
    const functionsUrl =
        'https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net';

    final isProd = flavor == AbeBuildFlavor.prod;
    final isDev = flavor == AbeBuildFlavor.dev;

    return AbeEnvironmentConfig(
      flavor: flavor,
      peachEntityId: peachEntityIdOverride ?? rawPeach,
      functionsBaseUrl: functionsUrl,
      reCaptchaV3SiteKey: reCaptchaSiteKeyOverride ?? rawReCaptcha,
      appCheckEnabled: !isDev,
      appCheckAndroidProvider: isDev
          ? AbeAppCheckAndroidProvider.debug
          : AbeAppCheckAndroidProvider.playIntegrity,
      appCheckAppleProvider: isDev
          ? AbeAppCheckAppleProvider.debug
          : AbeAppCheckAppleProvider.appAttestWithDeviceCheckFallback,
      appCheckWebProvider: isDev
          ? AbeAppCheckWebProvider.debug
          : AbeAppCheckWebProvider.reCaptchaV3,
      remoteConfigMinimumFetchInterval:
          isProd ? const Duration(hours: 12) : const Duration(minutes: 1),
      useFirebaseEmulators: useFirebaseEmulatorsOverride ?? rawUseEmulators,
      allowDevSwitcher: allowDevSwitcherOverride ?? rawAllowDevSwitcher,
    );
  }

  static const int authEmulatorPort = 9099;
  static const int firestoreEmulatorPort = 8080;
  static const int storageEmulatorPort = 9199;
  static const int functionsEmulatorPort = 5001;

  /// Resolves the local Firebase Emulator Suite host for the active platform.
  static String resolveEmulatorHost({
    bool? isWebOverride,
    TargetPlatform? platformOverride,
  }) {
    final isWeb = isWebOverride ?? kIsWeb;
    final platform = platformOverride ?? defaultTargetPlatform;
    if (!isWeb && platform == TargetPlatform.android) {
      return '10.0.2.2';
    }
    return 'localhost';
  }

  /// Validates a Firebase Storage download URL, permitting local emulator HTTP
  /// URLs only when [allowEmulatorUrls] is explicitly enabled.
  static bool isAllowedStorageUrl(
    String url, {
    bool allowEmulatorUrls = false,
  }) {
    if (url.startsWith('https://')) return true;
    if (!allowEmulatorUrls) return false;
    return url.startsWith('http://localhost:$storageEmulatorPort/') ||
        url.startsWith('http://10.0.2.2:$storageEmulatorPort/');
  }

  final AbeBuildFlavor flavor;
  final String peachEntityId;
  final String functionsBaseUrl;
  final String reCaptchaV3SiteKey;
  final bool appCheckEnabled;
  final AbeAppCheckAndroidProvider appCheckAndroidProvider;
  final AbeAppCheckAppleProvider appCheckAppleProvider;
  final AbeAppCheckWebProvider appCheckWebProvider;
  final Duration remoteConfigMinimumFetchInterval;
  final bool useFirebaseEmulators;
  final bool allowDevSwitcher;

  bool get isProduction => flavor == AbeBuildFlavor.prod;

  bool get isDevSwitcherAllowed => !isProduction && allowDevSwitcher;

  String get emulatorHost => resolveEmulatorHost();
}
