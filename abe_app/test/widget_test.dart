import 'package:abe_app/features/admin/presentation/screens/master_admin_command_centre_screen.dart';
import 'package:abe_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'AbeApp Client shell navigates Nail Artists Near You -> Look Detail -> Profile -> Auth',
    (WidgetTester tester) async {
      await tester.pumpWidget(const AbeApp(previewMode: false));

      expect(find.text("Aqeelah's Beauty Empire"), findsOneWidget);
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
    },
  );

  testWidgets(
    'AbeApp Founder Preview Mode hides Partner Salon and Admin roles',
    (WidgetTester tester) async {
      await tester.pumpWidget(const AbeApp(previewMode: true));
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
}
