import '../../../wallet/domain/models/wallet_ledger_models.dart';

/// Executive telemetry snapshot for Rio & Aqeelah's Master Admin Command Centre.
class AdminTelemetrySnapshot {
  const AdminTelemetrySnapshot({
    required this.totalFloatCents,
    required this.totalGmvCents,
    required this.platformRevenueCents,
    required this.cptBookingsCount,
    required this.jhbBookingsCount,
    required this.chairTurnoverRate,
    this.salonPayoutsPendingCents = 0,
    this.openDisputesCount = 0,
    this.openSecurityAlertsCount = 0,
  });

  final int totalFloatCents;
  final int totalGmvCents;
  final int platformRevenueCents;
  final int cptBookingsCount;
  final int jhbBookingsCount;
  final double chairTurnoverRate;
  final int salonPayoutsPendingCents;
  final int openDisputesCount;
  final int openSecurityAlertsCount;

  double get totalFloatZar => totalFloatCents / 100.0;
  double get totalGmvZar => totalGmvCents / 100.0;
  double get platformRevenueZar => platformRevenueCents / 100.0;
  double get salonPayoutsPendingZar => salonPayoutsPendingCents / 100.0;
}

/// Aggregated 3-line ledger view for a completed booking inside Overview & Finance.
class AdminBookingLedgerGroup {
  const AdminBookingLedgerGroup({
    required this.bookingId,
    required this.grossAmountCents,
    required this.platformFeeCents,
    required this.salonChairFeeCents,
    required this.techNetCents,
    required this.isFoundingZeroFee,
    required this.entries,
  });

  final String bookingId;
  final int grossAmountCents;
  final int platformFeeCents;
  final int salonChairFeeCents;
  final int techNetCents;
  final bool isFoundingZeroFee;
  final List<FinancialLedgerEntry> entries;

  bool get isBalanced =>
      platformFeeCents + salonChairFeeCents + techNetCents == grossAmountCents;

  bool get isChairFeeCompliant =>
      grossAmountCents > 0 && salonChairFeeCents * 100 <= grossAmountCents * 35;
}
