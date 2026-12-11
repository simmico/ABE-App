import '../../../../core/config/brand_config.dart';
import '../../../../core/utils/input_sanitiser.dart';

/// 1-page Partner Salon Addendum & Reception Check-In verification snapshot.
class SalonAddendumRecord {
  const SalonAddendumRecord({
    required this.venueId,
    required this.addendumAccepted,
    this.addendumVersion,
    this.addendumAcceptedAtIso,
    required this.receptionCheckInReady,
    required this.bankDetailsVerified,
  });

  final String venueId;
  final bool addendumAccepted;
  final String? addendumVersion;
  final String? addendumAcceptedAtIso;
  final bool receptionCheckInReady;
  final bool bankDetailsVerified;

  bool get canVerifyPartnerSalon => addendumAccepted && receptionCheckInReady;
}

/// Incoming Partner Salon onboarding application from `salon_partner_applications/{id}`.
class SalonPartnerApplicationRecord {
  SalonPartnerApplicationRecord({
    required String id,
    required String salonName,
    required String ownerName,
    required String email,
    required String phone,
    required String city,
    required String suburb,
    required String streetAddress,
    required int availableChairs,
    required String quietDaysWindow,
    required int suggestedChairFeeZar,
    String status = 'pending_verification',
    required String createdAtIso,
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        salonName = InputSanitiser.sanitiseText(salonName, maxLength: 140),
        ownerName = InputSanitiser.sanitiseText(ownerName, maxLength: 120),
        email = InputSanitiser.sanitiseText(email, maxLength: 160),
        phone = InputSanitiser.sanitiseText(phone, maxLength: 32),
        city = InputSanitiser.validateCityCode(city),
        suburb = InputSanitiser.sanitiseText(suburb, maxLength: 100),
        streetAddress =
            InputSanitiser.sanitiseText(streetAddress, maxLength: 240),
        availableChairs = InputSanitiser.requireNonNegativeInt(
          availableChairs,
          fieldName: 'availableChairs',
          strictlyPositive: true,
        ),
        quietDaysWindow =
            InputSanitiser.sanitiseText(quietDaysWindow, maxLength: 120),
        suggestedChairFeeZar = InputSanitiser.requireNonNegativeInt(
          suggestedChairFeeZar,
          fieldName: 'suggestedChairFeeZar',
        ),
        status = InputSanitiser.sanitiseText(status, maxLength: 40),
        createdAtIso = InputSanitiser.sanitiseText(createdAtIso, maxLength: 64);

  final String id;
  final String salonName;
  final String ownerName;
  final String email;
  final String phone;
  final String city;
  final String suburb;
  final String streetAddress;
  final int availableChairs;
  final String quietDaysWindow;
  final int suggestedChairFeeZar;
  final String status;
  final String createdAtIso;

  SalonPartnerApplicationRecord copyWith({String? status}) {
    return SalonPartnerApplicationRecord(
      id: id,
      salonName: salonName,
      ownerName: ownerName,
      email: email,
      phone: phone,
      city: city,
      suburb: suburb,
      streetAddress: streetAddress,
      availableChairs: availableChairs,
      quietDaysWindow: quietDaysWindow,
      suggestedChairFeeZar: suggestedChairFeeZar,
      status: status ?? this.status,
      createdAtIso: createdAtIso,
    );
  }

  factory SalonPartnerApplicationRecord.fromJson(Map<String, dynamic> json) {
    return SalonPartnerApplicationRecord(
      id: (json['id'] ?? '').toString(),
      salonName: (json['salonName'] ?? '').toString(),
      ownerName: (json['ownerName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      city: (json['city'] ?? 'CPT').toString(),
      suburb: (json['suburb'] ?? '').toString(),
      streetAddress: (json['streetAddress'] ?? '').toString(),
      availableChairs: (json['availableChairs'] as num?)?.toInt() ?? 1,
      quietDaysWindow: (json['quietDaysWindow'] ?? '').toString(),
      suggestedChairFeeZar:
          (json['suggestedChairFeeZar'] as num?)?.toInt() ?? 0,
      status: (json['status'] ?? 'pending_verification').toString(),
      createdAtIso: (json['createdAtIso'] ?? '').toString(),
    );
  }
}

/// Live simulator output for Hourly Chair-Use Rate (30-min blocks) and 35% cap.
class ChairFeeSimulationResult {
  const ChairFeeSimulationResult({
    required this.hourlyChairRateCents,
    required this.durationMinutes,
    required this.lookPriceCents,
    required this.billedHalfHourBlocks,
    required this.chairFeeCents,
    required this.minimumCompliantLookPriceCents,
    required this.isCompliant,
    required this.isWithinRecommendedBand,
    required this.exceedsPracticalCeiling,
  });

  static const int recommendedMinHourlyCents = 6000;
  static const int recommendedMaxHourlyCents = 9500;
  static const int practicalCeilingHourlyCents = 10500;

  factory ChairFeeSimulationResult.evaluate({
    required int hourlyChairRateCents,
    required int durationMinutes,
    required int lookPriceCents,
  }) {
    final safeRate = hourlyChairRateCents < 0 ? 0 : hourlyChairRateCents;
    final safeMins = durationMinutes <= 0 ? 30 : durationMinutes;
    final safePrice = lookPriceCents <= 0 ? BrandConfig.minBasePriceCents : lookPriceCents;
    final blocks = (safeMins + 29) ~/ 30;
    final feeCents = ((blocks * safeRate) / 2).round();
    final minPriceCents = feeCents <= 0
        ? BrandConfig.minBasePriceCents
        : ((feeCents * 100) / BrandConfig.maxChairFeePercent).ceil();
    final compliant = feeCents * 100 <= safePrice * BrandConfig.maxChairFeePercent;

    return ChairFeeSimulationResult(
      hourlyChairRateCents: safeRate,
      durationMinutes: safeMins,
      lookPriceCents: safePrice,
      billedHalfHourBlocks: blocks,
      chairFeeCents: feeCents,
      minimumCompliantLookPriceCents: minPriceCents,
      isCompliant: compliant,
      isWithinRecommendedBand:
          safeRate >= recommendedMinHourlyCents &&
          safeRate <= recommendedMaxHourlyCents,
      exceedsPracticalCeiling: safeRate > practicalCeilingHourlyCents,
    );
  }

  final int hourlyChairRateCents;
  final int durationMinutes;
  final int lookPriceCents;
  final int billedHalfHourBlocks;
  final int chairFeeCents;
  final int minimumCompliantLookPriceCents;
  final bool isCompliant;
  final bool isWithinRecommendedBand;
  final bool exceedsPracticalCeiling;

  double get chairFeeSharePct =>
      lookPriceCents <= 0 ? 0 : (chairFeeCents * 100.0) / lookPriceCents;
}
