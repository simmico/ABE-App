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
      await tester.pumpWidget(const AbeApp());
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
    });
  });
}
