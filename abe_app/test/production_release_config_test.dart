import 'dart:io';

import 'package:abe_app/core/config/app_check_and_remote_config_service.dart';
import 'package:abe_app/core/config/app_environment.dart';
import 'package:abe_app/core/config/feature_flags.dart';
import 'package:abe_app/firebase_options.dart';
import 'package:abe_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Production Flavours, App Check & Remote Config (Item 18.1)', () {
    test('resolves dev, staging, and prod flavours with unified abe-beauty-sa-6cc5a project ID and App Check', () {
      final devConfig = AbeEnvironmentConfig.fromDartDefines(envOverride: 'dev');
      expect(devConfig.flavor, AbeBuildFlavor.dev);
      expect(devConfig.flavor.applicationId, 'co.za.abe.abe_app.dev');
      expect(devConfig.flavor.firebaseProjectId, 'abe-beauty-sa-6cc5a');
      expect(
        devConfig.functionsBaseUrl,
        'https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net',
      );
      expect(devConfig.appCheckEnabled, isFalse);

      final stagingConfig =
          AbeEnvironmentConfig.fromDartDefines(envOverride: 'staging');
      expect(stagingConfig.flavor, AbeBuildFlavor.staging);
      expect(stagingConfig.flavor.firebaseProjectId, 'abe-beauty-sa-6cc5a');
      expect(
        stagingConfig.functionsBaseUrl,
        'https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net',
      );
      expect(stagingConfig.appCheckEnabled, isTrue);
      expect(
        stagingConfig.appCheckAndroidProvider,
        AbeAppCheckAndroidProvider.playIntegrity,
      );

      final prodConfig = AbeEnvironmentConfig.fromDartDefines(
        envOverride: 'prod',
        peachEntityIdOverride: '8ac9a4ca_abe_prod_entity',
        reCaptchaSiteKeyOverride: '6Lc_abe_prod_site_key',
      );
      expect(prodConfig.isProduction, isTrue);
      expect(prodConfig.flavor.firebaseProjectId, 'abe-beauty-sa-6cc5a');
      expect(
        prodConfig.functionsBaseUrl,
        'https://africa-south1-abe-beauty-sa-6cc5a.cloudfunctions.net',
      );
      expect(prodConfig.appCheckEnabled, isTrue);
      expect(
        prodConfig.appCheckAndroidProvider,
        AbeAppCheckAndroidProvider.playIntegrity,
      );
      expect(
        prodConfig.appCheckAppleProvider,
        AbeAppCheckAppleProvider.appAttestWithDeviceCheckFallback,
      );
      expect(
        prodConfig.appCheckWebProvider,
        AbeAppCheckWebProvider.reCaptchaV3,
      );
    });

    test('blocks client-side secrets and requires live PEACH_ENTITY_ID and RECAPTCHA_V3_SITE_KEY in prod', () {
      expect(
        () => AbeEnvironmentConfig.fromDartDefines(
          envOverride: 'prod',
          peachEntityIdOverride: 'sk_live_forbidden_secret',
          reCaptchaSiteKeyOverride: '6Lc_site_key',
        ),
        throwsArgumentError,
      );

      expect(
        () => AbeEnvironmentConfig.fromDartDefines(
          envOverride: 'prod',
          peachEntityIdOverride: '8ac9a4ca_abe_prod_entity',
          peachWebhookSecretOverride: 'whsec_forbidden_server_secret',
          reCaptchaSiteKeyOverride: '6Lc_site_key',
        ),
        throwsArgumentError,
      );

      expect(
        () => AbeEnvironmentConfig.fromDartDefines(
          envOverride: 'prod',
          peachEntityIdOverride: '8ac7a4ca_abe_sandbox_entity',
          reCaptchaSiteKeyOverride: '6Lc_site_key',
        ),
        throwsStateError,
      );

      expect(
        () => AbeEnvironmentConfig.fromDartDefines(
          envOverride: 'prod',
          peachEntityIdOverride: '8ac9a4ca_abe_prod_entity',
          reCaptchaSiteKeyOverride: '',
        ),
        throwsStateError,
      );
    });

    test('FeatureFlagsService and AppCheckAndRemoteConfigService default to Peach-only launch flags and sync overrides', () {
      final prodConfig = AbeEnvironmentConfig.fromDartDefines(
        envOverride: 'prod',
        peachEntityIdOverride: '8ac9a4ca_abe_prod_entity',
        reCaptchaSiteKeyOverride: '6Lc_abe_prod_site_key',
      );
      final flags = FeatureFlagsService();
      expect(flags.isEnabled(FeatureFlagsService.payJustNowBnpl), isFalse);
      expect(flags.isEnabled(FeatureFlagsService.stockUpSupplyStore), isFalse);
      expect(flags.isEnabled(FeatureFlagsService.emptyChairSalonPartner), isTrue);
      expect(flags.isEnabled(FeatureFlagsService.closedLoopWallet), isTrue);

      final bootstrapper = AppCheckAndRemoteConfigService(
        environment: prodConfig,
        featureFlags: flags,
      );

      final status = bootstrapper.bootstrap(
        remoteOverrides: const <String, Object?>{
          AbeRemoteConfigKeys.softLaunchCities: 'CPT, JHB, DBN',
        },
      );

      expect(status.appCheckActive, isTrue);
      expect(status.tokenAutoRefreshEnabled, isTrue);
      expect(flags.isEnabled(FeatureFlagsService.payJustNowBnpl), isFalse);
      expect(flags.isEnabled(FeatureFlagsService.stockUpSupplyStore), isFalse);
      expect(flags.isEnabled(FeatureFlagsService.emptyChairSalonPartner), isTrue);
      expect(flags.isEnabled(FeatureFlagsService.closedLoopWallet), isTrue);
      expect(status.activeCities, const <String>['CPT', 'JHB']);
    });

    test('exposes explicit iOS FirebaseOptions targeting abe-beauty-sa-6cc5a', () {
      expect(DefaultFirebaseOptions.ios.projectId, 'abe-beauty-sa-6cc5a');
      expect(
        DefaultFirebaseOptions.ios.storageBucket,
        'abe-beauty-sa-6cc5a.firebasestorage.app',
      );
      expect(DefaultFirebaseOptions.ios.iosBundleId, 'co.za.abe.abe_app');
      expect(DefaultFirebaseOptions.web.projectId, 'abe-beauty-sa-6cc5a');
      expect(DefaultFirebaseOptions.android.projectId, 'abe-beauty-sa-6cc5a');
    });

    test('verifies release manifests, Gradle flavours, iOS plist, web manifest, and Firebase configs exist without debug placeholders or em-dashes', () {
      final requiredPaths = <String>[
        'android/app/build.gradle.kts',
        'android/key.properties.example',
        'android/app/src/main/res/drawable/launch_background.xml',
        'android/app/src/main/res/mipmap-anydpi-v26/ic_launcher.xml',
        'ios/Runner/Info.plist',
        'ios/ExportOptions.plist',
        'web/index.html',
        'web/manifest.json',
        '.env.example',
        '../firebase.json',
        '../firestore.indexes.json',
        '../storage.rules',
      ];

      for (final relPath in requiredPaths) {
        final file = File(relPath);
        expect(file.existsSync(), isTrue, reason: 'Missing config: $relPath');
        final content = file.readAsStringSync();
        expect(
          content.contains('\u2014'),
          isFalse,
          reason: 'Found forbidden em-dash in $relPath',
        );
      }

      final webManifest = File('web/manifest.json').readAsStringSync();
      expect(webManifest.contains('Glossit'), isTrue);
      expect(webManifest.contains('#FAF6F5'), isTrue);
      expect(webManifest.contains('#F5E6E8'), isTrue);
      expect(webManifest.contains('#0175C2'), isFalse);

      final infoPlist = File('ios/Runner/Info.plist').readAsStringSync();
      expect(infoPlist.contains('NSCameraUsageDescription'), isTrue);
      expect(infoPlist.contains('NSFaceIDUsageDescription'), isTrue);
    });

    test('ALLOW_DEV_SWITCHER defaults strictly to false and is rejected in prod', () {
      final devDefault = AbeEnvironmentConfig.fromDartDefines(envOverride: 'dev');
      final stagingDefault =
          AbeEnvironmentConfig.fromDartDefines(envOverride: 'staging');
      final prodDefault = AbeEnvironmentConfig.fromDartDefines(
        envOverride: 'prod',
        peachEntityIdOverride: '8ac9a4ca_abe_prod_entity',
        reCaptchaSiteKeyOverride: '6Lc_abe_prod_site_key',
      );

      expect(devDefault.allowDevSwitcher, isFalse);
      expect(devDefault.isDevSwitcherAllowed, isFalse);
      expect(stagingDefault.allowDevSwitcher, isFalse);
      expect(stagingDefault.isDevSwitcherAllowed, isFalse);
      expect(prodDefault.allowDevSwitcher, isFalse);
      expect(prodDefault.isDevSwitcherAllowed, isFalse);

      final devExplicit = AbeEnvironmentConfig.fromDartDefines(
        envOverride: 'dev',
        allowDevSwitcherOverride: true,
      );
      expect(devExplicit.allowDevSwitcher, isTrue);
      expect(devExplicit.isDevSwitcherAllowed, isTrue);

      expect(
        () => AbeEnvironmentConfig.fromDartDefines(
          envOverride: 'prod',
          peachEntityIdOverride: '8ac9a4ca_abe_prod_entity',
          reCaptchaSiteKeyOverride: '6Lc_abe_prod_site_key',
          allowDevSwitcherOverride: true,
        ),
        throwsStateError,
      );
    });

    testWidgets(
        'AbeApp enforces WelcomeAuthScreen login gate and hides dev switcher by default and strictly in prod',
        (WidgetTester tester) async {
      await tester.pumpWidget(const AbeApp());
      await tester.pumpAndSettle();
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.byKey(const Key('auth_browse_feed_button')), findsNothing);
      expect(find.byKey(const Key('dev_switch_view_button')), findsNothing);

      final prodConfig = AbeEnvironmentConfig.fromDartDefines(
        envOverride: 'prod',
        peachEntityIdOverride: '8ac9a4ca_abe_prod_entity',
        reCaptchaSiteKeyOverride: '6Lc_abe_prod_site_key',
      );
      await tester.pumpWidget(
        AbeApp(
          envConfigOverride: prodConfig,
          allowDevSwitcher: true,
          bypassAuthForTesting: true,
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('Create Account'), findsOneWidget);
      expect(find.byKey(const Key('auth_browse_feed_button')), findsNothing);
      expect(find.byKey(const Key('dev_switch_view_button')), findsNothing);
    });
  });
}
