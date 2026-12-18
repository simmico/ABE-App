import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/booking/domain/models/booking_venue_models.dart';
import 'package:abe_app/features/booking/presentation/screens/client_bookings_screen.dart';
import 'package:abe_app/features/portfolio/data/repositories/visual_contract_repository.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/profile/presentation/screens/account_profile_screen.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:abe_app/main.dart';

void main() {
  group('Firestore Hydration & Rules Payload Tests', () {
    test('buildBookingFirestorePayload outputs only firestore.rules allowed keys', () {
      const allowedKeys = <String>{
        'id',
        'clientId',
        'techId',
        'visualContractItemId',
        'venueType',
        'venueId',
        'verifiedStudioId',
        'partnerSalonChairSlotId',
        'city',
        'status',
        'totalPriceZar',
        'totalDurationMinutes',
        'selectedModifierIds',
        'scheduledAtIso',
        'venueName',
        'venueAddress',
      };

      const payload = ValidatedBookingPayload(
        id: 'bk_live_01',
        clientId: 'uid_client_1',
        techId: 'uid_tech_1',
        visualContractItemId: 'vc_cpt_01',
        venueType: BookingVenueType.verifiedStudio,
        venueId: 'venue_cpt_seapoint_01',
        verifiedStudioId: 'venue_cpt_seapoint_01',
        city: 'CPT',
        status: 'confirmed',
        totalPriceZar: 450,
        totalDurationMinutes: 90,
        scheduledAtIso: '2026-12-10T12:00:00Z',
        selectedModifierIds: <String>['mod_soak_off'],
      );

      final map = FirebaseBackendService.buildBookingFirestorePayload(
        payload,
        venueName: 'Atelier Rose Studio, Sea Point',
        venueAddress: '142 Regent Road, Sea Point, Cape Town',
      );

      expect(map.keys.every(allowedKeys.contains), isTrue);
      expect(map['id'], 'bk_live_01');
      expect(map['verifiedStudioId'], 'venue_cpt_seapoint_01');
      expect(map['venueName'], 'Atelier Rose Studio, Sea Point');
      expect(map.containsKey('bookingId'), isFalse);
      expect(map.containsKey('updatedAt'), isFalse);
    });

    test('bookingFromFirestoreDoc maps status, look title, and partner chair metadata', () {
      final look = VisualContractItem(
        id: 'vc_live_01',
        techId: 'tech_live_01',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.abe.co.za/cpt/live_look.jpg',
        title: 'Rose Quartz Almond Gel',
        basePriceZar: 480,
        baseDurationMinutes: 90,
        city: 'CPT',
        venueId: 'venue_cpt_02',
        venueName: 'Cavendish Lane Nail Bar',
        venueType: CommercialVenueType.partnerSalon,
      );
      final venue = CommercialVenue(
        id: 'venue_cpt_02',
        name: 'Cavendish Lane Nail Bar',
        city: 'CPT',
        suburb: 'Claremont',
        address: '18 Dreyer Street, Claremont, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        emptyChairFeeZar: 65,
      );

      final summary = FirebaseBackendService.bookingFromFirestoreDoc(
        docId: 'bk_live_99',
        data: <String, dynamic>{
          'id': 'bk_live_99',
          'clientId': 'client_1',
          'techId': 'tech_live_01',
          'visualContractItemId': 'vc_live_01',
          'venueType': 'partner_salon_chair',
          'venueId': 'venue_cpt_02',
          'city': 'CPT',
          'status': 'cancelled_by_client',
          'totalPriceZar': 540,
          'totalDurationMinutes': 105,
          'scheduledAtIso': '2026-12-12T10:30:00Z',
        },
        knownLooks: <VisualContractItem>[look],
        knownVenues: <CommercialVenue>[venue],
        defaultClientName: 'Aqeelah',
      );

      expect(summary, isNotNull);
      expect(summary!.lookTitle, 'Rose Quartz Almond Gel');
      expect(summary.techName, 'Nadia Jacobs');
      expect(summary.venueName, 'Cavendish Lane Nail Bar');
      expect(summary.stage, BookingLifecycleStage.cancelledByClient);
      expect(summary.isPartnerChair, isTrue);
      expect(summary.chairFeeZar, 65);

      final malformed = FirebaseBackendService.bookingFromFirestoreDoc(
        docId: 'bk_bad',
        data: const <String, dynamic>{'id': 'bk_bad', 'totalPriceZar': 0},
      );
      expect(malformed, isNull);
    });

    test('VisualContractRepository.hydrateFromBackend honours live data and demo fallback toggle', () {
      final repo = VisualContractRepository();

      // Empty Firestore + fallback disabled => empty live-only state.
      repo.hydrateFromBackend(
        liveItems: const <VisualContractItem>[],
        liveVenues: const <CommercialVenue>[],
        fallbackToDemoSeed: false,
      );
      expect(repo.items, isEmpty);
      expect(repo.verifiedVenues, isEmpty);

      // Empty Firestore + fallback enabled => restores demo seed data.
      repo.hydrateFromBackend(
        liveItems: const <VisualContractItem>[],
        liveVenues: const <CommercialVenue>[],
        fallbackToDemoSeed: true,
      );
      expect(repo.items, isNotEmpty);
      expect(repo.verifiedVenues, isNotEmpty);

      // Live Firestore data always takes priority over demo seed data.
      final liveVenue = CommercialVenue(
        id: 'venue_live_cpt_01',
        name: 'Kloof Street Nail Atelier',
        city: 'CPT',
        suburb: 'Gardens',
        address: '88 Kloof Street, Gardens, Cape Town',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
      );
      final liveLook = VisualContractItem(
        id: 'vc_live_cpt_01',
        techId: 'tech_live_01',
        techDisplayName: 'Sasha',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.abe.co.za/cpt/kloof_biab.jpg',
        title: 'Milky Rose BIAB Overlay',
        basePriceZar: 420,
        baseDurationMinutes: 75,
        city: 'CPT',
        venueId: liveVenue.id,
        venueName: liveVenue.name,
        venueType: liveVenue.type,
      );
      repo.hydrateFromBackend(
        liveItems: <VisualContractItem>[liveLook],
        liveVenues: <CommercialVenue>[liveVenue],
        fallbackToDemoSeed: true,
      );
      expect(repo.items.length, 1);
      expect(repo.items.first.id, 'vc_live_cpt_01');
      expect(repo.verifiedVenues.length, 1);
      expect(repo.verifiedVenues.first.id, 'venue_live_cpt_01');
    });

    testWidgets('Dev switcher toggles Demo Seed Fallback cleanly', (tester) async {
      await tester.pumpWidget(
        const AbeApp(allowDevSwitcher: true, bypassAuthForTesting: true),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('dev_switch_view_button')));
      await tester.pumpAndSettle();

      final switcherScrollable = find.descendant(
        of: find.byType(DevRoleSwitcherScreen),
        matching: find.byType(Scrollable),
      );
      final toggle = find.byKey(const Key('dev_demo_fallback_switch'));
      await tester.scrollUntilVisible(
        toggle,
        120,
        scrollable: switcherScrollable,
      );
      expect(toggle, findsOneWidget);

      await tester.tap(toggle);
      await tester.pumpAndSettle();

      // Re-open switcher and verify toggle persisted in off state.
      await tester.tap(find.byKey(const Key('dev_switch_view_button')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(
        toggle,
        120,
        scrollable: switcherScrollable,
      );
      expect(
        find.text('Live Firestore only (hides demo seed data).'),
        findsOneWidget,
      );

      // Dismiss switcher and verify demo bookings are also cleared when fallback is off.
      Navigator.of(tester.element(find.byType(DevRoleSwitcherScreen))).pop();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Bookings'));
      await tester.pumpAndSettle();
      expect(find.text('No Appointments Yet'), findsOneWidget);
    });

    test('createUserProfile vs updateUserProfile payloads enforce rules-safe field isolation', () {
      final createPayload = FirebaseBackendService.buildCreateUserProfilePayload(
        uid: 'uid_tech_01',
        fullName: 'Nadia <script>xss()</script> Jacobs \u2014 CPT',
        email: 'nadia@glossit.co.za',
        roleCode: 'tech',
        city: 'JHB',
        phone: '+27 82 555 0101',
        bio: 'Structured BIAB specialist.',
      );

      expect(createPayload['id'], 'uid_tech_01');
      expect(createPayload['uacGroupId'], 'tech');
      expect(createPayload['city'], 'JHB');
      expect(createPayload['permissions'], const <String>[]);
      expect(createPayload['isActive'], isTrue);
      expect(createPayload['walletBalanceZar'], 0);
      expect(createPayload['phone'], '+27 82 555 0101');
      expect(createPayload['bio'], 'Structured BIAB specialist.');
      expect((createPayload['name'] as String).contains('<script'), isFalse);
      expect((createPayload['name'] as String).contains('\u2014'), isFalse);

      final salonCreate = FirebaseBackendService.buildCreateUserProfilePayload(
        uid: 'uid_salon_01',
        fullName: 'Atelier Rose',
        email: 'owner@glossit.co.za',
        roleCode: 'salonPartner',
        city: 'CPT',
      );
      expect(salonCreate['uacGroupId'], 'salon_partner');
      expect(salonCreate.containsKey('phone'), isFalse);
      expect(salonCreate.containsKey('bio'), isFalse);

      final updatePayload = FirebaseBackendService.buildUpdateUserProfilePayload(
        fullName: 'Nadia Jacobs',
        email: 'nadia.new@glossit.co.za',
        city: 'CPT',
        phone: '+27 82 555 0199',
        bio: 'Updated bio \u2014 Sea Point.',
      );

      expect(
        updatePayload.keys.toSet(),
        equals(<String>{'name', 'email', 'city', 'phone', 'bio'}),
      );
      expect(updatePayload.containsKey('uacGroupId'), isFalse);
      expect(updatePayload.containsKey('permissions'), isFalse);
      expect(updatePayload.containsKey('isActive'), isFalse);
      expect(updatePayload.containsKey('walletBalanceZar'), isFalse);
      expect(updatePayload.containsKey('cancellationStrikesLast90Days'), isFalse);
      expect(updatePayload.containsKey('noShowStrikesLast90Days'), isFalse);
      expect(updatePayload.containsKey('promoRestricted'), isFalse);
      expect((updatePayload['bio'] as String).contains('\u2014'), isFalse);
    });

    test('saveTechProfileSettings payload persists preferredVenueIds, defaultExtras and bio without clobbering protected fields', () {
      final settingsPayload =
          FirebaseBackendService.buildTechProfileSettingsPayload(
        preferredVenueIds: <String>[
          'venue_1',
          'venue_2',
          '   ',
          'venue_3',
          'venue_4',
          'venue_5',
          'venue_6_ignored',
        ],
        defaultExtras: <TechExtraOption>[
          TechExtraOption(
            id: 'mod_chrome',
            name: 'Full-Set French / Chrome',
            additionalPriceZar: 100,
            additionalDurationMinutes: 30,
          ),
        ],
        bio: 'Clean cuticle prep and structured builder gel.',
      );

      expect(
        settingsPayload['preferredVenueIds'],
        equals(<String>['venue_1', 'venue_2', 'venue_3', 'venue_4', 'venue_5']),
      );
      expect(settingsPayload['defaultExtras'], hasLength(1));
      expect(
        (settingsPayload['defaultExtras'] as List<dynamic>).first,
        equals(<String, dynamic>{
          'id': 'mod_chrome',
          'name': 'Full-Set French / Chrome',
          'additionalPriceZar': 100,
          'additionalDurationMinutes': 30,
        }),
      );
      expect(
        settingsPayload['bio'],
        'Clean cuticle prep and structured builder gel.',
      );
      expect(settingsPayload.containsKey('tierBadge'), isFalse);
      expect(settingsPayload.containsKey('isApproved'), isFalse);
      expect(settingsPayload.containsKey('isSuspended'), isFalse);

      final profile = TechProfile(
        userId: 'tech_cpt_01',
        displayName: 'Nadia Jacobs',
        tierBadge: TechTierBadge.certifiedPro,
        verifiedStudioId: 'venue_1',
        city: 'CPT',
        defaultExtras: <TechExtraOption>[
          TechExtraOption(
            id: 'mod_chrome',
            name: 'Full-Set French / Chrome',
            additionalPriceZar: 100,
            additionalDurationMinutes: 30,
          ),
        ],
      );
      final legacyPayload =
          FirebaseBackendService.buildTechProfileFirestorePayload(profile);
      expect(legacyPayload['defaultExtras'], isList);
      expect(legacyPayload['defaultExtras'], hasLength(1));

      final emptyExtrasProfile = TechProfile(
        userId: 'tech_cpt_02',
        displayName: 'Nadia Jacobs',
        tierBadge: TechTierBadge.certifiedPro,
        verifiedStudioId: 'venue_1',
        city: 'CPT',
      );
      final emptyExtrasPayload =
          FirebaseBackendService.buildTechProfileFirestorePayload(
            emptyExtrasProfile,
          );
      expect(emptyExtrasPayload.containsKey('defaultExtras'), isFalse);
    });

    test('normaliseCommercialVenueData maps hourlyChairRateCents and emptyChairFeeZar bidirectionally', () {
      final fromHourly = FirebaseBackendService.normaliseCommercialVenueData(
        <String, dynamic>{
          'name': 'Cavendish Salon',
          'hourlyChairRateCents': 8500,
        },
        docId: 'venue_cpt_03',
      );
      expect(fromHourly['id'], 'venue_cpt_03');
      expect(fromHourly['hourlyChairRateCents'], 8500);
      expect(fromHourly['emptyChairFeeZar'], 85);

      final fromLegacyZar = FirebaseBackendService.normaliseCommercialVenueData(
        <String, dynamic>{
          'id': 'venue_jhb_01',
          'emptyChairFeeZar': 70,
        },
      );
      expect(fromLegacyZar['hourlyChairRateCents'], 7000);
      expect(fromLegacyZar['emptyChairFeeZar'], 70);

      final parsedVenue = CommercialVenue.fromJson(<String, dynamic>{
        ...fromHourly,
        'city': 'CPT',
        'suburb': 'Claremont',
        'address': '18 Dreyer Street, Claremont',
        'type': 'partner_salon',
        'isVerified': true,
      });
      expect(parsedVenue.emptyChairFeeZar, 85);
    });

    test('FirebaseWriteResult propagates Firestore errors and validates inputs instead of swallowing failures', () async {
      final service = FirebaseBackendService.instance;

      final okResult = await service.runFirestoreWrite(
        () async {},
        fallbackErrorMessage: 'fallback',
      );
      expect(okResult.success, isTrue);
      expect(okResult.errorMessage, isNull);

      final deniedResult = await service.runFirestoreWrite(
        () async => throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'permission-denied',
        ),
        fallbackErrorMessage: 'fallback',
      );
      expect(deniedResult.success, isFalse);
      expect(deniedResult.errorMessage, contains('Permission denied'));

      final unavailableResult = await service.runFirestoreWrite(
        () async => throw FirebaseException(
          plugin: 'cloud_firestore',
          code: 'unavailable',
        ),
        fallbackErrorMessage: 'fallback',
      );
      expect(unavailableResult.success, isFalse);
      expect(unavailableResult.errorMessage, contains('temporarily unavailable'));

      final genericResult = await service.runFirestoreWrite(
        () async => throw StateError('boom'),
        fallbackErrorMessage: 'Could not complete Firestore write.',
      );
      expect(genericResult.success, isFalse);
      expect(
        genericResult.errorMessage,
        'Could not complete Firestore write.',
      );

      expect(
        (await service.createUserProfile(
          uid: '  ',
          fullName: 'Test',
          email: 'test@glossit.co.za',
          roleCode: 'client',
          city: 'CPT',
        )).success,
        isFalse,
      );
      expect(
        (await service.updateUserProfile(uid: 'uid_1')).success,
        isFalse,
      );
      expect(
        (await service.saveTechProfileSettings(userId: 'tech_1')).success,
        isFalse,
      );
      expect(
        (await service.saveFcmToken(uid: ' ', fcmToken: 'tok')).success,
        isFalse,
      );
      expect(
        (await service.updateBookingStatus(bookingId: '', status: 'confirmed'))
            .success,
        isFalse,
      );

      // Offline/uninitialised test runs return FirebaseWriteResult(success: true)
      // for valid payloads across all write methods.
      expect(
        (await service.createUserProfile(
          uid: 'uid_1',
          fullName: 'Aqeelah',
          email: 'aqeelah@glossit.co.za',
          roleCode: 'client',
          city: 'CPT',
        )).success,
        isTrue,
      );
      expect(
        (await service.updateUserProfile(
          uid: 'uid_1',
          fullName: 'Aqeelah Updated',
        )).success,
        isTrue,
      );
      expect(
        (await service.saveUserProfile(
          uid: 'uid_1',
          fullName: 'Aqeelah',
          email: 'aqeelah@glossit.co.za',
          roleCode: 'client',
          city: 'CPT',
        )).success,
        isTrue,
      );
      expect(
        (await service.saveTechProfileSettings(
          userId: 'tech_1',
          bio: 'BIAB artist',
        )).success,
        isTrue,
      );
      expect(
        (await service.saveFcmToken(
          uid: 'uid_1',
          fcmToken: 'tok_1',
          bookingRemindersEnabled: true,
        )).success,
        isTrue,
      );
      expect(
        (await service.updateBookingStatus(
          bookingId: 'bk_1',
          status: 'confirmed',
        )).success,
        isTrue,
      );
    });
  });
}
