import 'dart:async';

import 'package:abe_app/core/config/app_check_and_remote_config_service.dart';
import 'package:abe_app/core/config/app_environment.dart';
import 'package:abe_app/core/config/feature_flags.dart';
import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/core/uac/uac_permission_matrix.dart';
import 'package:abe_app/features/auth/presentation/screens/welcome_auth_screen.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('SSO Feature Flags & Remote Config', () {
    test('appleSso defaults to false and syncs via Remote Config override', () {
      final flags = FeatureFlagsService();
      expect(flags.isEnabled(FeatureFlagsService.appleSso), isFalse);
      expect(AbeRemoteConfigKeys.defaults[AbeRemoteConfigKeys.appleSso], isFalse);

      final env = AbeEnvironmentConfig.fromDartDefines(envOverride: 'dev');
      final service = AppCheckAndRemoteConfigService(
        environment: env,
        featureFlags: flags,
      );

      final defaultStatus = service.bootstrap();
      expect(defaultStatus.syncedFlags[FeatureFlagsService.appleSso], isFalse);
      expect(flags.isEnabled(FeatureFlagsService.appleSso), isFalse);

      final enabledStatus = service.bootstrap(
        remoteOverrides: const <String, Object?>{
          AbeRemoteConfigKeys.appleSso: true,
        },
      );
      expect(enabledStatus.syncedFlags[FeatureFlagsService.appleSso], isTrue);
      expect(flags.isEnabled(FeatureFlagsService.appleSso), isTrue);

      flags.setFlag(FeatureFlagsService.appleSso, enabled: false);
      expect(flags.isEnabled(FeatureFlagsService.appleSso), isFalse);
    });
  });

  group('FirebaseBackendService SSO & Error Mapping', () {
    test('signInWithApple returns disabled message by default when flag is off',
        () async {
      final result = await FirebaseBackendService.instance.signInWithApple(
        roleCode: 'client',
      );
      expect(result.success, isFalse);
      expect(result.errorMessage, 'Sign in with Apple is not enabled yet.');
    });

    test('offline fallback returns deterministic demo user when auth is null',
        () async {
      final googleResult =
          await FirebaseBackendService.instance.signInWithGoogle(
        roleCode: 'client',
      );
      expect(googleResult.success, isTrue);
      expect(googleResult.uid, 'demo_local_user');
      expect(googleResult.displayName, 'Glossit Member');
      expect(googleResult.email, 'member@glossit.co.za');
      expect(googleResult.isNewUser, isFalse);

      final appleResult = await FirebaseBackendService.instance.signInWithApple(
        roleCode: 'client',
        enabled: true,
      );
      expect(appleResult.success, isTrue);
      expect(appleResult.uid, 'demo_local_user');
      expect(appleResult.isNewUser, isFalse);
    });

    test(
        'signInWithGoogle and signInWithApple construct expected providers and map exceptions',
        () async {
      AuthProvider? capturedGoogleProvider;
      final googleFail = await FirebaseBackendService.instance.signInWithGoogle(
        roleCode: 'tech',
        providerExecutorOverride: (provider) async {
          capturedGoogleProvider = provider;
          throw FirebaseAuthException(
            code: 'account-exists-with-different-credential',
          );
        },
      );
      expect(capturedGoogleProvider, isA<GoogleAuthProvider>());
      expect(googleFail.success, isFalse);
      expect(
        googleFail.errorMessage,
        contains('different sign-in method'),
      );

      AuthProvider? capturedAppleProvider;
      final applePopupClosed =
          await FirebaseBackendService.instance.signInWithApple(
        roleCode: 'client',
        enabled: true,
        providerExecutorOverride: (provider) async {
          capturedAppleProvider = provider;
          throw FirebaseAuthException(code: 'popup-closed-by-user');
        },
      );
      expect(capturedAppleProvider, isA<AppleAuthProvider>());
      expect(applePopupClosed.success, isFalse);
      expect(applePopupClosed.errorMessage, contains('cancelled'));

      final genericFail =
          await FirebaseBackendService.instance.signInWithGoogle(
        roleCode: 'client',
        providerExecutorOverride: (_) async {
          throw StateError('Unexpected transport error');
        },
      );
      expect(genericFail.success, isFalse);
      expect(
        genericFail.errorMessage,
        'Could not sign in with Google right now. Please try again.',
      );
    });

    test('friendlyAuthError maps all SSO codes in UK/SA English without em-dashes',
        () {
      const codes = <String>[
        'account-exists-with-different-credential',
        'popup-closed-by-user',
        'cancelled-popup-request',
        'popup-blocked',
        'operation-not-allowed',
        'unauthorized-domain',
        'network-request-failed',
        'web-context-cancelled',
        'user-cancelled',
      ];

      for (final code in codes) {
        final msg = FirebaseBackendService.friendlyAuthError(code);
        expect(msg, isNotEmpty);
        expect(msg.contains('\u2014'), isFalse);
        expect(msg.contains('Authentication failed ($code)'), isFalse);
      }

      expect(
        FirebaseBackendService.friendlyAuthError('unauthorized-domain'),
        contains('authorised'),
      );
      expect(
        FirebaseBackendService.friendlyAuthError('popup-closed-by-user'),
        contains('cancelled'),
      );
      expect(
        FirebaseBackendService.friendlyAuthError('popup-blocked'),
        contains('pop-ups'),
      );
    });
  });

  group('WelcomeAuthScreen SSO Widget Tests', () {
    testWidgets(
        'shows Google SSO button and hides Apple SSO button by default',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: WelcomeAuthScreen(
            onBrowseFeedDirectly: () {},
            onAuthenticated: ({
              required fullName,
              required email,
              required isNewRegistration,
              required selectedRole,
            }) {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth_google_sso_button')), findsOneWidget);
      expect(find.text('Continue with Google'), findsOneWidget);
      expect(find.text('or continue with'), findsOneWidget);
      expect(find.byKey(const Key('auth_apple_sso_button')), findsNothing);
      expect(find.text('Continue with Apple'), findsNothing);
    });

    testWidgets(
        'Google SSO enforces in-flight lock, handles returning and new users, and sanitises errors',
        (WidgetTester tester) async {
      Completer<FirebaseAuthResult>? pendingGoogle;
      String? capturedName;
      String? capturedEmail;
      bool? capturedIsNew;
      AbeUacGroupId? capturedRole;
      String? passedRoleCode;

      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: WelcomeAuthScreen(
            onBrowseFeedDirectly: () {},
            onAuthenticated: ({
              required fullName,
              required email,
              required isNewRegistration,
              required selectedRole,
            }) {
              capturedName = fullName;
              capturedEmail = email;
              capturedIsNew = isNewRegistration;
              capturedRole = selectedRole;
            },
            googleSignInOverride: ({required roleCode}) {
              passedRoleCode = roleCode;
              pendingGoogle = Completer<FirebaseAuthResult>();
              return pendingGoogle!.future;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Select Tech role before tapping Google SSO.
      await tester.tap(find.byKey(const Key('auth_role_tech')));
      await tester.pumpAndSettle();

      final googleBtn = find.byKey(const Key('auth_google_sso_button'));
      await tester.ensureVisible(googleBtn);
      await tester.tap(googleBtn);
      await tester.pump();

      expect(pendingGoogle, isNotNull);
      expect(passedRoleCode, 'tech');

      // Tapping again while in-flight must not start a second request.
      final firstCompleter = pendingGoogle;
      await tester.tap(googleBtn, warnIfMissed: false);
      await tester.pump();
      expect(identical(pendingGoogle, firstCompleter), isTrue);

      // Complete with raw technical error -> sanitised error displayed.
      pendingGoogle!.complete(
        const FirebaseAuthResult(
          success: false,
          errorMessage:
              'FirebaseAuthException: [firebase_auth/popup-closed-by-user] Sign-in was cancelled before completion. (popup-closed-by-user)',
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth_status_message')), findsOneWidget);
      expect(find.textContaining('FirebaseAuthException'), findsNothing);
      expect(find.textContaining('firebase_auth'), findsNothing);
      expect(find.textContaining('cancelled'), findsOneWidget);
      expect(capturedName, isNull);

      // Retry -> returning user (isNewUser: false).
      await tester.ensureVisible(googleBtn);
      await tester.tap(googleBtn);
      await tester.pump();
      pendingGoogle!.complete(
        const FirebaseAuthResult(
          success: true,
          uid: 'google_uid_1',
          displayName: 'Nadia Jacobs',
          email: 'nadia@glossit.co.za',
          isNewUser: false,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth_status_message')), findsNothing);
      expect(capturedName, 'Nadia Jacobs');
      expect(capturedEmail, 'nadia@glossit.co.za');
      expect(capturedIsNew, isFalse);
      expect(capturedRole, AbeUacGroupId.tech);

      // Trigger again -> new user (isNewUser: true).
      await tester.ensureVisible(googleBtn);
      await tester.tap(googleBtn);
      await tester.pump();
      pendingGoogle!.complete(
        const FirebaseAuthResult(
          success: true,
          uid: 'google_uid_2',
          displayName: 'Zanele Ndlovu',
          email: 'zanele@glossit.co.za',
          isNewUser: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(capturedName, 'Zanele Ndlovu');
      expect(capturedEmail, 'zanele@glossit.co.za');
      expect(capturedIsNew, isTrue);
    });

    testWidgets(
        'Apple SSO button renders when enabled and handles success and error states',
        (WidgetTester tester) async {
      var shouldFail = true;
      String? capturedName;
      String? capturedEmail;
      bool? capturedIsNew;

      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: WelcomeAuthScreen(
            enableAppleSso: true,
            onBrowseFeedDirectly: () {},
            onAuthenticated: ({
              required fullName,
              required email,
              required isNewRegistration,
              required selectedRole,
            }) {
              capturedName = fullName;
              capturedEmail = email;
              capturedIsNew = isNewRegistration;
            },
            appleSignInOverride: ({required roleCode}) async {
              if (shouldFail) {
                return const FirebaseAuthResult(
                  success: false,
                  errorMessage:
                      'FirebaseAuthException: [firebase_auth/operation-not-allowed] This sign-in method is not enabled yet. (operation-not-allowed)',
                );
              }
              return const FirebaseAuthResult(
                success: true,
                uid: 'apple_uid_1',
                displayName: 'Thandi Mokoena',
                email: 'thandi@glossit.co.za',
                isNewUser: true,
              );
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      final appleBtn = find.byKey(const Key('auth_apple_sso_button'));
      expect(appleBtn, findsOneWidget);
      expect(find.text('Continue with Apple'), findsOneWidget);

      await tester.ensureVisible(appleBtn);
      await tester.tap(appleBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth_status_message')), findsOneWidget);
      expect(find.textContaining('FirebaseAuthException'), findsNothing);
      expect(
        find.textContaining('not enabled yet'),
        findsOneWidget,
      );
      expect(capturedName, isNull);

      shouldFail = false;
      await tester.ensureVisible(appleBtn);
      await tester.tap(appleBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('auth_status_message')), findsNothing);
      expect(capturedName, 'Thandi Mokoena');
      expect(capturedEmail, 'thandi@glossit.co.za');
      expect(capturedIsNew, isTrue);
    });
  });
}
