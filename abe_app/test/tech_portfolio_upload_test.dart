import 'dart:typed_data';

import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/portfolio/data/repositories/visual_contract_repository.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/portfolio/presentation/screens/tech_portfolio_upload_screen.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  final valid1x1Png = Uint8List.fromList(<int>[
    0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A,
    0x00, 0x00, 0x00, 0x0D, 0x49, 0x48, 0x44, 0x52,
    0x00, 0x00, 0x00, 0x01, 0x00, 0x00, 0x00, 0x01,
    0x08, 0x06, 0x00, 0x00, 0x00, 0x1F, 0x15, 0xC4,
    0x89, 0x00, 0x00, 0x00, 0x0A, 0x49, 0x44, 0x41,
    0x54, 0x78, 0x9C, 0x63, 0x00, 0x01, 0x00, 0x00,
    0x05, 0x00, 0x01, 0x0D, 0x0A, 0x2D, 0xB4, 0x00,
    0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE,
    0x42, 0x60, 0x82,
  ]);
  group('VisualContractRepository Validation & Sanitisation Tests', () {
    test('sanitises XSS tags, replaces em-dashes, and persists valid contract', () {
      final repo = VisualContractRepository();
      final initialCount = repo.items.length;

      final created = repo.createVisualContract(
        techId: 'tech_cpt_01',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.abe.co.za/cpt/nadia_new.jpg',
        title: '<script>alert(1)</script>Sculpted BIAB \u2014 Rose Gold',
        basePriceZar: 480,
        baseDurationMinutes: 90,
        venueId: 'venue_cpt_seapoint_01',
      );

      expect(created.title, 'Sculpted BIAB - Rose Gold');
      expect(created.title.contains('\u2014'), isFalse);
      expect(created.city, 'CPT');
      expect(repo.items.length, initialCount + 1);
      expect(repo.items.first.id, created.id);
    });

    test('rejects below-minimum price, out-of-bounds duration, and unverified venues', () {
      final repo = VisualContractRepository();

      expect(VisualContractRepository.minBasePriceZar, 250);
      expect(TechPortfolioUploadScreen.minBasePriceZar, 250);

      // Price below R250 floor
      expect(
        () => repo.createVisualContract(
          techId: 'tech_cpt_01',
          techDisplayName: 'Nadia Jacobs',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl: 'https://assets.abe.co.za/cpt/nadia_new.jpg',
          title: 'Classic Gel Overlay',
          basePriceZar: 249,
          baseDurationMinutes: 60,
          venueId: 'venue_cpt_seapoint_01',
        ),
        throwsArgumentError,
      );

      // Exact R250 floor succeeds
      final floorCreated = repo.createVisualContract(
        techId: 'tech_cpt_01',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.abe.co.za/cpt/nadia_new.jpg',
        title: 'Classic Gel Overlay Floor',
        basePriceZar: 250,
        baseDurationMinutes: 60,
        venueId: 'venue_cpt_seapoint_01',
      );
      expect(floorCreated.basePriceZar, 250);

      // Duration above 300 minutes
      expect(
        () => repo.createVisualContract(
          techId: 'tech_cpt_01',
          techDisplayName: 'Nadia Jacobs',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl: 'https://assets.abe.co.za/cpt/nadia_new.jpg',
          title: 'Classic Gel Overlay',
          basePriceZar: 400,
          baseDurationMinutes: 420,
          venueId: 'venue_cpt_seapoint_01',
        ),
        throwsArgumentError,
      );

      // Unknown / unverified residential venue (Zero House Calls invariant)
      expect(
        () => repo.createVisualContract(
          techId: 'tech_cpt_01',
          techDisplayName: 'Nadia Jacobs',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl: 'https://assets.abe.co.za/cpt/nadia_new.jpg',
          title: 'Classic Gel Overlay',
          basePriceZar: 400,
          baseDurationMinutes: 75,
          venueId: 'unverified_residential_house_01',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message.toString(),
            'message',
            allOf(
              contains('Look listing'),
              isNot(contains('Visual Contract')),
            ),
          ),
        ),
      );

      // Short title error uses user-facing 'Look listing' terminology
      expect(
        () => repo.createVisualContract(
          techId: 'tech_cpt_01',
          techDisplayName: 'Nadia Jacobs',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl: 'https://assets.abe.co.za/cpt/nadia_new.jpg',
          title: 'Gel',
          basePriceZar: 400,
          baseDurationMinutes: 75,
          venueId: 'venue_cpt_seapoint_01',
        ),
        throwsA(
          isA<ArgumentError>().having(
            (e) => e.message.toString(),
            'message',
            allOf(
              contains('Look listing'),
              isNot(contains('Visual Contract')),
            ),
          ),
        ),
      );

      // Title mentioning house calls
      expect(
        () => repo.createVisualContract(
          techId: 'tech_cpt_01',
          techDisplayName: 'Nadia Jacobs',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl: 'https://assets.abe.co.za/cpt/nadia_new.jpg',
          title: 'VIP House Call Nail Set',
          basePriceZar: 450,
          baseDurationMinutes: 90,
          venueId: 'venue_cpt_seapoint_01',
        ),
        throwsArgumentError,
      );
    });

    test('updates and deletes look listings owned by tech', () {
      final repo = VisualContractRepository();
      final created = repo.createVisualContract(
        id: 'look_edit_test_1',
        techId: 'tech_edit_1',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/studio/look_1.jpg',
        title: 'Milky Pink BIAB Set',
        basePriceZar: 400,
        baseDurationMinutes: 75,
        venueId: 'venue_cpt_seapoint_01',
      );

      expect(repo.itemsForTech('tech_edit_1').map((e) => e.id),
          contains(created.id));

      final updated = repo.updateVisualContract(
        id: created.id,
        techId: 'tech_edit_1',
        title: 'Milky Rose Chrome Set',
        basePriceZar: 480,
        baseDurationMinutes: 90,
        venueId: 'venue_cpt_seapoint_01',
      );
      expect(updated.title, 'Milky Rose Chrome Set');
      expect(updated.basePriceZar, 480);
      expect(updated.techTierBadge, TechTierBadge.verified);

      expect(
        repo.deleteVisualContract(created.id, techId: 'tech_edit_1'),
        isTrue,
      );
      expect(repo.itemsForTech('tech_edit_1'), isEmpty);
    });
  });

  group('TechPortfolioUploadScreen Widget Tests', () {
    testWidgets(
      'requires photo + own-work checkbox, validates inputs, and publishes look listing',
      (WidgetTester tester) async {
        final repo = VisualContractRepository();
        VisualContractItem? published;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechPortfolioUploadScreen(
              repository: repo,
              pickPhotoOverride: (_) async => XFile.fromData(
                valid1x1Png,
                name: 'nail_look.png',
                mimeType: 'image/png',
              ),
              onContractPublished: (item) {
                published = item;
              },
            ),
          ),
        );

        // Checkbox starts unchecked by default
        final ownWorkBox = tester.widget<CheckboxListTile>(
          find.byKey(const Key('portfolio_own_work_checkbox')),
        );
        expect(ownWorkBox.value, isFalse);

        // Attempt publish without photo -> shows validation error
        final publishBtn = find.byKey(const Key('portfolio_publish_button'));
        await tester.ensureVisible(publishBtn);
        await tester.pumpAndSettle();
        await tester.tap(publishBtn);
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('portfolio_validation_error')),
          findsOneWidget,
        );
        expect(published, isNull);

        // Pick photo and tick own-work confirmation
        final takePhotoBtn =
            find.byKey(const Key('portfolio_take_photo_button'));
        await tester.ensureVisible(takePhotoBtn);
        await tester.pumpAndSettle();
        await tester.tap(takePhotoBtn);
        await tester.pumpAndSettle();

        final ownWorkFinder =
            find.byKey(const Key('portfolio_own_work_checkbox'));
        await tester.ensureVisible(ownWorkFinder);
        await tester.pumpAndSettle();
        await tester.tap(ownWorkFinder);
        await tester.pumpAndSettle();

        // Fill valid title, price, and duration
        final titleInput = find.byKey(const Key('portfolio_title_input'));
        await tester.ensureVisible(titleInput);
        await tester.pumpAndSettle();
        await tester.enterText(
          titleInput,
          'Rose Gold Glazed Almond BIAB',
        );
        await tester.enterText(
          find.byKey(const Key('portfolio_base_price_input')),
          '510',
        );
        await tester.enterText(
          find.byKey(const Key('portfolio_base_duration_input')),
          '105',
        );
        await tester.pumpAndSettle();

        // Live price preview updates
        expect(find.text('R510'), findsOneWidget);

        // Publish contract
        await tester.ensureVisible(publishBtn);
        await tester.pumpAndSettle();
        await tester.tap(publishBtn);
        await tester.pumpAndSettle();

        expect(published, isNotNull);
        expect(published!.title, 'Rose Gold Glazed Almond BIAB');
        expect(published!.basePriceZar, 510);
        expect(published!.baseDurationMinutes, 105);
        expect(published!.allowedModifiers, isNotEmpty);
      },
    );

    testWidgets(
      'supports My Looks edit/delete, Partner Salon 35% cap preview, defaultExtras, and Storage error surfacing',
      (WidgetTester tester) async {
        final partnerVenue = CommercialVenue(
          id: 'venue_cpt_partner_test',
          name: 'Cavendish Partner Bar, Claremont',
          city: 'CPT',
          suburb: 'Claremont',
          address: '18 Dreyer Street, Claremont',
          type: CommercialVenueType.partnerSalon,
          isVerified: true,
          hourlyChairRateCents: 6500,
          addendumAccepted: true,
        );
        final repo = VisualContractRepository(
          initialItems: const <VisualContractItem>[],
          verifiedVenues: <CommercialVenue>[partnerVenue],
        );
        repo.createVisualContract(
          id: 'look_existing_1',
          techId: 'tech_wave_a',
          techDisplayName: 'Zinhle M.',
          techTierBadge: TechTierBadge.rising,
          photoUrl: 'https://assets.glossit.co.za/studio/almond_biab_french_4x5.jpg',
          title: 'Initial Almond French',
          basePriceZar: 450,
          baseDurationMinutes: 90,
          venueId: partnerVenue.id,
        );

        VisualContractItem? updatedItem;
        String? deletedId;
        var shouldFailUpload = true;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechPortfolioUploadScreen(
              techId: 'tech_wave_a',
              techDisplayName: 'Zinhle M.',
              repository: repo,
              availableVenues: <CommercialVenue>[partnerVenue],
              defaultExtras: <TechExtraOption>[
                TechExtraOption(
                  id: 'extra_chrome_test',
                  name: 'Mirror Chrome Finish',
                  additionalPriceZar: 90,
                  additionalDurationMinutes: 20,
                ),
              ],
              pickPhotoOverride: (_) async => XFile.fromData(
                valid1x1Png,
                name: 'new.png',
                mimeType: 'image/png',
              ),
              uploadPhotoOverride: (_, _) async {
                if (shouldFailUpload) {
                  throw StateError('Storage permission denied');
                }
                return 'https://firebasestorage.googleapis.com/v0/b/test/o/look.jpg';
              },
              onContractUpdated: (u) => updatedItem = u,
              onContractDeleted: (id) => deletedId = id,
            ),
          ),
        );

        // Partner salon 35% cap preview & defaultExtras chip rendered
        expect(find.byKey(const Key('portfolio_chair_fee_preview')),
            findsOneWidget);
        expect(find.byKey(const Key('portfolio_modifier_chip_extra_chrome_test')),
            findsOneWidget);

        // Storage upload error surfaces explicitly instead of silently falling back
        await tester.tap(find.byKey(const Key('portfolio_take_photo_button')));
        await tester.pumpAndSettle();
        final ownWorkFinder =
            find.byKey(const Key('portfolio_own_work_checkbox'));
        await tester.ensureVisible(ownWorkFinder);
        await tester.tap(ownWorkFinder);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('portfolio_title_input')),
          'Storage Fail Look',
        );
        final publishBtn = find.byKey(const Key('portfolio_publish_button'));
        await tester.ensureVisible(publishBtn);
        await tester.tap(publishBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('portfolio_validation_error')),
            findsOneWidget);
        expect(repo.itemsForTech('tech_wave_a').length, 1);

        // Retry after upload recovers -> succeeds
        shouldFailUpload = false;
        await tester.ensureVisible(publishBtn);
        await tester.tap(publishBtn);
        await tester.pumpAndSettle();
        expect(repo.itemsForTech('tech_wave_a').length, 2);

        // Edit existing look in My Looks
        final editBtn = find.byKey(const Key('my_look_edit_look_existing_1'));
        await tester.ensureVisible(editBtn);
        await tester.tap(editBtn);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('portfolio_title_input')),
          'Updated Almond French',
        );
        await tester.ensureVisible(publishBtn);
        await tester.tap(publishBtn);
        await tester.pumpAndSettle();

        expect(updatedItem, isNotNull);
        expect(updatedItem!.title, 'Updated Almond French');

        // Delete existing look with confirmation dialog
        final deleteBtn =
            find.byKey(const Key('my_look_delete_look_existing_1'));
        await tester.ensureVisible(deleteBtn);
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();

        await tester
            .tap(find.byKey(const Key('portfolio_confirm_delete_button')));
        await tester.pumpAndSettle();

        expect(deletedId, 'look_existing_1');
        expect(repo.itemsForTech('tech_wave_a'), hasLength(1));
      },
    );
  });
}
