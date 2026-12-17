import '../../../../core/config/brand_config.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../domain/models/visual_contract_item.dart';
import '../../presentation/screens/discovery_feed_screen.dart';
import '../../presentation/screens/tech_portfolio_upload_screen.dart';

/// Repository layer for reading and publishing [VisualContractItem] records.
///
/// Enforces Glossit business and security invariants:
/// 1. XSS and HTML tag sanitisation on all string inputs (zero em-dashes).
/// 2. Realistic price bounds (`R250` to `R5,000`) and duration bounds (`30` to `300 mins`).
/// 3. Strict Venue-Only Policy (Zero House Calls): every published Visual Contract
///    must reference an active, verified commercial studio or partner salon.
class VisualContractRepository {
  VisualContractRepository({
    List<VisualContractItem>? initialItems,
    List<CommercialVenue>? verifiedVenues,
  })  : _items = List<VisualContractItem>.of(
          initialItems ?? DiscoveryFeedScreen.buildDefaultSeedCatalog(),
        ),
        _venues = List<CommercialVenue>.of(
          verifiedVenues ?? TechPortfolioUploadScreen.defaultVerifiedVenues(),
        );

  static const int minBasePriceZar = BrandConfig.minBasePriceZar;
  static const int maxBasePriceZar = 5000;
  static const int minBaseDurationMinutes = 30;
  static const int maxBaseDurationMinutes = 300;

  final List<VisualContractItem> _items;
  final List<CommercialVenue> _venues;

  /// Returns an unmodifiable snapshot of all published Visual Contracts.
  List<VisualContractItem> get items => List<VisualContractItem>.unmodifiable(_items);

  /// Returns an unmodifiable snapshot of all verified commercial venues.
  List<CommercialVenue> get verifiedVenues => List<CommercialVenue>.unmodifiable(
        _venues.where((v) => v.isVerified),
      );

  /// Replaces cached looks and venues with live Firestore data, optionally
  /// falling back to the built-in demo seed catalog when live collections are empty.
  void hydrateFromBackend({
    required List<VisualContractItem> liveItems,
    required List<CommercialVenue> liveVenues,
    required bool fallbackToDemoSeed,
  }) {
    _items
      ..clear()
      ..addAll(
        liveItems.isNotEmpty
            ? liveItems
            : (fallbackToDemoSeed
                ? DiscoveryFeedScreen.buildDefaultSeedCatalog()
                : const <VisualContractItem>[]),
      );
    _venues
      ..clear()
      ..addAll(
        liveVenues.isNotEmpty
            ? liveVenues
            : (fallbackToDemoSeed
                ? TechPortfolioUploadScreen.defaultVerifiedVenues()
                : const <CommercialVenue>[]),
      );
  }

