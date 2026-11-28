import 'package:abe_app/features/admin/presentation/screens/master_admin_command_centre_screen.dart';
import 'package:abe_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'AbeApp Client shell navigates DiscoveryFeed -> VisualContractDetail -> TechPortfolioUpload -> Auth',
    (WidgetTester tester) async {
      await tester.pumpWidget(const AbeApp(previewMode: false));

      expect(find.text("Aqeelah's Beauty Empire"), findsOneWidget);
      expect(find.text('Visual Contract Discovery'), findsOneWidget);
      expect(find.text('Cape Town (CPT)'), findsOneWidget);
      expect(find.text('Johannesburg (JHB)'), findsOneWidget);

      // Filter by Cape Town (CPT) and scroll first card into view
      await tester.tap(find.byKey(const Key('filter_city_CPT')));
      await tester.pumpAndSettle();

      final firstCardFinder = find.byKey(const Key('feed_card_vc_cpt_01'));
      await tester.scrollUntilVisible(
        find.text('Sculpted Almond BIAB & Micro French'),
        220,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();

      expect(
        find.text('Sculpted Almond BIAB & Micro French'),
        findsOneWidget,
      );

      // Tap first Visual Contract card -> navigates to VisualContractDetailScreen
      await tester.ensureVisible(firstCardFinder);
      await tester.pumpAndSettle();
      await tester.tap(firstCardFinder);
      await tester.pumpAndSettle();

      expect(find.text('Visual Contract Booking'), findsOneWidget);
      expect(find.text('Optional Studio Add-Ons'), findsOneWidget);

      // Tap back to return to DiscoveryFeedScreen
      await tester.tap(find.byKey(const Key('booking_detail_back_button')));
      await tester.pumpAndSettle();

      expect(find.text('Visual Contract Discovery'), findsOneWidget);

      // Tap Upload Set to open TechPortfolioUploadScreen
      await tester.tap(find.byKey(const Key('feed_open_tech_upload_button')));
      await tester.pumpAndSettle();

      expect(find.text('Publish a Visual Contract Set'), findsOneWidget);

      // Return to DiscoveryFeedScreen and open Account & City
      await tester.tap(find.byKey(const Key('portfolio_upload_back_button')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('feed_switch_role_button')));
      await tester.pumpAndSettle();

      expect(find.text('Create Account'), findsOneWidget);
      expect(find.text('Sign In'), findsOneWidget);
    },
  );

  testWidgets(
    'AbeApp real role-based bottom navigation switches Client -> Bookings (PIN) -> Wallet -> Tech -> Admin at 375x812',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const AbeApp(previewMode: false));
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
      expect(find.text('My ABE Wallet'), findsOneWidget);

      // Open Profile tab and switch to Nail Tech Studio
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      expect(find.text('Profile & Workspace'), findsOneWidget);

      final techRole = find.byKey(const Key('role_switch_tech'));
      await tester.scrollUntilVisible(
        techRole,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.pumpAndSettle();
      await tester.tap(techRole);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('tech_bottom_nav')), findsOneWidget);
      expect(find.text('Tech Studio Hub'), findsOneWidget);

      // Open Tech Jobs tab
      await tester.tap(find.text('Jobs'));
      await tester.pumpAndSettle();
      expect(find.text('Studio Appointments'), findsOneWidget);
      expect(find.byKey(const Key('tech_start_job_bk_demo_01')), findsOneWidget);

      // Switch to Operations & Admin via Tech Profile tab
      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();
      final adminRole = find.byKey(const Key('role_switch_admin'));
      await tester.scrollUntilVisible(
        adminRole,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      await tester.tap(adminRole);
      await tester.pumpAndSettle();

      expect(find.byType(MasterAdminCommandCentreScreen), findsOneWidget);
    },
  );

  testWidgets(
    'AbeApp Founder Preview Mode hides Partner Salon and Admin roles',
    (WidgetTester tester) async {
      await tester.pumpWidget(const AbeApp(previewMode: true));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profile'));
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('founder_preview_banner')), findsOneWidget);
      expect(find.byKey(const Key('role_switch_client')), findsOneWidget);
      expect(find.byKey(const Key('role_switch_tech')), findsOneWidget);
      expect(find.byKey(const Key('role_switch_salonPartner')), findsNothing);
      expect(find.byKey(const Key('role_switch_admin')), findsNothing);
    },
  );
}
