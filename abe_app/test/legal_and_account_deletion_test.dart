import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/auth/presentation/screens/welcome_auth_screen.dart';
import 'package:abe_app/features/legal/data/legal_documents_copy.dart';
import 'package:abe_app/features/legal/presentation/screens/legal_document_screen.dart';
import 'package:abe_app/features/profile/presentation/screens/account_profile_screen.dart';
import 'package:abe_app/features/salon_partner/presentation/screens/salon_partner_portal_screen.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';

void main() {
  group('POPIA Legal Placeholders & Account Deletion (Milestone A4)', () {
    test('LegalDocumentsCopy isolates draft POPIA and Terms copy cleanly for 1-file swap', () {
      expect(LegalDocumentsCopy.isDraftPendingLegalReview, isTrue);
      expect(LegalDocumentsCopy.draftNoticeBanner.trim(), isNotEmpty);
      expect(LegalDocumentsCopy.jurisdictionNotice.trim(), isNotEmpty);
      expect(LegalDocumentsCopy.privacyPolicySections, isNotEmpty);
      expect(LegalDocumentsCopy.termsOfServiceSections, isNotEmpty);
      expect(LegalDocumentsCopy.partnerSalonAddendumSections, isNotEmpty);

      final allCopy = <String>[
        LegalDocumentsCopy.draftNoticeBanner,
        LegalDocumentsCopy.jurisdictionNotice,
        for (final s in LegalDocumentsCopy.privacyPolicySections) ...<String>[
          s.$1,
          s.$2,
        ],
        for (final s in LegalDocumentsCopy.termsOfServiceSections) ...<String>[
          s.$1,
          s.$2,
        ],
        for (final s in LegalDocumentsCopy.partnerSalonAddendumSections)
          ...<String>[s.$1, s.$2],
      ].join('\n');

      expect(allCopy.contains('\u2014'), isFalse);
      expect(allCopy.toLowerCase().contains('visual contract'), isFalse);
      expect(allCopy.toLowerCase().contains('@abe.co.za'), isFalse);
      expect(allCopy.contains('tokenisation'), isTrue);
      expect(allCopy.contains('randomised'), isTrue);
      expect(allCopy.contains('Sterilisation'), isTrue);
      expect(allCopy.contains('sanitiser'), isTrue);
    });

    testWidgets(
        'LegalDocumentScreen renders draft banner for Privacy, Terms, and Partner Salon Addendum',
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

      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: const LegalDocumentScreen(
            documentType: LegalDocumentType.partnerSalonAddendum,
          ),
        ),
      );

      expect(find.byKey(const Key('legal_draft_placeholder_banner')), findsOneWidget);
      expect(find.textContaining('Partner Salon Addendum'), findsWidgets);
      expect(find.textContaining('Commercial Venue & Lease Permission'), findsOneWidget);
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
            userEmail: 'aqeelah@glossit.co.za',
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

    testWidgets(
        'AccountProfileScreen hides Saved Cards for admin and persists tech settings and profile details',
        (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: AccountProfileScreen(
            userFullName: 'Rio',
            userEmail: 'rio@glossit.co.za',
            activeCityFilter: 'JHB',
            activeRole: AbeAppRole.admin,
            previewMode: false,
            onCityChanged: (_) {},
            onRoleSelected: (_) {},
            onOpenAuth: () {},
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('profile_menu_cards')), findsNothing);
      expect(find.text('Saved Cards'), findsNothing);

      String? updatedName;
      String? updatedEmail;
      String? updatedPhone;
      String? updatedBio;
      List<String>? savedVenueIds;
      List<TechExtraOption>? savedExtras;
      String? savedTechBio;

      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: AccountProfileScreen(
            userFullName: 'Nadia Jacobs',
            userEmail: 'nadia@glossit.co.za',
            activeCityFilter: 'CPT',
            activeRole: AbeAppRole.tech,
            previewMode: false,
            onCityChanged: (_) {},
            onRoleSelected: (_) {},
            onOpenAuth: () {},
            onUpdateProfile: (name, email) {
              updatedName = name;
              updatedEmail = email;
            },
            onUpdateProfileDetails: ({
              required fullName,
              required email,
              required phone,
              required bio,
            }) {
              updatedName = fullName;
              updatedEmail = email;
              updatedPhone = phone;
              updatedBio = bio;
            },
            onUpdateTechSettings: ({
              required preferredVenueIds,
              required defaultExtras,
              required bio,
            }) {
              savedVenueIds = preferredVenueIds;
              savedExtras = defaultExtras;
              savedTechBio = bio;
            },
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.textContaining('â€¢'), findsNothing);
      expect(find.textContaining('Location move'), findsOneWidget);

      // Edit Personal Details (phone & bio)
      await tester.tap(find.byKey(const Key('profile_menu_details')));
      await tester.pumpAndSettle();

      await tester.enterText(
        find.byKey(const Key('profile_edit_phone_input')),
        '+27 83 111 2222',
      );
      await tester.enterText(
        find.byKey(const Key('profile_edit_bio_input')),
        'Structured BIAB specialist in Sea Point.',
      );
      await tester.tap(find.byKey(const Key('profile_save_details_button')));
      await tester.pumpAndSettle();

      expect(updatedName, 'Nadia Jacobs');
      expect(updatedEmail, 'nadia@glossit.co.za');
      expect(updatedPhone, '+27 83 111 2222');
      expect(updatedBio, 'Structured BIAB specialist in Sea Point.');
      expect(savedTechBio, 'Structured BIAB specialist in Sea Point.');

      // Toggle an additional preferred salon
      await tester.tap(find.byKey(const Key('profile_menu_preferred_salons')));
      await tester.pumpAndSettle();
      await tester.tap(
        find.byKey(const Key('preferred_salon_checkbox_venue_cpt_claremont_02')),
      );
      await tester.pumpAndSettle();

      expect(
        savedVenueIds,
        containsAll(<String>[
          'venue_cpt_seapoint_01',
          'venue_cpt_claremont_02',
        ]),
      );

      // Dismiss Preferred Salons sheet, open My Optional Extras, verify presets & toggle one off
      await tester.tapAt(const Offset(10, 10));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('profile_menu_global_extras')));
      await tester.pumpAndSettle();

      expect(find.text('Own Soak-Off / Removal'), findsOneWidget);
      expect(find.text('Foreign Soak-Off'), findsOneWidget);
      expect(find.text('Full-Set French / Chrome'), findsOneWidget);
      expect(find.textContaining('â€¢'), findsNothing);

      await tester.tap(find.byKey(const Key('extra_switch_mod_foreign_soak_off')));
      await tester.pumpAndSettle();

      expect(savedExtras, isNotNull);
      expect(
        savedExtras!.any((e) => e.id == 'mod_foreign_soak_off'),
        isFalse,
      );
      expect(savedExtras!.any((e) => e.id == 'mod_soak_off'), isTrue);
    });

    testWidgets(
        'Partner Salon addendum links open LegalDocumentScreen from Profile and SalonSettingsScreen',
        (tester) async {
      final venue = CommercialVenue(
        id: 'venue_cpt_claremont_02',
        name: 'Cavendish Lane Nail Bar',
        city: 'CPT',
        suburb: 'Claremont',
        address: '14 Cavendish Street, Claremont, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 8000,
        addendumAccepted: true,
        receptionCheckInReady: true,
        bankDetailsVerified: true,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: AbeTheme.lightTheme,
          home: AccountProfileScreen(
            userFullName: 'Cavendish Owner',
            userEmail: 'owner@cavendishnails.co.za',
            activeCityFilter: 'CPT',
            activeRole: AbeAppRole.salonPartner,
            previewMode: false,
            salonVenue: venue,
            onCityChanged: (_) {},
            onRoleSelected: (_) {},
            onOpenAuth: () {},
          ),
        ),
      );

      await tester.tap(find.byKey(const Key('profile_menu_salon_payout_addendum')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('salon_view_addendum_link')));
      await tester.pumpAndSettle();

      expect(find.textContaining('Commercial Venue & Lease Permission'), findsOneWidget);

      await tester.pageBack();
      await tester.pumpAndSettle();

      final workspace = SalonWorkspaceState()..syncFromVenue(venue);
      await tester.pumpWidget(
        MaterialApp(
          key: UniqueKey(),
          theme: AbeTheme.lightTheme,
          home: SalonSettingsScreen(
            workspace: workspace,
            liveVenue: venue,
            onWorkspaceChanged: () {},
            onOpenAuth: () {},
          ),
        ),
      );

      final portalLink = find.byKey(const Key('salon_portal_view_addendum_link'));
      await tester.ensureVisible(portalLink);
      await tester.tap(portalLink);
      await tester.pumpAndSettle();

      expect(find.textContaining('Weekly Thursday Peach EFT Payouts'), findsOneWidget);
    });
  });
}