  /// Validates, sanitises, and persists a new [VisualContractItem].
  ///
  /// Throws an [ArgumentError] if any business or security invariant is violated.
  VisualContractItem createVisualContract({
    String? id,
    required String techId,
    required String techDisplayName,
    required TechTierBadge techTierBadge,
    required String photoUrl,
    required String title,
    required num basePriceZar,
    required num baseDurationMinutes,
    required String venueId,
    String styleCategory = 'BIAB & Structured Gel',
    List<ContractModifier> allowedModifiers = const <ContractModifier>[],
  }) {
    final sanitisedTitle = InputSanitiser.sanitiseText(title, maxLength: 140);
    if (sanitisedTitle.length < 4) {
      throw ArgumentError.value(
        title,
        'title',
        'Look listing title must be at least 4 characters after sanitisation.',
      );
    }

    final sanitisedPhotoUrl =
        InputSanitiser.sanitiseText(photoUrl, maxLength: 500);
    if (sanitisedPhotoUrl.isEmpty) {
      throw ArgumentError.value(
        photoUrl,
        'photoUrl',
        'A valid studio photo URL is required.',
      );
    }

    final validPrice = InputSanitiser.requireNonNegativeInt(
      basePriceZar,
      fieldName: 'basePriceZar',
      strictlyPositive: true,
    );
    if (validPrice < minBasePriceZar || validPrice > maxBasePriceZar) {
      throw ArgumentError.value(
        basePriceZar,
        'basePriceZar',
        'Base price must be between R$minBasePriceZar and R$maxBasePriceZar.',
      );
    }

    final validDuration = InputSanitiser.requireNonNegativeInt(
      baseDurationMinutes,
      fieldName: 'baseDurationMinutes',
      strictlyPositive: true,
    );
    if (validDuration < minBaseDurationMinutes ||
        validDuration > maxBaseDurationMinutes) {
      throw ArgumentError.value(
        baseDurationMinutes,
        'baseDurationMinutes',
        'Base duration must be between $minBaseDurationMinutes and $maxBaseDurationMinutes minutes.',
      );
    }

    final sanitisedVenueId =
        InputSanitiser.sanitiseText(venueId, maxLength: 128);
    CommercialVenue? matchedVenue;
    for (final venue in _venues) {
      if (venue.id == sanitisedVenueId) {
        matchedVenue = venue;
        break;
      }
    }

    if (matchedVenue == null || !matchedVenue.isVerified) {
      throw ArgumentError.value(
        venueId,
        'venueId',
        'Strict Venue-Only Policy: Look listing must reference a verified commercial studio or partner salon. No residential house calls are permitted.',
      );
    }

    final lowerTitle = sanitisedTitle.toLowerCase();
    if (lowerTitle.contains('house call') ||
        lowerTitle.contains('home visit') ||
        lowerTitle.contains('mobile tech')) {
      throw ArgumentError.value(
        title,
        'title',
        'Strict Venue-Only Policy: House calls and home visits are not permitted on Glossit.',
      );
    }

    final resolvedId = (id != null && id.trim().isNotEmpty)
        ? InputSanitiser.sanitiseText(id, maxLength: 128)
        : 'vc_${matchedVenue.city.toLowerCase()}_${DateTime.now().millisecondsSinceEpoch}';

    final item = VisualContractItem(
      id: resolvedId,
      techId: techId,
      techDisplayName: techDisplayName,
      techTierBadge: techTierBadge,
      photoUrl: sanitisedPhotoUrl,
      title: sanitisedTitle,
      basePriceZar: validPrice,
      baseDurationMinutes: validDuration,
      city: matchedVenue.city,
      venueId: matchedVenue.id,
      venueName: matchedVenue.name,
      venueType: matchedVenue.type,
      styleCategory: styleCategory,
      allowedModifiers: allowedModifiers,
    );

    _items.insert(0, item);
    return item;
  }

  /// Returns all published look listings owned by [techId].
  List<VisualContractItem> itemsForTech(String techId) {
    final cleanTechId = InputSanitiser.sanitiseText(techId, maxLength: 128);
    return List<VisualContractItem>.unmodifiable(
      _items.where((item) => item.techId == cleanTechId),
    );
  }

