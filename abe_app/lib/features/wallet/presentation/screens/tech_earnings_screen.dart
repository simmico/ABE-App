import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../domain/models/wallet_ledger_models.dart';
import '../../domain/services/wallet_and_ledger_service.dart';

/// Nail Technician Earnings & Booking Breakdown screen (Phase 1).
///
/// Shows total earnings, next scheduled weekly payout, and a drill-down
/// list of completed bookings with per-booking net earnings.
/// (Instant Cash-Out and Stock-Up Store allowance are deferred to Phase 2.)
class TechEarningsScreen extends StatefulWidget {
  const TechEarningsScreen({
    super.key,
    required this.techId,
    required this.walletService,
    this.onBack,
    this.appBarActions,
  });

  final String techId;
  final WalletAndLedgerService walletService;
  final VoidCallback? onBack;
  final List<Widget>? appBarActions;

  @override
  State<TechEarningsScreen> createState() => _TechEarningsScreenState();
}

class _TechEarningsScreenState extends State<TechEarningsScreen> {
  String _selectedFilter = 'all';

  void _showEntryBreakdownSheet(FinancialLedgerEntry entry) {
    final bool isBookingEarning =
        entry.entryType == LedgerEntryType.techPendingEarning;
    final double netZar = entry.amountZar;
    final double estimatedGrossZar =
        isBookingEarning ? (netZar / (1 - BrandConfig.platformFeeRate)) : netZar;
    final double platformFeeZar =
        isBookingEarning ? (estimatedGrossZar - netZar) : 0;

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Earning Breakdown', style: textTheme.headlineSmall),
                const SizedBox(height: 6),
                Text(
                  entry.entryType.label,
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.textMuted,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: BrandConfig.surfaceCard,
                    borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                    border: Border.all(color: BrandConfig.borderWarm),
                  ),
                  child: Column(
                    children: <Widget>[
                      if (isBookingEarning) ...<Widget>[
                        _detailRow(
                          textTheme,
                          'Client Paid',
                          'R${estimatedGrossZar.toStringAsFixed(2)}',
                        ),
                        const SizedBox(height: 8),
                        _detailRow(
                          textTheme,
                          'Glossit Platform Fee (15%)',
                          '-R${platformFeeZar.toStringAsFixed(2)}',
                        ),
                        const Divider(height: 20, color: BrandConfig.borderWarm),
                      ],
                      _detailRow(
                        textTheme,
                        'Your Net Earning',
                        'R${netZar.toStringAsFixed(2)}',
                        isBold: true,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Close'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _detailRow(
    TextTheme textTheme,
    String label,
    String value, {
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Text(
          label,
          style: (isBold ? textTheme.titleSmall : textTheme.bodyMedium)?.copyWith(
            fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            color: isBold ? BrandConfig.espresso : BrandConfig.textMuted,
          ),
        ),
        Text(
          value,
          style: (isBold ? textTheme.titleMedium : textTheme.bodyMedium)
              ?.copyWith(
            fontWeight: FontWeight.w700,
            color: isBold ? BrandConfig.sageSuccess : BrandConfig.espresso,
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final acct = widget.walletService.getTechAccount(widget.techId);
    final allEntries = widget.walletService.ledgerEntries
        .where((e) => e.userId == widget.techId)
        .toList()
        .reversed
        .toList();

    final entries = allEntries.where((entry) {
      if (_selectedFilter == 'bookings') {
        return entry.entryType == LedgerEntryType.techPendingEarning ||
            entry.entryType == LedgerEntryType.clientLateCancelTechComp;
      }
      if (_selectedFilter == 'payouts') {
        return entry.entryType == LedgerEntryType.techScheduledPayout ||
            entry.entryType == LedgerEntryType.techInstantCashOut;
      }
      return true;
    }).toList();

    final double totalEarnedZar =
        acct.unpaidNetEarningsZar + acct.paidOutTotalZar;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.onBack != null
            ? IconButton(
                key: const Key('tech_earnings_back_button'),
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Earnings'),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            _buildSummaryCard(textTheme, acct, totalEarnedZar),
            const SizedBox(height: 18),
            Text('Booking Earnings', style: textTheme.headlineMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: <Widget>[
                ChoiceChip(
                  label: const Text('All'),
                  selected: _selectedFilter == 'all',
                  onSelected: (_) => setState(() => _selectedFilter = 'all'),
                ),
                ChoiceChip(
                  label: const Text('Bookings'),
                  selected: _selectedFilter == 'bookings',
                  onSelected: (_) =>
                      setState(() => _selectedFilter = 'bookings'),
                ),
                ChoiceChip(
                  label: const Text('Payouts'),
                  selected: _selectedFilter == 'payouts',
                  onSelected: (_) =>
                      setState(() => _selectedFilter = 'payouts'),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (entries.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Text(
                  'Completed bookings and weekly payouts will appear here.',
                  style: textTheme.bodyMedium,
                ),
              )
            else
              for (final entry in entries) ...<Widget>[
                InkWell(
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  onTap: () => _showEntryBreakdownSheet(entry),
                  child: Container(
                    margin: const EdgeInsets.only(bottom: 10),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BrandConfig.surfaceCard,
                      borderRadius:
                          BorderRadius.circular(BrandConfig.cardRadius),
                      border: Border.all(color: BrandConfig.borderWarm),
                    ),
                    child: Row(
                      children: <Widget>[
                        Icon(
                          entry.direction == 'credit'
                              ? Icons.trending_up_rounded
                              : Icons.payments_outlined,
                          color: entry.direction == 'credit'
                              ? BrandConfig.sageSuccess
                              : BrandConfig.roseDark,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                entry.entryType.label,
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Tap to view fee breakdown',
                                style: textTheme.bodySmall?.copyWith(
                                  color: BrandConfig.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Text(
                          '${entry.direction == 'credit' ? '+' : '-'}R${entry.amountZar.toStringAsFixed(2)}',
                          style: textTheme.labelLarge?.copyWith(
                            color: BrandConfig.espresso,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 4),
                        const Icon(
                          Icons.chevron_right_rounded,
                          size: 18,
                          color: BrandConfig.textMuted,
                        ),
                      ],
                    ),
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildSummaryCard(
    TextTheme textTheme,
    TechEarningsLedgerAccount acct,
    double totalEarnedZar,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            'Total Earned',
            style: textTheme.labelMedium?.copyWith(
              color: BrandConfig.textMuted,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'R${totalEarnedZar.toStringAsFixed(2)}',
            key: const Key('tech_total_earned_value'),
            style: textTheme.displayLarge?.copyWith(
              fontFamily: BrandConfig.bodyFontFamily,
              fontSize: 34,
            ),
          ),
          const Divider(height: 24, color: BrandConfig.borderWarm),
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Next Weekly Payout',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'R${acct.unpaidNetEarningsZar.toStringAsFixed(2)}',
                      key: const Key('tech_pending_payout_value'),
                      style: textTheme.titleMedium?.copyWith(
                        color: BrandConfig.sageSuccess,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      acct.payoutCadence.label,
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: <Widget>[
                    Text(
                      'Paid Out So Far',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'R${acct.paidOutTotalZar.toStringAsFixed(2)}',
                      style: textTheme.titleMedium?.copyWith(
                        color: BrandConfig.espresso,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    Text(
                      '85% net after 15% fee',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
