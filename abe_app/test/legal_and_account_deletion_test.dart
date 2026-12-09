import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/auth/presentation/screens/welcome_auth_screen.dart';
import 'package:abe_app/features/legal/presentation/screens/legal_document_screen.dart';
import 'package:abe_app/features/profile/presentation/screens/account_profile_screen.dart';

void main() {
  group('POPIA Legal Placeholders & Account Deletion (Milestone A4)', () {
    testWidgets('LegalDocumentScreen renders draft banner for Privacy & Terms',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: const LegalDocumentScreen(
            documentType: LegalDocumentType.privacyPolicy,
          ),
        ),
      );

      expect(find.byKey(const Key('legal_draft_placeholder_banner')), findsOneWidget);
      expect(find.textContaining('POPIA'), findsWidgets);
      expect(find.textContaining('Visual Contract'), findsNothing);

      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: const LegalDocumentScreen(
            documentType: LegalDocumentType.termsOfService,
          ),
        ),
      );

      expect(find.byKey(const Key('legal_draft_placeholder_banner')), findsOneWidget);
      expect(find.textContaining('Terms of Service'), findsWidgets);
      expect(find.textContaining('Visual Contract'), findsNothing);
    });

    testWidgets('WelcomeAuthScreen links open POPIA Privacy Policy and Terms',
        (tester) async {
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

      final privacyLink = find.byKey(const Key('auth_privacy_policy_link'));
      await tester.ensureVisible(privacyLink);
      await tester.tap(privacyLink);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('legal_draft_placeholder_banner')), findsOneWidget);
      expect(find.textContaining('POPIA Commitment'), findsOneWidget);
    });

    testWidgets(
        'AccountProfileScreen opens legal docs and executes real account deletion flow',
        (tester) async {
      var accountDeleted = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: AccountProfileScreen(
            userFullName: 'Aqeelah',
            userEmail: 'aqeelah@abe.co.za',
            activeCityFilter: 'CPT',
            activeRole: AbeAppRole.client,
            previewMode: false,
            onCityChanged: (_) {},
            onRoleSelected: (_) {},
            onOpenAuth: () {},
            onAccountDeleted: () => accountDeleted = true,
          ),
        ),
      );

      final termsTile = find.byKey(const Key('profile_menu_terms_of_service'));
      await tester.ensureVisible(termsTile);
      await tester.pumpAndSettle();
      await tester.tap(termsTile);
      await tester.pumpAndSettle();
      expect(find.textContaining('Strict Commercial Venue Policy'), findsOneWidget);

      // Navigate back to Profile and open Personal Details -> Delete Account.
      await tester.pageBack();
      await tester.pumpAndSettle();

      final detailsTile = find.byKey(const Key('profile_menu_details'));
      await tester.ensureVisible(detailsTile);
      await tester.pumpAndSettle();
      await tester.tap(detailsTile);
      await tester.pumpAndSettle();

      final deleteTile = find.byKey(const Key('profile_delete_account_tile'));
      await tester.ensureVisible(deleteTile);
      await tester.pumpAndSettle();
      await tester.tap(deleteTile);
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('confirm_delete_account_button')));
      await tester.pumpAndSettle();

      expect(accountDeleted, isTrue);
    });
  });
}