  /// Validates, sanitises, and updates an existing look listing in place.
  VisualContractItem updateVisualContract({
    required String id,
    required String techId,
    required String title,
    required num basePriceZar,
    required num baseDurationMinutes,
    required String venueId,
    String? photoUrl,
    String? styleCategory,
    List<ContractModifier>? allowedModifiers,
  }) {
    final cleanId = InputSanitiser.sanitiseText(id, maxLength: 128);
    final cleanTechId = InputSanitiser.sanitiseText(techId, maxLength: 128);
    final idx = _items.indexWhere((item) => item.id == cleanId);
    if (idx < 0) {
      throw StateError('Look listing "$cleanId" was not found.');
    }
    final existing = _items[idx];
    if (existing.techId != cleanTechId) {
      throw StateError(
        'Access denied: only the owning artist may edit this look listing.',
      );
    }

    final sanitisedTitle = InputSanitiser.sanitiseText(title, maxLength: 140);
    if (sanitisedTitle.length < 4) {
      throw ArgumentError.value(
        title,
        'title',
        'Look listing title must be at least 4 characters after sanitisation.',
      );
    }
    final lowerTitle = sanitisedTitle.toLowerCase();
    if (lowerTitle.contains('house call') ||
        lowerTitle.contains('home visit') ||
        lowerTitle.contains('mobile tech')) {
      throw ArgumentError.value(
        title,
        'title',
        'Strict Venue-Only Policy: House calls and home visits are not permitted on Glossit.',
      );
    }

    final sanitisedPhotoUrl = photoUrl != null
        ? InputSanitiser.sanitiseText(photoUrl, maxLength: 500)
        : existing.photoUrl;
    if (sanitisedPhotoUrl.isEmpty) {
      throw ArgumentError.value(
        photoUrl,
        'photoUrl',
        'A valid studio photo URL is required.',
      );
    }

    final validPrice = InputSanitiser.requireNonNegativeInt(
      basePriceZar,
      fieldName: 'basePriceZar',
      strictlyPositive: true,
    );
    if (validPrice < minBasePriceZar || validPrice > maxBasePriceZar) {
      throw ArgumentError.value(
        basePriceZar,
        'basePriceZar',
        'Base price must be between R$minBasePriceZar and R$maxBasePriceZar.',
      );
    }

    final validDuration = InputSanitiser.requireNonNegativeInt(
      baseDurationMinutes,
      fieldName: 'baseDurationMinutes',
      strictlyPositive: true,
    );
    if (validDuration < minBaseDurationMinutes ||
        validDuration > maxBaseDurationMinutes) {
      throw ArgumentError.value(
        baseDurationMinutes,
        'baseDurationMinutes',
        'Base duration must be between $minBaseDurationMinutes and $maxBaseDurationMinutes minutes.',
      );
    }

    final sanitisedVenueId =
        InputSanitiser.sanitiseText(venueId, maxLength: 128);
    CommercialVenue? matchedVenue;
    for (final venue in _venues) {
      if (venue.id == sanitisedVenueId) {
        matchedVenue = venue;
        break;
      }
    }
    if (matchedVenue == null || !matchedVenue.isVerified) {
      throw ArgumentError.value(
        venueId,
        'venueId',
        'Strict Venue-Only Policy: Look listing must reference a verified commercial studio or partner salon. No residential house calls are permitted.',
      );
    }

    final updated = VisualContractItem(
      id: existing.id,
      techId: existing.techId,
      techDisplayName: existing.techDisplayName,
      techTierBadge: existing.techTierBadge,
      photoUrl: sanitisedPhotoUrl,
      title: sanitisedTitle,
      basePriceZar: validPrice,
      baseDurationMinutes: validDuration,
      city: matchedVenue.city,
      venueId: matchedVenue.id,
      venueName: matchedVenue.name,
      venueType: matchedVenue.type,
      styleCategory: (styleCategory != null && styleCategory.trim().isNotEmpty)
          ? styleCategory
          : existing.styleCategory,
      allowedModifiers: allowedModifiers ?? existing.allowedModifiers,
    );

    _items[idx] = updated;
    return updated;
  }

  /// Deletes a look listing by [id] (optionally verifying ownership via [techId]).
  bool deleteVisualContract(String id, {String? techId}) {
    final cleanId = InputSanitiser.sanitiseText(id, maxLength: 128);
    final idx = _items.indexWhere((item) => item.id == cleanId);
    if (idx < 0) return false;
    if (techId != null) {
      final cleanTechId = InputSanitiser.sanitiseText(techId, maxLength: 128);
      if (_items[idx].techId != cleanTechId) {
        throw StateError(
          'Access denied: only the owning artist may delete this look listing.',
        );
      }
    }
    _items.removeAt(idx);
    return true;
  }
}
