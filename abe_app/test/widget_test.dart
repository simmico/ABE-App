import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/admin/presentation/admin_shell_scaffold.dart';
import 'package:abe_app/features/admin/presentation/screens/master_admin_command_centre_screen.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/booking/domain/models/booking_venue_models.dart';
import 'package:abe_app/features/booking/domain/services/appointment_start_lock_service.dart';
import 'package:abe_app/features/booking/domain/services/booking_calculator_service.dart';
import 'package:abe_app/features/payment/domain/services/checkout_payment_service.dart';
import 'package:abe_app/features/payment/domain/services/payment_gateway_adapter.dart';
import 'package:abe_app/features/payment/presentation/screens/checkout_payment_screen.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:abe_app/features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'package:abe_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'AbeApp Client shell navigates Nail Artists Near You -> Look Detail -> Profile -> Auth',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const AbeApp(
          previewMode: false,
          allowDevSwitcher: true,
          bypassAuthForTesting: true,
        ),
      );

      expect(find.text('Glossit'), findsOneWidget);
      expect(find.text('Nail Artists Near You'), findsOneWidget);
      // Clients must never see the Nail Tech Upload Set button or legacy top-right profile icon.
      expect(find.byKey(const Key('feed_open_tech_upload_button')), findsNothing);
      expect(find.byKey(const Key('feed_switch_role_button')), findsNothing);

      final firstArtistCard = find.byKey(const Key('artist_card_tech_cpt_01'));
      expect(firstArtistCard, findsOneWidget);

      // Tap first nearby artist card -> navigates to Look Detail screen
      await tester.ensureVisible(firstArtistCard);
      await tester.pumpAndSettle();
      await tester.tap(firstArtistCard);
      await tester.pumpAndSettle();

      expect(find.text('Book This Look'), findsOneWidget);
      expect(find.text('Optional Extras'), findsOneWidget);

      // Tap back to return to DiscoveryFeedScreen
      await tester.tap(find.byKey(const Key('booking_detail_back_button')));
      await tester.pumpAndSettle();

      expect(find.text('Nail Artists Near You'), findsOneWidget);

      // Navigate to Profile -> Sign Out / Switch Account -> Auth screen
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('My Profile'), findsOneWidget);

      final authBtn = find.byKey(const Key('profile_open_auth_button'));
      await tester.scrollUntilVisible(
        authBtn,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(authBtn);
      await tester.pumpAndSettle();

      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
    },
  );

  testWidgets(
    'AbeApp real role-based bottom navigation switches Client -> Bookings (PIN) -> Wallet -> Switch -> Tech -> Admin at 375x812',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(
        const AbeApp(
          previewMode: false,
          allowDevSwitcher: true,
          bypassAuthForTesting: true,
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('client_bottom_nav')), findsOneWidget);

      // Open Client Bookings tab and verify randomised 4-digit PIN box
      await tester.tap(find.text('Bookings'));
      await tester.pumpAndSettle();
      expect(find.text('My Bookings'), findsOneWidget);
      expect(find.byKey(const Key('client_pin_box_bk_demo_01')), findsOneWidget);

      // Open Client Wallet tab
      await tester.tap(find.text('Wallet'));
      await tester.pumpAndSettle();
      expect(find.text('My Wallet'), findsOneWidget);

      // Open top-right temporary Switch icon and switch to Nail Artist
      await tester.tap(find.byKey(const Key('dev_switch_view_button')));
      await tester.pumpAndSettle();
      expect(find.text('Switch View (Testing)'), findsOneWidget);

      final techRole = find.byKey(const Key('role_switch_tech'));
      await tester.ensureVisible(techRole);
      await tester.pumpAndSettle();
      await tester.tap(techRole);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tech_bottom_nav')), findsOneWidget);
      expect(find.text('Home'), findsWidgets);

      // Open Tech Calendar tab
      await tester.tap(find.text('Calendar'));
      await tester.pumpAndSettle();
      expect(find.text("Today's Bookings"), findsOneWidget);
      expect(find.byKey(const Key('tech_start_job_bk_demo_01')), findsOneWidget);

      // Switch to Operations & Admin via top-right Switch icon
      await tester.tap(find.byKey(const Key('dev_switch_view_button')));
      await tester.pumpAndSettle();
      final adminRole = find.byKey(const Key('role_switch_admin'));
      await tester.scrollUntilVisible(
        adminRole,
        200,
        scrollable: find.byType(Scrollable).last,
      );
      await tester.pumpAndSettle();
      await tester.tap(adminRole);
      await tester.pumpAndSettle();

      expect(find.byType(MasterAdminCommandCentreScreen), findsOneWidget);
      expect(find.byType(AdminShellScaffold), findsOneWidget);
      expect(find.byKey(const Key('admin_nav_rail')), findsNothing);
      expect(find.byKey(const Key('admin_bottom_nav')), findsNothing);
      expect(find.byKey(const Key('admin_sign_out_button')), findsOneWidget);
      expect(find.text('Disputes'), findsWidgets);
    },
  );

  testWidgets(
    'AbeApp Founder Preview Mode hides Partner Salon and Admin roles',
    (WidgetTester tester) async {
      await tester.pumpWidget(
        const AbeApp(
          previewMode: true,
          allowDevSwitcher: true,
          bypassAuthForTesting: true,
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dev_switch_view_button')));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('dev_role_switcher_banner')), findsOneWidget);
      expect(find.byKey(const Key('role_switch_client')), findsOneWidget);
      expect(find.byKey(const Key('role_switch_tech')), findsOneWidget);
      expect(find.byKey(const Key('role_switch_salonPartner')), findsNothing);
      expect(find.byKey(const Key('role_switch_admin')), findsNothing);
    },
  );

  testWidgets(
    'AbeApp lands on WelcomeAuthScreen by default with no guest browse or dev switcher',
    (WidgetTester tester) async {
      await tester.pumpWidget(const AbeApp());
      await tester.pumpAndSettle();

      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
      expect(find.byKey(const Key('auth_browse_feed_button')), findsNothing);
      expect(find.byKey(const Key('dev_switch_view_button')), findsNothing);
    },
  );

  testWidgets(
    'CheckoutPaymentScreen forwards lookId and scheduledAt to PeachPaymentsGatewayAdapter',
    (WidgetTester tester) async {
      Map<String, dynamic>? capturedPayload;
      final wallet = WalletAndLedgerService();
      final startLock = AppointmentStartLockService();
      final paymentService = CheckoutPaymentService(
        walletService: wallet,
        startLockService: startLock,
        peachAdapter: PeachPaymentsGatewayAdapter(
          createSessionTransport: (payload) async {
            capturedPayload = payload;
            return <String, dynamic>{
              'checkoutSession': <String, dynamic>{
                'reference': 'GLOSSIT_PP_TEST_01',
                'sessionId': 'pp_sess_01',
                'authorizationUrl':
                    'https://eu-test.oppwa.com/v1/checkouts/GLOSSIT_PP_TEST_01',
                'status': 'pending',
              },
            };
          },
        ),
      );
      final venue = CommercialVenue(
        id: 'venue_cpt_seapoint_01',
        name: 'Atelier Rose Studio, Sea Point',
        city: 'CPT',
        suburb: 'Sea Point',
        address: '142 Regent Road, Sea Point, Cape Town',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
      );
      final contract = VisualContractItem(
        id: 'vc_cpt_r4_test',
        techId: 'tech_cpt_01',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_biab_french.jpg',
        title: 'Sculpted Almond BIAB & Micro French',
        basePriceZar: 450,
        baseDurationMinutes: 90,
        city: 'CPT',
        venueId: venue.id,
        venueName: venue.name,
        venueType: venue.type,
      );
      final quote = const BookingCalculatorService().calculateQuote(
        contract: contract,
      );
      final scheduledAt = DateTime.utc(2026, 12, 20, 14, 30);

      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: CheckoutPaymentScreen(
            bookingId: 'bk_r4_test_01',
            clientId: 'client_r4_test',
            clientEmail: 'client@glossit.co.za',
            contract: contract,
            quote: quote,
            venueSelection: BookingVenueSelection(
              venueType: BookingVenueType.verifiedStudio,
              verifiedStudioId: venue.id,
              venue: venue,
            ),
            paymentService: paymentService,
            scheduledAt: scheduledAt,
          ),
        ),
      );
      await tester.pumpAndSettle();

      final payButton = find.byKey(const Key('checkout_pay_button'));
      await tester.ensureVisible(payButton);
      await tester.tap(payButton);
      await tester.pumpAndSettle();

      expect(capturedPayload, isNotNull);
      expect(capturedPayload!['lookId'], 'vc_cpt_r4_test');
      expect(capturedPayload!['scheduledAtIso'], '2026-12-20T14:30:00.000Z');
      expect(find.text('Booking Confirmed'), findsOneWidget);
    },
  );
}
