import '../../../../core/utils/input_sanitiser.dart';

/// Discount and tech-cancellation voucher schema for Glossit.
class VoucherCode {
  VoucherCode({
    required String id,
    required String code,
    required num discountAmountZar,
    required num minSpendZar,
    required num maxUses,
    num currentUses = 0,
    this.isActive = true,
    String issuedForReason = 'promotional',
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        code = InputSanitiser.sanitiseVoucherCode(code),
        discountAmountZar = InputSanitiser.requireNonNegativeInt(
          discountAmountZar,
          fieldName: 'discountAmountZar',
          strictlyPositive: true,
        ),
        minSpendZar = InputSanitiser.requireNonNegativeInt(
          minSpendZar,
          fieldName: 'minSpendZar',
        ),
        maxUses = InputSanitiser.requireNonNegativeInt(
          maxUses,
          fieldName: 'maxUses',
          strictlyPositive: true,
        ),
        currentUses = InputSanitiser.requireNonNegativeInt(
          currentUses,
          fieldName: 'currentUses',
        ),
        issuedForReason =
            InputSanitiser.sanitiseText(issuedForReason, maxLength: 120) {
    if (this.id.isEmpty) {
      throw ArgumentError('VoucherCode.id cannot be empty.');
    }
  }

  final String id;
  final String code;
  final int discountAmountZar;
  final int minSpendZar;
  final int maxUses;
  final int currentUses;
  final bool isActive;
  final String issuedForReason;

  bool get canRedeem => isActive && currentUses < maxUses;

  factory VoucherCode.fromJson(Map<String, dynamic> json) {
    return VoucherCode(
      id: (json['id'] ?? '').toString(),
      code: (json['code'] ?? '').toString(),
      discountAmountZar: (json['discountAmountZar'] as num?) ?? 0,
      minSpendZar: (json['minSpendZar'] as num?) ?? 0,
      maxUses: (json['maxUses'] as num?) ?? 1,
      currentUses: (json['currentUses'] as num?) ?? 0,
      isActive: json['isActive'] as bool? ?? true,
      issuedForReason: (json['issuedForReason'] ?? 'promotional').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'code': code,
      'discountAmountZar': discountAmountZar,
      'minSpendZar': minSpendZar,
      'maxUses': maxUses,
      'currentUses': currentUses,
      'isActive': isActive,
      'issuedForReason': issuedForReason,
    };
  }
}
