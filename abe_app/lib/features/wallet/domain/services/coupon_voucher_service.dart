import '../../../../core/utils/input_sanitiser.dart';
import '../models/wallet_ledger_models.dart';

/// Admin Coupon & Voucher Engine with rate-limited validation to prevent
/// promo-code enumeration.
class CouponVoucherService {
  CouponVoucherService({
    DateTime Function()? clock,
    List<PromoCouponRecord>? seedCoupons,
  }) : _clock = clock ?? DateTime.now {
    final initialCoupons = seedCoupons ?? _buildDefaultDemoCoupons();
    for (final coupon in initialCoupons) {
      _coupons[coupon.code] = coupon;
    }
  }

  static List<PromoCouponRecord> _buildDefaultDemoCoupons() {
    return <PromoCouponRecord>[
      PromoCouponRecord(
        id: 'promo_r1_event',
        code: 'R1_EVENT',
        discountType: VoucherDiscountType.fixedZar,
        discountValue: 100,
        minSpendZar: 250,
        maxRedemptions: 500,
        perUserLimit: 1,
        issuedForReason: 'launch_event',
      ),
      PromoCouponRecord(
        id: 'vch_welcome_50',
        code: 'ABEWELCOME50',
        discountType: VoucherDiscountType.fixedZar,
        discountValue: 50,
        minSpendZar: 350,
        maxRedemptions: 500,
        perUserLimit: 1,
        issuedForReason: 'First booking welcome voucher',
      ),
      PromoCouponRecord(
        id: 'vch_glossit_welcome_50',
        code: 'GLOSSITWELCOME50',
        discountType: VoucherDiscountType.fixedZar,
        discountValue: 50,
        minSpendZar: 350,
        maxRedemptions: 500,
        perUserLimit: 1,
        issuedForReason: 'First booking Glossit welcome voucher',
      ),
      PromoCouponRecord(
        id: 'vch_founding_100',
        code: 'FOUNDING100',
        discountType: VoucherDiscountType.fixedZar,
        discountValue: 100,
        minSpendZar: 500,
        maxRedemptions: 200,
        perUserLimit: 1,
        issuedForReason: 'Cape Town & Johannesburg launch celebration',
      ),
    ];
  }

  static const int maxValidationAttemptsPerWindow = 10;
  static const Duration validationRateLimitWindow = Duration(minutes: 5);

  final DateTime Function() _clock;
  final Map<String, PromoCouponRecord> _coupons = <String, PromoCouponRecord>{};
  final Map<String, Map<String, int>> _userRedemptionCounts =
      <String, Map<String, int>>{};
  final Map<String, Set<String>> _savedVoucherCodesByUser =
      <String, Set<String>>{};
  final Map<String, List<DateTime>> _validationAttemptsByActor =
      <String, List<DateTime>>{};
  final Map<String, VoucherValidationOutcome> _redemptionsByKey =
      <String, VoucherValidationOutcome>{};
  int _apologySequence = 0;

  List<PromoCouponRecord> get allCoupons =>
      List<PromoCouponRecord>.unmodifiable(_coupons.values);

  /// Returns active, unexhausted, non-expired vouchers usable by [userId],
  /// sorted by soonest expiry first (`expiresAtUtc` ascending, with non-expiring
  /// vouchers placed last).
  List<PromoCouponRecord> availableVouchersForUser(String userId) {
    final cleanUserId = InputSanitiser.sanitiseText(userId, maxLength: 128);
    final now = _clock().toUtc();
    final savedCodes = _savedVoucherCodesByUser[cleanUserId] ?? const <String>{};
    final userCounts =
        _userRedemptionCounts[cleanUserId] ?? const <String, int>{};

    final eligible = _coupons.values.where((v) {
      if (!v.isActive) return false;
      if (v.currentRedemptions >= v.maxRedemptions) return false;
      if (v.expiresAtUtc != null && now.isAfter(v.expiresAtUtc!)) return false;
      if (v.assignedToUserId != null && v.assignedToUserId != cleanUserId) {
        return false;
      }
      final usedByUser = userCounts[v.code] ?? 0;
      if (usedByUser >= v.perUserLimit) return false;
      return v.assignedToUserId == cleanUserId ||
          savedCodes.contains(v.code) ||
          v.assignedToUserId == null;
    }).toList();

    eligible.sort((a, b) {
      final aExp = a.expiresAtUtc;
      final bExp = b.expiresAtUtc;
      if (aExp != null && bExp != null) {
        final cmp = aExp.compareTo(bExp);
        if (cmp != 0) return cmp;
      } else if (aExp != null && bExp == null) {
        return -1;
      } else if (aExp == null && bExp != null) {
        return 1;
      }
      return a.code.compareTo(b.code);
    });
    return List<PromoCouponRecord>.unmodifiable(eligible);
  }

