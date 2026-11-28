import 'package:abe_app/features/admin/presentation/screens/master_admin_command_centre_screen.dart';
import 'package:abe_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'AbeApp Stage 1 & 2 prototype navigates DiscoveryFeed -> VisualContractDetail -> TechPortfolioUpload',
    (WidgetTester tester) async {
      await tester.pumpWidget(const AbeApp());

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
    'AbeApp renders DiscoveryFeed and Workspace Switcher at mobile width (375x812) with zero overflows',
    (WidgetTester tester) async {
      tester.view.physicalSize = const Size(375, 812);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const AbeApp());
      await tester.pumpAndSettle();

      expect(find.text("Aqeelah's Beauty Empire"), findsOneWidget);
      expect(find.byKey(const Key('prototype_hub_button')), findsOneWidget);

      // Open Workspace Switcher and navigate to Tech Studio Hub
      await tester.tap(find.byKey(const Key('prototype_hub_button')));
      await tester.pumpAndSettle();
      expect(find.text('ABE Workspace Switcher'), findsOneWidget);

      await tester.tap(find.text('Tech Studio Hub (Dashboard)'));
      await tester.pumpAndSettle();
      expect(find.text('Tech Studio Hub'), findsOneWidget);

      // Open Workspace Switcher and navigate to Master Admin Command Centre
      await tester.tap(find.byKey(const Key('prototype_hub_button')));
      await tester.pumpAndSettle();
      final adminTile = find.text('Master Admin Command Centre');
      await tester.dragUntilVisible(
        adminTile,
        find.byType(ListView).last,
        const Offset(0, -250),
      );
      await tester.pumpAndSettle();
      await tester.tap(adminTile);
      await tester.pumpAndSettle();
      expect(find.byType(MasterAdminCommandCentreScreen), findsOneWidget);
    },
  );
}
