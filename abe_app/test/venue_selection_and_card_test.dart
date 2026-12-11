import 'package:abe_app/features/booking/domain/models/booking_venue_models.dart';
import 'package:abe_app/features/booking/domain/services/venue_selection_service.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  final service = VenueSelectionService();

  group('VenueSelectionService Strict Venue-Only Policy Tests', () {
    test('builds valid booking payload for verified_studio', () {
      final cptStudio = service
          .listVerifiedVenues(city: 'CPT')
          .firstWhere((v) => v.type == CommercialVenueType.verifiedStudio);
      final selection = service.selectVerifiedStudio(venue: cptStudio);

      final payload = service.validateAndBuildBookingPayload(
        bookingId: 'bk_studio_01',
        clientId: 'cli_01',
        techId: 'tech_01',
        visualContractItemId: 'vc_01',
        venueSelection: selection,
        city: 'CPT',
        totalPriceZar: 450,
        totalDurationMinutes: 90,
        scheduledAt: DateTime(2026, 11, 20, 10, 0),
      );

      final json = payload.toJson();
      expect(json['venueType'], 'verified_studio');
      expect(json['venueId'], cptStudio.id);
      expect(json['verifiedStudioId'], cptStudio.id);
      expect(json['city'], 'CPT');
    });

    test('builds valid booking payload for partner_salon_chair', () {
      final jhbPartner = service
          .listVerifiedVenues(city: 'JHB')
          .firstWhere((v) => v.type == CommercialVenueType.partnerSalon);
      final chairSlot =
          service.listAvailablePartnerChairSlots(city: 'JHB').first;
      final selection = service.selectPartnerSalonChair(
        partnerSalon: jhbPartner,
        chairSlot: chairSlot,
      );

      final payload = service.validateAndBuildBookingPayload(
        bookingId: 'bk_partner_01',
        clientId: 'cli_02',
        techId: 'tech_02',
        visualContractItemId: 'vc_02',
        venueSelection: selection,
        city: 'JHB',
        totalPriceZar: 520,
        totalDurationMinutes: 105,
        scheduledAt: DateTime(2026, 11, 21, 11, 0),
      );

      final json = payload.toJson();
      expect(json['venueType'], 'partner_salon_chair');
      expect(json['venueId'], jhbPartner.id);
      expect(json['partnerSalonChairSlotId'], chairSlot.slotId);
    });

    test('rejects house_call, missing venueId, and unverified venues', () {
      expect(
        () => service.validateRawBookingPayload(<String, dynamic>{
          'venueType': 'house_call',
          'venueId': 'venue_cpt_claremont_01',
        }),
        throwsArgumentError,
      );

      expect(
        () => service.validateRawBookingPayload(<String, dynamic>{
          'venueType': 'verified_studio',
          'venueId': '',
        }),
        throwsArgumentError,
      );

      expect(
        () => service.validateRawBookingPayload(<String, dynamic>{
          'venueType': 'verified_studio',
          'venueId': 'unverified_home_salon',
          'verifiedStudioId': 'unverified_home_salon',
        }),
        throwsArgumentError,
      );

      expect(
        () => service.validateRawBookingPayload(<String, dynamic>{
          'venueType': 'verified_studio',
          'venueId': 'venue_cpt_claremont_01',
          'verifiedStudioId': 'venue_cpt_claremont_01',
          'notes': 'Client asked for a residential home visit instead',
        }),
        throwsArgumentError,
      );
    });

    test('computes 30-min block chair fees and filters compliant partner chair slots via 35% guard', () {
      final slot = PartnerSalonChairSlot(
        slotId: 'chair_test_30m',
        venueId: 'venue_cpt_seapoint_02',
        venueName: 'Alabaster Nail Bar (Partner)',
        city: 'CPT',
        suburb: 'Sea Point',
        address: '118 Regent Road, Sea Point, Cape Town',
        hourlyChairRateCents: 8000,
        windowLabel: 'Tue 09:30 - 14:30',
      );
      expect(slot.chairFeeZar, 80);
      expect(slot.calculateChairFeeCents(30), 4000);
      expect(slot.calculateChairFeeCents(45), 8000);
      expect(slot.calculateChairFeeCents(60), 8000);
      expect(slot.calculateChairFeeCents(75), 12000);

      // R250 look (90m): CPT slot R142.50 > 35% of R250 (R87.50) -> 0 compliant slots
      expect(
        service.listCompliantPartnerChairSlots(
          lookPriceCents: 25000,
          durationMinutes: 90,
          city: 'CPT',
        ),
        isEmpty,
      );

      // R500 look (90m): CPT R142.50 <= R175 (compliant), JHB R165 <= R175 (compliant)
      final cptSlots = service.listCompliantPartnerChairSlots(
        lookPriceCents: 50000,
        durationMinutes: 90,
        city: 'CPT',
      );
      expect(cptSlots, hasLength(1));
      expect(cptSlots.first.slotId, 'chair_cpt_seapoint_am');

      // R250 floor and 35% guard on validateAndBuildBookingPayload
      final cptStudio = service
          .listVerifiedVenues(city: 'CPT')
          .firstWhere((v) => v.type == CommercialVenueType.verifiedStudio);
      final selection = service.selectVerifiedStudio(venue: cptStudio);
      expect(
        () => service.validateAndBuildBookingPayload(
          bookingId: 'bk_below_floor',
          clientId: 'cli_01',
          techId: 'tech_01',
          visualContractItemId: 'vc_01',
          venueSelection: selection,
          city: 'CPT',
          totalPriceZar: 249,
          totalDurationMinutes: 60,
          scheduledAt: DateTime(2026, 11, 20, 10, 0),
        ),
        throwsArgumentError,
      );
      expect(
        () => service.validateAndBuildBookingPayload(
          bookingId: 'bk_chair_over_35',
          clientId: 'cli_01',
          techId: 'tech_01',
          visualContractItemId: 'vc_01',
          venueSelection: selection,
          city: 'CPT',
          totalPriceZar: 300,
          totalDurationMinutes: 90,
          scheduledAt: DateTime(2026, 11, 20, 10, 0),
          chairFeeCents: 10501,
        ),
        throwsArgumentError,
      );
    });
  });
}
