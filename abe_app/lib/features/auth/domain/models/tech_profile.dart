import '../../../../core/utils/input_sanitiser.dart';
import '../../../calendar/domain/models/calendar_models.dart';

/// Merit tier badges for Nail Technicians on ABE.
enum TechTierBadge {
  /// Entry tier upon onboarding and commercial venue verification.
  rising('rising', 'Rising Tech'),

  /// Unlocked after completing bookings with high ratings and live completion photos.
  verified('verified', 'Verified Tech'),

  /// Highest standard, unlocked via sustained performance or Aqeelah's live skill audition.
  certifiedPro('certified_pro', 'Certified Pro ★');

  const TechTierBadge(this.code, this.label);

  final String code;
  final String label;

  static TechTierBadge fromCode(String rawCode) {
    for (final badge in TechTierBadge.values) {
      if (badge.code == rawCode.trim()) {
        return badge;
      }
    }
    return TechTierBadge.rising;
  }
}

/// Optional extra configured once in a Nail Technician's profile settings
/// and automatically offered across all of their nail looks at booking time.
class TechExtraOption {
  TechExtraOption({
    required String id,
    required String name,
    required num additionalPriceZar,
    required num additionalDurationMinutes,
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 64),
        name = InputSanitiser.sanitiseText(name, maxLength: 80),
        additionalPriceZar = InputSanitiser.requireNonNegativeInt(
          additionalPriceZar,
          fieldName: 'additionalPriceZar',
        ),
        additionalDurationMinutes = InputSanitiser.requireNonNegativeInt(
          additionalDurationMinutes,
          fieldName: 'additionalDurationMinutes',
        );

  final String id;
  final String name;
  final int additionalPriceZar;
  final int additionalDurationMinutes;

  factory TechExtraOption.fromJson(Map<String, dynamic> json) {
    return TechExtraOption(
      id: (json['id'] ?? '').toString(),
      name: (json['name'] ?? '').toString(),
      additionalPriceZar: (json['additionalPriceZar'] as num?) ?? 0,
      additionalDurationMinutes:
          (json['additionalDurationMinutes'] as num?) ?? 0,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'name': name,
      'additionalPriceZar': additionalPriceZar,
      'additionalDurationMinutes': additionalDurationMinutes,
    };
  }
}

/// Domain model for a Nail Technician's verified profile, preferred salons
/// (max 5), global optional extras, cancellation strike count, and merit tier.
class TechProfile {
  static const int maxPreferredVenues = 5;
  static const int maxFreeCancellationsPer90Days = 3;

