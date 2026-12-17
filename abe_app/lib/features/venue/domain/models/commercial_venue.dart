import '../../../../core/config/brand_config.dart';
import '../../../../core/utils/input_sanitiser.dart';

/// Allowed commercial venue classifications under the Strict Venue-Only Policy.
///
/// Residential home visits and house calls are strictly prohibited across Glossit.
enum CommercialVenueType {
  /// A verified commercial nail studio or salon where the tech works permanently.
  verifiedStudio('verified_studio', 'Verified Studio'),

  /// An independent partner salon offering idle stations ("Empty Chairs") during quiet hours.
  partnerSalon('partner_salon', 'Partner Salon Chair');

  const CommercialVenueType(this.code, this.label);

  final String code;
  final String label;

  static CommercialVenueType fromCode(String rawCode) {
    final normalised = InputSanitiser.sanitiseText(rawCode, maxLength: 64);
    for (final value in CommercialVenueType.values) {
      if (value.code == normalised) {
        return value;
      }
    }
    throw ArgumentError.value(
      rawCode,
      'rawCode',
      'Invalid venue type. Only verified_studio or partner_salon are permitted (Zero House Calls).',
    );
  }
}

/// Domain model for a verified commercial salon or studio in Cape Town (`CPT`) or Johannesburg (`JHB`).
class CommercialVenue {
  CommercialVenue({
    required String id,
    required String name,
    required String city,
    required String suburb,
    required String address,
    required this.type,
    required this.isVerified,
    num? emptyChairFeeZar,
    int? hourlyChairRateCents,
    this.addendumAccepted = false,
    String? addendumAcceptedAtIso,
    String? addendumVersion,
    this.receptionCheckInReady = false,
    this.bankDetailsVerified = false,
    double? latitude,
    double? longitude,
    String? operatingHours,
    int? chairCount,
    int? abeChairAllocation,
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        name = InputSanitiser.sanitiseText(name, maxLength: 140),
        city = InputSanitiser.validateCityCode(city),
        suburb = InputSanitiser.sanitiseText(suburb, maxLength: 100),
        address = InputSanitiser.sanitiseText(address, maxLength: 240),
        hourlyChairRateCents = _resolveHourlyChairRateCents(
          hourlyChairRateCents: hourlyChairRateCents,
          emptyChairFeeZar: emptyChairFeeZar,
        ),
        addendumAcceptedAtIso = _normaliseOptionalText(
          addendumAcceptedAtIso,
          maxLength: 64,
        ),
        addendumVersion = _normaliseOptionalText(
          addendumVersion,
          maxLength: 32,
        ),
        latitude = _validateCoordinate(latitude, min: -90, max: 90, fieldName: 'latitude'),
        longitude = _validateCoordinate(longitude, min: -180, max: 180, fieldName: 'longitude'),
        operatingHours = _normaliseOperatingHours(operatingHours),
        chairCount = chairCount != null
            ? InputSanitiser.requireNonNegativeInt(
                chairCount,
                fieldName: 'chairCount',
              )
            : null,
        abeChairAllocation = abeChairAllocation != null
            ? InputSanitiser.requireNonNegativeInt(
                abeChairAllocation,
                fieldName: 'abeChairAllocation',
              )
            : null {
    if (this.id.isEmpty) {
      throw ArgumentError('CommercialVenue.id cannot be empty.');
    }
    if (this.name.isEmpty) {
      throw ArgumentError('CommercialVenue.name cannot be empty.');
    }
    if (this.address.isEmpty) {
      throw ArgumentError('CommercialVenue.address cannot be empty.');
    }
    if (this.chairCount != null &&
        this.abeChairAllocation != null &&
        this.abeChairAllocation! > this.chairCount!) {
      throw ArgumentError.value(
        abeChairAllocation,
        'abeChairAllocation',
        'abeChairAllocation cannot exceed chairCount.',
      );
    }
    final lowerAddr =
        '${this.name} ${this.address} ${this.operatingHours ?? ''}'
            .toLowerCase();
    const forbiddenResidentialTerms = <String>[
      'house call',
      'house_call',
      'housecall',
      'home visit',
      'home_visit',
      'residential',
      'private home',
      'client address',
      'mobile tech',
    ];
    if (forbiddenResidentialTerms.any(lowerAddr.contains)) {
      throw ArgumentError(
        'Strict Venue-Only Policy violation: residential or house-call venues are prohibited.',
      );
    }
  }

  static int _resolveHourlyChairRateCents({
    required int? hourlyChairRateCents,
    required num? emptyChairFeeZar,
  }) {
    final int resolved;
    if (hourlyChairRateCents != null) {
      resolved = InputSanitiser.requireNonNegativeInt(
        hourlyChairRateCents,
        fieldName: 'hourlyChairRateCents',
      );
    } else if (emptyChairFeeZar != null) {
      final zar = InputSanitiser.requireNonNegativeInt(
        emptyChairFeeZar,
        fieldName: 'emptyChairFeeZar',
      );
      resolved = zar * 100;
    } else {
      resolved = 0;
    }
    if (resolved > BrandConfig.maxHourlyChairRateCents) {
      throw ArgumentError.value(
        resolved,
        'hourlyChairRateCents',
        'hourlyChairRateCents must be between 0 and ${BrandConfig.maxHourlyChairRateCents}.',
      );
    }
    return resolved;
  }

  static String? _normaliseOptionalText(String? raw, {required int maxLength}) {
    if (raw == null) return null;
    final clean = InputSanitiser.sanitiseText(raw, maxLength: maxLength);
    return clean.isEmpty ? null : clean;
  }

  static double? _validateCoordinate(
    double? value, {
    required double min,
    required double max,
    required String fieldName,
  }) {
    if (value == null) return null;
    if (value.isNaN || value.isInfinite || value < min || value > max) {
      throw ArgumentError.value(
        value,
        fieldName,
        '$fieldName must be a finite coordinate between $min and $max.',
      );
    }
    return value;
  }

  static String? _normaliseOperatingHours(String? raw) {
    if (raw == null) return null;
    final clean = InputSanitiser.sanitiseText(raw, maxLength: 140);
    return clean.isEmpty ? null : clean;
  }

  final String id;
  final String name;

  /// Launch city code: `'CPT'` or `'JHB'`.
  final String city;

  final String suburb;
  final String address;
  final CommercialVenueType type;
  final bool isVerified;

  /// Hourly chair-use rate in ZAR cents (0 for verified studios, 0..100000 for partner salons).
  final int hourlyChairRateCents;

  /// Backwards-compatible hourly chair fee in whole ZAR rounded from [hourlyChairRateCents].
  int get emptyChairFeeZar => (hourlyChairRateCents / 100).round();

  /// User-facing chair-use rate in whole ZAR per 30-minute block.
  int get halfHourChairRateZar => (hourlyChairRateCents / 200).round();

  final bool addendumAccepted;
  final String? addendumAcceptedAtIso;
  final String? addendumVersion;
  final bool receptionCheckInReady;
  final bool bankDetailsVerified;

  final double? latitude;
  final double? longitude;
  final String? operatingHours;
  final int? chairCount;
  final int? abeChairAllocation;

  factory CommercialVenue.fromJson(Map<String, dynamic> json) {
    final rawHourlyCents = (json['hourlyChairRateCents'] as num?)?.toInt();
    final rawLegacyFeeZar = json['emptyChairFeeZar'] as num?;
    return CommercialVenue(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      city: (json['city'] ?? 'CPT').toString(),
      suburb: (json['suburb'] ?? '').toString(),
      address: (json['address'] ?? '').toString(),
      type: CommercialVenueType.fromCode((json['type'] ?? '').toString()),
      isVerified: json['isVerified'] as bool? ?? false,
      hourlyChairRateCents: rawHourlyCents,
      emptyChairFeeZar: rawHourlyCents == null ? (rawLegacyFeeZar ?? 0) : null,
      addendumAccepted: json['addendumAccepted'] as bool? ?? false,
      addendumAcceptedAtIso: json['addendumAcceptedAtIso']?.toString(),
      addendumVersion: json['addendumVersion']?.toString(),
      receptionCheckInReady: json['receptionCheckInReady'] as bool? ?? false,
      bankDetailsVerified: json['bankDetailsVerified'] as bool? ?? false,
      latitude: (json['latitude'] as num?)?.toDouble(),
      longitude: (json['longitude'] as num?)?.toDouble(),
      operatingHours: json['operatingHours']?.toString(),
      chairCount: (json['chairCount'] as num?)?.toInt(),
      abeChairAllocation: (json['abeChairAllocation'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'city': city,
      'suburb': suburb,
      'address': address,
      'type': type.code,
      'isVerified': isVerified,
      'hourlyChairRateCents': hourlyChairRateCents,
      'emptyChairFeeZar': emptyChairFeeZar,
      'addendumAccepted': addendumAccepted,
      if (addendumAcceptedAtIso != null)
        'addendumAcceptedAtIso': addendumAcceptedAtIso,
      if (addendumVersion != null) 'addendumVersion': addendumVersion,
      'receptionCheckInReady': receptionCheckInReady,
      'bankDetailsVerified': bankDetailsVerified,
      if (latitude != null && longitude != null) ...<String, dynamic>{
        'latitude': latitude,
        'longitude': longitude,
      },
      if (operatingHours != null && operatingHours!.isNotEmpty)
        'operatingHours': operatingHours,
      if (chairCount != null) 'chairCount': chairCount,
      if (abeChairAllocation != null) 'abeChairAllocation': abeChairAllocation,
    };
  }
}
