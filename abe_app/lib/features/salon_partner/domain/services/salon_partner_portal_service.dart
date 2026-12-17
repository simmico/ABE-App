import '../../../../core/config/brand_config.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../booking/domain/models/booking_venue_models.dart';
import '../../../booking/domain/services/booking_calculator_service.dart';
import '../../../venue/domain/models/commercial_venue.dart';

/// Salon Partner "Empty Chair" Portal service for commercial salons in CPT and JHB.
class SalonPartnerPortalService {
  SalonPartnerPortalService({
    List<PartnerSalonChairSlot>? seedSlots,
  }) {
    final seed = seedSlots ?? _buildDefaultSlots();
    for (final slot in seed) {
      _slots[slot.slotId] = slot;
    }
  }

  final Map<String, PartnerSalonChairSlot> _slots =
      <String, PartnerSalonChairSlot>{};
  final Map<String, int> _chairBookingsCount = <String, int>{
    'chair_cpt_claremont_am': 4,
    'chair_jhb_bryanston_am': 3,
  };

  List<PartnerSalonChairSlot> getSlotsForCity(String cityFilter) {
    final clean = cityFilter.trim().toUpperCase();
    return _slots.values
        .where((s) => clean == 'ALL' || s.city == clean)
        .toList();
  }

  int bookingsCountForSlot(String slotId) => _chairBookingsCount[slotId] ?? 0;

  /// Calculates the pro-rated chair-use fee in ZAR cents in 30-minute blocks.
  int calculateProRatedChairFeeCents({
    required int hourlyChairRateCents,
    required int durationMinutes,
  }) {
    if (hourlyChairRateCents < 0 ||
        hourlyChairRateCents > BrandConfig.maxHourlyChairRateCents) {
      throw ArgumentError.value(
        hourlyChairRateCents,
        'hourlyChairRateCents',
        'Hourly chair rate must be between 0 and ${BrandConfig.maxHourlyChairRateCents} cents.',
      );
    }
    if (durationMinutes <= 0) {
      throw ArgumentError.value(
        durationMinutes,
        'durationMinutes',
        'Duration must be positive.',
      );
    }
    final billedHalfHourBlocks = (durationMinutes + 29) ~/ 30;
    return ((billedHalfHourBlocks * hourlyChairRateCents) / 2).round();
  }

  /// Checks the 35% chair-fee cap (`chairFee <= 35% of lookPrice`).
  bool isChairFeeCompliantForLook({
    required int lookPriceCents,
    required int hourlyChairRateCents,
    required int durationMinutes,
  }) {
    final chairFeeCents = calculateProRatedChairFeeCents(
      hourlyChairRateCents: hourlyChairRateCents,
      durationMinutes: durationMinutes,
    );
    return BookingCalculatorService.isChairFeeCompliant(
      lookPriceCents,
      chairFeeCents,
    );
  }

  /// Returns the minimum look price in ZAR needed for a 35%-compliant booking.
  int minimumCompliantLookPriceZar({
    required int hourlyChairRateCents,
    required int durationMinutes,
  }) {
    final chairFeeCents = calculateProRatedChairFeeCents(
      hourlyChairRateCents: hourlyChairRateCents,
      durationMinutes: durationMinutes,
    );
    final minCents =
        BookingCalculatorService.minimumCompliantLookPriceCents(chairFeeCents);
    return (minCents / 100).ceil().clamp(BrandConfig.minBasePriceZar, 1000000);
  }

  int get totalGuaranteedChairRevenueZar {
    var total = 0;
    for (final slot in _slots.values) {
      total += slot.chairFeeZar * bookingsCountForSlot(slot.slotId);
    }
    return total;
  }

  /// Builds an updated [CommercialVenue] respecting `firestore.rules` locks:
  /// when `baseVenue.isVerified == true`, immutable identity and rate fields
  /// (`name`, `city`, `address`, `type`, `hourlyChairRateCents`, `isVerified`,
  /// `bankDetailsVerified`) remain untouched and only operating fields update.
  CommercialVenue buildWhitelistedVenueUpdate({
    required CommercialVenue baseVenue,
    required String name,
    required String city,
    required String address,
    required int hourlyChairRateCents,
    required String operatingHours,
    required int chairCount,
    required int abeChairAllocation,
  }) {
    final validAllocation = abeChairAllocation.clamp(0, chairCount);
    if (baseVenue.isVerified) {
      return CommercialVenue(
        id: baseVenue.id,
        name: baseVenue.name,
        city: baseVenue.city,
        suburb: baseVenue.suburb,
        address: baseVenue.address,
        type: baseVenue.type,
        isVerified: baseVenue.isVerified,
        hourlyChairRateCents: baseVenue.hourlyChairRateCents,
        addendumAccepted: baseVenue.addendumAccepted,
        addendumAcceptedAtIso: baseVenue.addendumAcceptedAtIso,
        addendumVersion: baseVenue.addendumVersion,
        receptionCheckInReady: baseVenue.receptionCheckInReady,
        bankDetailsVerified: baseVenue.bankDetailsVerified,
        latitude: baseVenue.latitude,
        longitude: baseVenue.longitude,
        operatingHours: operatingHours,
        chairCount: chairCount,
        abeChairAllocation: validAllocation,
      );
    }
    return CommercialVenue(
      id: baseVenue.id,
      name: name,
      city: city,
      suburb: baseVenue.suburb,
      address: address,
      type: baseVenue.type,
      isVerified: false,
      hourlyChairRateCents: hourlyChairRateCents.clamp(
        0,
        BrandConfig.maxHourlyChairRateCents,
      ),
      addendumAccepted: baseVenue.addendumAccepted,
      addendumAcceptedAtIso: baseVenue.addendumAcceptedAtIso,
      addendumVersion: baseVenue.addendumVersion,
      receptionCheckInReady: baseVenue.receptionCheckInReady,
      bankDetailsVerified: baseVenue.bankDetailsVerified,
      latitude: baseVenue.latitude,
      longitude: baseVenue.longitude,
      operatingHours: operatingHours,
      chairCount: chairCount,
      abeChairAllocation: validAllocation,
    );
  }