  TechProfile({
    required String userId,
    required String displayName,
    required this.tierBadge,
    required String verifiedStudioId,
    required String city,
    List<String>? preferredVenueIds,
    List<TechExtraOption>? defaultExtras,
    String bio = '',
    num pendingStoreCreditZar = 0,
    num rating = 5.0,
    num completedBookingsCount = 0,
    num cancellationsLast90Days = 0,
    this.adminTierOverride,
    String? adminTierOverrideReason,
    this.isApproved = true,
    this.isSuspended = false,
    Map<String, List<TimeRange>>? blockedWindowsByDate,
  })  : userId = InputSanitiser.sanitiseText(userId, maxLength: 128),
        displayName = InputSanitiser.sanitiseText(displayName, maxLength: 120),
        verifiedStudioId =
            InputSanitiser.sanitiseText(verifiedStudioId, maxLength: 128),
        city = InputSanitiser.validateCityCode(city),
        bio = InputSanitiser.sanitiseText(bio, maxLength: 500),
        pendingStoreCreditZar = InputSanitiser.requireNonNegativeDouble(
          pendingStoreCreditZar,
          fieldName: 'pendingStoreCreditZar',
        ),
        rating = InputSanitiser.requireNonNegativeDouble(
          rating,
          fieldName: 'rating',
        ),
        completedBookingsCount = InputSanitiser.requireNonNegativeInt(
          completedBookingsCount,
          fieldName: 'completedBookingsCount',
        ),
        cancellationsLast90Days = InputSanitiser.requireNonNegativeInt(
          cancellationsLast90Days,
          fieldName: 'cancellationsLast90Days',
        ),
        adminTierOverrideReason = adminTierOverrideReason != null
            ? InputSanitiser.sanitiseText(
                adminTierOverrideReason,
                maxLength: 200,
              )
            : null,
        preferredVenueIds = List<String>.unmodifiable(
          (preferredVenueIds != null && preferredVenueIds.isNotEmpty
                  ? preferredVenueIds
                  : <String>[verifiedStudioId])
              .map((v) => InputSanitiser.sanitiseText(v, maxLength: 128))
              .where((v) => v.isNotEmpty)
              .take(maxPreferredVenues),
        ),
        defaultExtras = List<TechExtraOption>.unmodifiable(
          defaultExtras ?? const <TechExtraOption>[],
        ),
        blockedWindowsByDate = blockedWindowsByDate == null
            ? null
            : Map<String, List<TimeRange>>.unmodifiable(
                <String, List<TimeRange>>{
                  for (final entry in blockedWindowsByDate.entries.take(60))
                    if (RegExp(r'^\d{4}-\d{2}-\d{2}$')
                        .hasMatch(entry.key.trim()))
                      entry.key.trim(): List<TimeRange>.unmodifiable(
                        entry.value.take(8),
                      ),
                },
              ) {
    if (this.userId.isEmpty) {
      throw ArgumentError('TechProfile.userId cannot be empty.');
    }
    if (this.displayName.isEmpty) {
      throw ArgumentError('TechProfile.displayName cannot be empty.');
    }
    if (this.verifiedStudioId.isEmpty) {
      throw ArgumentError(
        'TechProfile.verifiedStudioId cannot be empty (Strict Venue-Only Policy).',
      );
    }
  }

  final String userId;
  final String displayName;
  final TechTierBadge tierBadge;

  /// Primary verified commercial studio or partner salon.
  final String verifiedStudioId;

  /// Up to 5 preferred commercial salons configured once in Profile -> Settings.
  final List<String> preferredVenueIds;

  /// Global optional extras configured once in Profile -> Settings and pulled into all bookings.
  final List<TechExtraOption> defaultExtras;

  /// Launch city (`'CPT'` or `'JHB'`).
  final String city;

  final String bio;

  /// Phase 2 Stock-Up Supply Store balance (hidden in Phase 1 UI).
  final double pendingStoreCreditZar;

  final double rating;
  final int completedBookingsCount;
  final int cancellationsLast90Days;
  final TechTierBadge? adminTierOverride;
  final String? adminTierOverrideReason;
  final bool isApproved;
  final bool isSuspended;

  /// Optional date-specific availability blockouts (`YYYY-MM-DD -> [TimeRange]`).
  final Map<String, List<TimeRange>>? blockedWindowsByDate;

  TechProfile copyWith({
    String? displayName,
    TechTierBadge? tierBadge,
    String? verifiedStudioId,
    List<String>? preferredVenueIds,
    List<TechExtraOption>? defaultExtras,
    String? city,
    String? bio,
    double? pendingStoreCreditZar,
    double? rating,
    int? completedBookingsCount,
    int? cancellationsLast90Days,
    TechTierBadge? adminTierOverride,
    String? adminTierOverrideReason,
    bool? isApproved,
    bool? isSuspended,
    Map<String, List<TimeRange>>? blockedWindowsByDate,
  }) {
    return TechProfile(
      userId: userId,
      displayName: displayName ?? this.displayName,
      tierBadge: tierBadge ?? this.tierBadge,
      verifiedStudioId: verifiedStudioId ?? this.verifiedStudioId,
      preferredVenueIds: preferredVenueIds ?? this.preferredVenueIds,
      defaultExtras: defaultExtras ?? this.defaultExtras,
      city: city ?? this.city,
      bio: bio ?? this.bio,
      pendingStoreCreditZar:
          pendingStoreCreditZar ?? this.pendingStoreCreditZar,
      rating: rating ?? this.rating,
      completedBookingsCount:
          completedBookingsCount ?? this.completedBookingsCount,
      cancellationsLast90Days:
          cancellationsLast90Days ?? this.cancellationsLast90Days,
      adminTierOverride: adminTierOverride ?? this.adminTierOverride,
      adminTierOverrideReason:
          adminTierOverrideReason ?? this.adminTierOverrideReason,
      isApproved: isApproved ?? this.isApproved,
      isSuspended: isSuspended ?? this.isSuspended,
      blockedWindowsByDate: blockedWindowsByDate ?? this.blockedWindowsByDate,
    );
  }

