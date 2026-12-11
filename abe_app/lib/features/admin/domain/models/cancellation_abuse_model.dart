import '../../../../core/utils/input_sanitiser.dart';

/// Client / Artist cancellation strike & 15-minute no-show cutoff review item.
class CancellationAbuseRecord {
  CancellationAbuseRecord({
    required String id,
    required String userId,
    required String displayName,
    required String role,
    required String city,
    int cancellationStrikesLast90Days = 0,
    int noShowStrikesLast90Days = 0,
    this.promoRestricted = false,
    String? latestBookingId,
    String? bookingStatus,
    String? scheduledAtIso,
    String? notes,
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        userId = InputSanitiser.sanitiseText(userId, maxLength: 128),
        displayName = InputSanitiser.sanitiseText(displayName, maxLength: 120),
        role = InputSanitiser.sanitiseText(role, maxLength: 32),
        city = InputSanitiser.validateCityCode(city),
        cancellationStrikesLast90Days = InputSanitiser.requireNonNegativeInt(
          cancellationStrikesLast90Days,
          fieldName: 'cancellationStrikesLast90Days',
        ),
        noShowStrikesLast90Days = InputSanitiser.requireNonNegativeInt(
          noShowStrikesLast90Days,
          fieldName: 'noShowStrikesLast90Days',
        ),
        latestBookingId = latestBookingId != null
            ? InputSanitiser.sanitiseText(latestBookingId, maxLength: 128)
            : null,
        bookingStatus = bookingStatus != null
            ? InputSanitiser.sanitiseText(bookingStatus, maxLength: 40)
            : null,
        scheduledAtIso = scheduledAtIso != null
            ? InputSanitiser.sanitiseText(scheduledAtIso, maxLength: 64)
            : null,
        notes = notes != null
            ? InputSanitiser.sanitiseText(notes, maxLength: 400)
            : null;

  final String id;
  final String userId;
  final String displayName;
  final String role;
  final String city;
  final int cancellationStrikesLast90Days;
  final int noShowStrikesLast90Days;
  final bool promoRestricted;
  final String? latestBookingId;
  final String? bookingStatus;
  final String? scheduledAtIso;
  final String? notes;

  bool get isNoShowReview => bookingStatus == 'no_show_review';

  CancellationAbuseRecord copyWith({
    bool? promoRestricted,
    String? bookingStatus,
    String? notes,
  }) {
    return CancellationAbuseRecord(
      id: id,
      userId: userId,
      displayName: displayName,
      role: role,
      city: city,
      cancellationStrikesLast90Days: cancellationStrikesLast90Days,
      noShowStrikesLast90Days: noShowStrikesLast90Days,
      promoRestricted: promoRestricted ?? this.promoRestricted,
      latestBookingId: latestBookingId,
      bookingStatus: bookingStatus ?? this.bookingStatus,
      scheduledAtIso: scheduledAtIso,
      notes: notes ?? this.notes,
    );
  }
}

/// Incoming Founding Nail Artist onboarding application from `tech_onboarding_applications/{id}`.
class TechOnboardingApplicationRecord {
  TechOnboardingApplicationRecord({
    required String id,
    required String fullName,
    required String instagramHandle,
    required String email,
    required String phone,
    required String city,
    required String venueType,
    required String venueName,
    required String venueAddress,
    required String specialty,
    required String basePriceRangeZar,
    String status = 'pending_aqeelah_review',
    required String createdAtIso,
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        fullName = InputSanitiser.sanitiseText(fullName, maxLength: 120),
        instagramHandle =
            InputSanitiser.sanitiseText(instagramHandle, maxLength: 80),
        email = InputSanitiser.sanitiseText(email, maxLength: 160),
        phone = InputSanitiser.sanitiseText(phone, maxLength: 32),
        city = InputSanitiser.validateCityCode(city),
        venueType = InputSanitiser.sanitiseText(venueType, maxLength: 40),
        venueName = InputSanitiser.sanitiseText(venueName, maxLength: 140),
        venueAddress =
            InputSanitiser.sanitiseText(venueAddress, maxLength: 240),
        specialty = InputSanitiser.sanitiseText(specialty, maxLength: 140),
        basePriceRangeZar =
            InputSanitiser.sanitiseText(basePriceRangeZar, maxLength: 40),
        status = InputSanitiser.sanitiseText(status, maxLength: 40),
        createdAtIso = InputSanitiser.sanitiseText(createdAtIso, maxLength: 64);

  final String id;
  final String fullName;
  final String instagramHandle;
  final String email;
  final String phone;
  final String city;
  final String venueType;
  final String venueName;
  final String venueAddress;
  final String specialty;
  final String basePriceRangeZar;
  final String status;
  final String createdAtIso;

  TechOnboardingApplicationRecord copyWith({String? status}) {
    return TechOnboardingApplicationRecord(
      id: id,
      fullName: fullName,
      instagramHandle: instagramHandle,
      email: email,
      phone: phone,
      city: city,
      venueType: venueType,
      venueName: venueName,
      venueAddress: venueAddress,
      specialty: specialty,
      basePriceRangeZar: basePriceRangeZar,
      status: status ?? this.status,
      createdAtIso: createdAtIso,
    );
  }

  factory TechOnboardingApplicationRecord.fromJson(Map<String, dynamic> json) {
    return TechOnboardingApplicationRecord(
      id: (json['id'] ?? '').toString(),
      fullName: (json['fullName'] ?? '').toString(),
      instagramHandle: (json['instagramHandle'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      city: (json['city'] ?? 'CPT').toString(),
      venueType: (json['venueType'] ?? 'verified_studio').toString(),
      venueName: (json['venueName'] ?? '').toString(),
      venueAddress: (json['venueAddress'] ?? '').toString(),
      specialty: (json['specialty'] ?? '').toString(),
      basePriceRangeZar: (json['basePriceRangeZar'] ?? 'R350 - R550').toString(),
      status: (json['status'] ?? 'pending_aqeelah_review').toString(),
      createdAtIso: (json['createdAtIso'] ?? '').toString(),
    );
  }
}