  /// Validates and saves a voucher code onto [userId]'s wallet for one-tap
  /// selection at checkout.
  VoucherValidationOutcome saveVoucherToUserWallet({
    required String rawCode,
    required String userId,
  }) {
    final now = _clock().toUtc();
    final cleanUserId = InputSanitiser.sanitiseText(userId, maxLength: 128);
    if (cleanUserId.isEmpty) {
      return const VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Sign in to add a voucher to your wallet.',
      );
    }
    if (_isRateLimited(cleanUserId, now)) {
      return const VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        rateLimited: true,
        message:
            'Too many voucher checks in a short time. Please wait 5 minutes before trying again.',
      );
    }

    late final String cleanCode;
    try {
      cleanCode = InputSanitiser.sanitiseVoucherCode(rawCode);
    } catch (_) {
      return const VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Enter a valid promo or apology voucher code.',
      );
    }

    final coupon = _coupons[cleanCode];
    if (coupon == null) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Voucher code $cleanCode was not found.',
      );
    }
    if (!coupon.isActive) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Voucher $cleanCode is no longer active.',
      );
    }
    if (coupon.expiresAtUtc != null && now.isAfter(coupon.expiresAtUtc!)) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Voucher $cleanCode has expired.',
      );
    }
    if (coupon.currentRedemptions >= coupon.maxRedemptions) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Voucher $cleanCode has reached its redemption limit.',
      );
    }
    if (coupon.assignedToUserId != null &&
        coupon.assignedToUserId != cleanUserId) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Voucher $cleanCode is assigned to another account.',
      );
    }
    final usedByUser = _userRedemptionCounts[cleanUserId]?[cleanCode] ?? 0;
    if (usedByUser >= coupon.perUserLimit) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'You have already used voucher $cleanCode.',
      );
    }

    _savedVoucherCodesByUser
        .putIfAbsent(cleanUserId, () => <String>{})
        .add(cleanCode);
    return VoucherValidationOutcome(
      valid: true,
      discountZar: coupon.discountValue,
      message: 'Voucher $cleanCode added to your wallet. Select it at checkout.',
    );
  }

  /// Replaces cached vouchers with live Firestore records, optionally falling back
  /// to demo seed vouchers when [fallbackToDemoSeed] is true.
  void hydrateFromBackend(
    List<PromoCouponRecord> liveCoupons, {
    required bool fallbackToDemoSeed,
  }) {
    _coupons.clear();
    final source = liveCoupons.isNotEmpty
        ? liveCoupons
        : (fallbackToDemoSeed
            ? _buildDefaultDemoCoupons()
            : const <PromoCouponRecord>[]);
    for (final coupon in source) {
      _coupons[coupon.code] = coupon;
    }
  }

  PromoCouponRecord createOrUpdateCoupon(PromoCouponRecord coupon) {
    _coupons[coupon.code] = coupon;
    return coupon;
  }

  PromoCouponRecord setCouponActive(String rawCode, {required bool isActive}) {
    final code = InputSanitiser.sanitiseVoucherCode(rawCode);
    final existing = _coupons[code];
    if (existing == null) {
      throw StateError('Coupon $code does not exist.');
    }
    final updated = existing.copyWith(isActive: isActive);
    _coupons[code] = updated;
    return updated;
  }

  /// Issues a single-use apology voucher automatically when a tech cancels.
  PromoCouponRecord issueTechCancellationApologyVoucher({
    required String bookingId,
    required String clientId,
    int discountZar = 75,
  }) {
    _apologySequence++;
    final cleanBooking = InputSanitiser.sanitiseText(bookingId, maxLength: 18)
        .toUpperCase()
        .replaceAll(RegExp(r'[^A-Z0-9]'), '');
    final suffix = cleanBooking.isEmpty
        ? _clock().millisecondsSinceEpoch.toString().substring(7)
        : '${cleanBooking}_$_apologySequence';
    final code = InputSanitiser.sanitiseVoucherCode('GLOSSIT_CARE_$suffix');
    final voucher = PromoCouponRecord(
      id: 'vch_apology_${_clock().millisecondsSinceEpoch}_$_apologySequence',
      code: code,
      discountType: VoucherDiscountType.fixedZar,
      discountValue: discountZar,
      minSpendZar: 250,
      maxRedemptions: 1,
      perUserLimit: 1,
      expiresAtUtc: _clock().toUtc().add(const Duration(days: 60)),
      issuedForReason: 'tech_cancellation_apology',
      assignedToUserId: clientId,
    );
    _coupons[voucher.code] = voucher;
    return voucher;
  }

  /// Validates a promo code with sliding-window rate limiting per [userId] / [rateLimitActorKey].
  VoucherValidationOutcome validateCoupon({
    required String rawCode,
    required String userId,
    required int subtotalZar,
    String? rateLimitActorKey,
  }) {
    final now = _clock().toUtc();
    final cleanUserId = InputSanitiser.sanitiseText(userId, maxLength: 128);
    if (cleanUserId.isEmpty) {
      return const VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Sign in to validate a voucher code.',
      );
    }
    if (subtotalZar < 0) {
      return const VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Booking subtotal cannot be negative.',
      );
    }
    final actorKey = InputSanitiser.sanitiseText(
      rateLimitActorKey ?? cleanUserId,
      maxLength: 128,
    );
    if (_isRateLimited(actorKey, now)) {
      return const VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        rateLimited: true,
        message:
            'Too many voucher checks in a short time. Please wait 5 minutes before trying again.',
      );
    }

    late final String cleanCode;
    try {
      cleanCode = InputSanitiser.sanitiseVoucherCode(rawCode);
    } catch (_) {
      return const VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Enter a valid promo or apology voucher code.',
      );
    }

    final coupon = _coupons[cleanCode];
    if (coupon == null) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        message: 'Voucher code $cleanCode was not found.',
      );
    }

    if (!coupon.isActive) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        coupon: coupon,
        message: 'Voucher code $cleanCode is currently paused.',
      );
    }

    if (coupon.expiresAtUtc != null && now.isAfter(coupon.expiresAtUtc!)) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        coupon: coupon,
        message: 'Voucher code $cleanCode has expired.',
      );
    }

    if (coupon.assignedToUserId != null &&
        coupon.assignedToUserId!.isNotEmpty &&
        coupon.assignedToUserId != cleanUserId) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        coupon: coupon,
        message: 'This apology voucher is tied to another client account.',
      );
    }

    if (coupon.currentRedemptions >= coupon.maxRedemptions) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        coupon: coupon,
        message: 'Voucher code $cleanCode has reached its maximum redemptions.',
      );
    }

    final userUses = _userRedemptionCounts[cleanCode]?[cleanUserId] ?? 0;
    if (userUses >= coupon.perUserLimit) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        coupon: coupon,
        message: 'You have already reached the redemption limit for $cleanCode.',
      );
    }

    if (subtotalZar < coupon.minSpendZar) {
      return VoucherValidationOutcome(
        valid: false,
        discountZar: 0,
        coupon: coupon,
        message:
            'Minimum booking spend of R${coupon.minSpendZar} is required for $cleanCode.',
      );
    }

    final discountZar = coupon.computeDiscountZar(subtotalZar);
    return VoucherValidationOutcome(
      valid: true,
      discountZar: discountZar,
      coupon: coupon,
      message: 'Voucher $cleanCode applied: R$discountZar off.',
    );
  }

  /// Validates and atomically redeems a promo code for [userId].
  VoucherValidationOutcome redeemCoupon({
    required String rawCode,
    required String userId,
    required int subtotalZar,
    String? rateLimitActorKey,
    String? idempotencyKey,
  }) {
    final cleanKey = idempotencyKey != null
        ? InputSanitiser.sanitiseText(idempotencyKey, maxLength: 160)
        : '';
    if (cleanKey.isNotEmpty) {
      final existing = _redemptionsByKey[cleanKey];
      if (existing != null) return existing;
    }

    final cleanUserId = InputSanitiser.sanitiseText(userId, maxLength: 128);
    final outcome = validateCoupon(
      rawCode: rawCode,
      userId: cleanUserId,
      subtotalZar: subtotalZar,
      rateLimitActorKey: rateLimitActorKey,
    );
    if (!outcome.valid || outcome.coupon == null) {
      return outcome;
    }

    final coupon = outcome.coupon!;
    final updated = coupon.copyWith(
      currentRedemptions: coupon.currentRedemptions + 1,
    );
    _coupons[coupon.code] = updated;

    final userMap =
        _userRedemptionCounts.putIfAbsent(coupon.code, () => <String, int>{});
    userMap[cleanUserId] = (userMap[cleanUserId] ?? 0) + 1;

    final result = VoucherValidationOutcome(
      valid: true,
      discountZar: outcome.discountZar,
      coupon: updated,
      message: outcome.message,
    );
    if (cleanKey.isNotEmpty) {
      _redemptionsByKey[cleanKey] = result;
    }
    return result;
  }

  bool _isRateLimited(String actorKey, DateTime now) {
    final windowStart = now.subtract(validationRateLimitWindow);
    final timestamps = _validationAttemptsByActor.putIfAbsent(
      actorKey,
      () => <DateTime>[],
    );
    timestamps.removeWhere((ts) => ts.isBefore(windowStart));
    if (timestamps.length >= maxValidationAttemptsPerWindow) {
      return true;
    }
    timestamps.add(now);
    return false;
  }
}