  factory TechProfile.fromJson(Map<String, dynamic> json) {
    final rawVenues = json['preferredVenueIds'];
    final venues = rawVenues is List
        ? rawVenues.map((e) => e.toString()).toList()
        : null;
    final rawExtras = json['defaultExtras'];
    final extras = rawExtras is List
        ? rawExtras
            .whereType<Map<String, dynamic>>()
            .map(TechExtraOption.fromJson)
            .toList()
        : const <TechExtraOption>[];
    final overrideRaw = json['adminTierOverride']?.toString();
    final rawBlocked = json['blockedWindowsByDate'];
    Map<String, List<TimeRange>>? parsedBlocked;
    if (rawBlocked is Map) {
      parsedBlocked = <String, List<TimeRange>>{};
      for (final entry in rawBlocked.entries) {
        final key = entry.key.toString().trim();
        if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(key)) continue;
        final rawList = entry.value;
        if (rawList is! List) continue;
        final ranges = <TimeRange>[];
        for (final item in rawList) {
          if (item is Map) {
            try {
              ranges.add(
                TimeRange.fromJson(Map<String, dynamic>.from(item)),
              );
            } catch (_) {
              // Skip invalid range entries without failing profile hydration.
            }
          }
        }
        parsedBlocked[key] = ranges;
      }
    }

    return TechProfile(
      userId: (json['userId'] ?? '').toString(),
      displayName: (json['displayName'] ?? '').toString(),
      tierBadge:
          TechTierBadge.fromCode((json['tierBadge'] ?? 'rising').toString()),
      verifiedStudioId: (json['verifiedStudioId'] ?? '').toString(),
      city: (json['city'] ?? 'CPT').toString(),
      preferredVenueIds: venues,
      defaultExtras: extras,
      bio: (json['bio'] ?? '').toString(),
      pendingStoreCreditZar: (json['pendingStoreCreditZar'] as num?) ?? 0,
      rating: (json['rating'] as num?) ?? 5.0,
      completedBookingsCount: (json['completedBookingsCount'] as num?) ?? 0,
      cancellationsLast90Days: (json['cancellationsLast90Days'] as num?) ?? 0,
      adminTierOverride: overrideRaw != null && overrideRaw.isNotEmpty
          ? TechTierBadge.fromCode(overrideRaw)
          : null,
      adminTierOverrideReason: json['adminTierOverrideReason']?.toString(),
      isApproved: json['isApproved'] as bool? ?? true,
      isSuspended: json['isSuspended'] as bool? ?? false,
      blockedWindowsByDate: parsedBlocked,
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'userId': userId,
      'displayName': displayName,
      'tierBadge': tierBadge.code,
      'verifiedStudioId': verifiedStudioId,
      'preferredVenueIds': preferredVenueIds,
      'defaultExtras': defaultExtras.map((e) => e.toJson()).toList(),
      'city': city,
      'bio': bio,
      'pendingStoreCreditZar': pendingStoreCreditZar,
      'rating': rating,
      'completedBookingsCount': completedBookingsCount,
      'cancellationsLast90Days': cancellationsLast90Days,
      if (adminTierOverride != null)
        'adminTierOverride': adminTierOverride!.code,
      if (adminTierOverrideReason != null)
        'adminTierOverrideReason': adminTierOverrideReason,
      'isApproved': isApproved,
      'isSuspended': isSuspended,
      if (blockedWindowsByDate != null)
        'blockedWindowsByDate': blockedWindowsByDate!.map(
          (key, ranges) => MapEntry<String, dynamic>(
            key,
            ranges.map((r) => r.toJson()).toList(),
          ),
        ),
    };
  }
}