  /// Syncs updated venue details and hourly rate into matching chair slots.
  void syncVenueSlots({
    required String venueId,
    required String venueName,
    required String city,
    required String address,
    required int hourlyChairRateCents,
    String? windowLabel,
  }) {
    for (final entry in _slots.entries.toList()) {
      final slot = entry.value;
      if (slot.venueId != venueId) continue;
      _slots[entry.key] = PartnerSalonChairSlot(
        slotId: slot.slotId,
        venueId: slot.venueId,
        venueName: venueName,
        city: city,
        suburb: slot.suburb,
        address: address,
        hourlyChairRateCents: hourlyChairRateCents,
        windowLabel: windowLabel ?? slot.windowLabel,
        isAvailable: slot.isAvailable,
      );
    }
  }

  PartnerSalonChairSlot publishEmptyChairSlot({
    required String slotId,
    required String venueId,
    required String venueName,
    required String city,
    required String suburb,
    required String address,
    int? chairFeeZar,
    int? hourlyChairRateCents,
    required String windowLabel,
  }) {
    final cleanVenueName = InputSanitiser.sanitiseText(venueName, maxLength: 120);
    final cleanSuburb = InputSanitiser.sanitiseText(suburb, maxLength: 80);
    final cleanWindow = InputSanitiser.sanitiseText(windowLabel, maxLength: 120);
    if (cleanVenueName.isEmpty || cleanSuburb.isEmpty || cleanWindow.isEmpty) {
      throw ArgumentError(
        'Commercial venue name, suburb, and quiet window are required.',
      );
    }
    final int resolvedRateCents;
    if (hourlyChairRateCents != null) {
      resolvedRateCents = InputSanitiser.requireNonNegativeInt(
        hourlyChairRateCents,
        fieldName: 'hourlyChairRateCents',
        strictlyPositive: true,
      );
    } else if (chairFeeZar != null) {
      resolvedRateCents = InputSanitiser.requireNonNegativeInt(
            chairFeeZar,
            fieldName: 'chairFeeZar',
            strictlyPositive: true,
          ) *
          100;
    } else {
      throw ArgumentError(
        'An hourly chair-use rate (hourlyChairRateCents or chairFeeZar) is required.',
      );
    }
    if (resolvedRateCents > BrandConfig.maxHourlyChairRateCents) {
      throw ArgumentError.value(
        resolvedRateCents,
        'hourlyChairRateCents',
        'Hourly chair rate must not exceed R${BrandConfig.maxHourlyChairRateCents ~/ 100}/hr.',
      );
    }
    final cleanAddress = InputSanitiser.sanitiseText(address, maxLength: 240);
    if (cleanAddress.isEmpty ||
        RegExp(
          r'\b(house\s*call|home\s*visit|residential|client\s*home|private\s*residence)\b',
          caseSensitive: false,
        ).hasMatch(cleanAddress)) {
      throw ArgumentError(
        'Strict Venue-Only Policy: only commercial salon addresses are accepted.',
      );
    }

    final slot = PartnerSalonChairSlot(
      slotId: slotId,
      venueId: venueId,
      venueName: cleanVenueName,
      city: city,
      suburb: cleanSuburb,
      address: cleanAddress,
      hourlyChairRateCents: resolvedRateCents,
      windowLabel: cleanWindow,
      isAvailable: true,
    );
    _slots[slot.slotId] = slot;
    return slot;
  }

  PartnerSalonChairSlot toggleSlotAvailability(
    String slotId, {
    required bool isAvailable,
  }) {
    final cleanId = InputSanitiser.sanitiseText(slotId, maxLength: 128);
    final existing = _slots[cleanId];
    if (existing == null) {
      throw StateError('Chair slot $cleanId not found.');
    }
    final updated = PartnerSalonChairSlot(
      slotId: existing.slotId,
      venueId: existing.venueId,
      venueName: existing.venueName,
      city: existing.city,
      suburb: existing.suburb,
      address: existing.address,
      hourlyChairRateCents: existing.hourlyChairRateCents,
      windowLabel: existing.windowLabel,
      isAvailable: isAvailable,
    );
    _slots[cleanId] = updated;
    return updated;
  }

  static List<PartnerSalonChairSlot> _buildDefaultSlots() {
    return <PartnerSalonChairSlot>[
      PartnerSalonChairSlot(
        slotId: 'chair_cpt_claremont_am',
        venueId: 'venue_cpt_claremont_02',
        venueName: 'Cavendish Lane Nail Bar',
        city: 'CPT',
        suburb: 'Claremont',
        address: '14 Cavendish Street, Claremont, Cape Town',
        hourlyChairRateCents: 8000,
        windowLabel: 'Tue & Wed • 09:00 to 13:00',
        isAvailable: true,
      ),
      PartnerSalonChairSlot(
        slotId: 'chair_jhb_bryanston_am',
        venueId: 'venue_jhb_bryanston_02',
        venueName: 'Champagne Beauty Collective',
        city: 'JHB',
        suburb: 'Bryanston',
        address: '74 Sloane Street, Bryanston, Johannesburg',
        hourlyChairRateCents: 9000,
        windowLabel: 'Mon to Thu • 10:00 to 14:00',
        isAvailable: true,
      ),
    ];
  }
}
