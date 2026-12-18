import 'dart:async';

import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/core/uac/uac_permission_matrix.dart';
import 'package:abe_app/features/auth/presentation/screens/role_city_onboarding_screen.dart';
import 'package:abe_app/features/auth/presentation/screens/welcome_auth_screen.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Wave A Auth & Onboarding Tests', () {
    testWidgets(
      'WelcomeAuthScreen enforces tightened email regex, guards in-flight submission, clears status on tab switch, and sanitises errors',
      (WidgetTester tester) async {
        Completer<FirebaseAuthResult>? pendingAuth;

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
              submitAuthOverride: ({
                required isRegisterMode,
                required fullName,
                required email,
                required password,
                required roleCode,
              }) {
                pendingAuth = Completer<FirebaseAuthResult>();
                return pendingAuth!.future;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Tightened email regex rejects invalid TLDs like a@b.c
        await tester.enterText(
          find.byKey(const Key('auth_full_name_field')),
          'Leila Jacobs',
        );
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'leila@domain.c',
        );
        await tester.enterText(
          find.byKey(const Key('auth_password_field')),
          'SecurePass123',
        );
        await tester.ensureVisible(find.byKey(const Key('auth_submit_button')));
        await tester.tap(find.byKey(const Key('auth_submit_button')));
        await tester.pumpAndSettle();

        expect(find.text('Please enter a valid email address.'), findsOneWidget);
        expect(pendingAuth, isNull);

        // Valid email begins in-flight submission, disables tabs & shows spinner
        await tester.enterText(
          find.byKey(const Key('auth_email_field')),
          'leila@glossit.co.za',
        );
        await tester.tap(find.byKey(const Key('auth_submit_button')));
        await tester.pump();

        expect(pendingAuth, isNotNull);
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(find.text('Please wait...'), findsOneWidget);

        // Tab switching must be blocked while _isSubmitting is true
        await tester.ensureVisible(find.byKey(const Key('auth_tab_sign_in')));
        await tester.tap(find.byKey(const Key('auth_tab_sign_in')));
        await tester.pump();
        expect(find.byKey(const Key('auth_full_name_field')), findsOneWidget);

        // Complete with raw technical error -> sanitised message shown
        pendingAuth!.complete(
          const FirebaseAuthResult(
            success: false,
            errorMessage:
                'FirebaseAuthException: [firebase_auth/invalid-credential] Invalid login details (invalid-credential)',
          ),
        );
        await tester.pumpAndSettle();

        final statusFinder = find.byKey(const Key('auth_status_message'));
        expect(statusFinder, findsOneWidget);
        expect(find.textContaining('FirebaseAuthException'), findsNothing);
        expect(find.textContaining('firebase_auth'), findsNothing);
        expect(find.textContaining('Invalid login details'), findsOneWidget);

        // Switching to Sign In tab clears _statusMessage and reveals Forgot Password
        await tester.ensureVisible(find.byKey(const Key('auth_tab_sign_in')));
        await tester.tap(find.byKey(const Key('auth_tab_sign_in')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('auth_status_message')), findsNothing);
        expect(
          find.byKey(const Key('auth_forgot_password_button')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'RoleCityOnboardingScreen uses live availableVenues, maps IDs cleanly, and enforces hourly 30-min chair-rate copy',
      (WidgetTester tester) async {
        final venues = <CommercialVenue>[
          CommercialVenue(
            id: 'venue_cpt_live_1',
            name: 'Sea Point Velvet Bar',
            city: 'CPT',
            suburb: 'Sea Point',
            address: '101 Regent Road, Sea Point',
            type: CommercialVenueType.partnerSalon,
            isVerified: true,
            hourlyChairRateCents: 7500,
          ),
          CommercialVenue(
            id: 'venue_jhb_live_1',
            name: 'Rosebank Luxury Lounge',
            city: 'JHB',
            suburb: 'Rosebank',
            address: '22 Cradock Ave, Rosebank',
            type: CommercialVenueType.partnerSalon,
            isVerified: true,
            hourlyChairRateCents: 8000,
          ),
        ];

        List<String>? capturedPartnerNames;
        List<String>? capturedPartnerIds;
        String? capturedCity;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: RoleCityOnboardingScreen(
              userFullName: 'Nadia Jacobs',
              userEmail: 'nadia@glossit.co.za',
              initialRole: AbeUacGroupId.tech,
              showRoleSelector: true,
              availableVenues: venues,
              onPartnerVenueIdsSelected: (ids) => capturedPartnerIds = ids,
              onCompleted: ({
                required selectedCity,
                required selectedRole,
                commercialVenueName,
                selectedPartnerVenues = const <String>[],
              }) {
                capturedCity = selectedCity;
                capturedPartnerNames = selectedPartnerVenues;
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Hardcoded stubs must be gone; live CPT venue is present
        expect(find.text('Blush Nail Bar (Sea Point)'), findsNothing);
        expect(find.text('Sea Point Velvet Bar'), findsOneWidget);

        // Updated chair-fee copy (per 30 minutes, no "flat chair fee", no "Visual Contract")
        expect(
          find.textContaining('chair-use rate per 30 minutes (capped at 35% of look price)'),
          findsOneWidget,
        );
        expect(find.textContaining('flat chair fee'), findsNothing);
        expect(find.textContaining('Visual Contract'), findsNothing);

        // Switch city to JHB -> selects live JHB partner venue
        await tester.tap(find.byKey(const Key('onboarding_city_jhb')));
        await tester.pumpAndSettle();
        expect(find.text('Rosebank Luxury Lounge'), findsOneWidget);

        final continueBtn = find.byKey(const Key('onboarding_continue_button'));
        await tester.ensureVisible(continueBtn);
        await tester.tap(continueBtn);
        await tester.pumpAndSettle();

        expect(capturedCity, 'JHB');
        expect(capturedPartnerNames, <String>['Rosebank Luxury Lounge']);
        expect(capturedPartnerIds, <String>['venue_jhb_live_1']);
        expect(
          RoleCityOnboardingScreen.resolveVenueIds(
            capturedPartnerNames!,
            venues,
          ),
          <String>['venue_jhb_live_1'],
        );
      },
    );

    testWidgets(
      'RoleCityOnboardingScreen hides duplicate role selector by default after registration',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: RoleCityOnboardingScreen(
              userFullName: 'Zanele Ndlovu',
              userEmail: 'zanele@example.co.za',
              initialRole: AbeUacGroupId.client,
              onCompleted: ({
                required selectedCity,
                required selectedRole,
                commercialVenueName,
                selectedPartnerVenues = const <String>[],
              }) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('onboarding_city_cpt')), findsOneWidget);
        expect(find.byKey(const Key('onboarding_city_jhb')), findsOneWidget);
        expect(find.byKey(const Key('onboarding_role_client')), findsNothing);
        expect(find.byKey(const Key('onboarding_role_tech')), findsNothing);
        expect(find.byKey(const Key('onboarding_role_salon')), findsNothing);
      },
    );
  });
}
