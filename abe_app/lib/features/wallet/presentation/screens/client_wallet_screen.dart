import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../domain/models/wallet_ledger_models.dart';
import '../../domain/services/wallet_and_ledger_service.dart';

/// Client Closed-Loop Glossit Wallet screen.
///
/// Displays non-withdrawable wallet credits (automatically applied at checkout),
/// active apology/promo vouchers (sorted by soonest expiry first) with a
/// voucher code entry box, and immutable wallet ledger activity.
class ClientWalletScreen extends StatefulWidget {
  const ClientWalletScreen({
    super.key,
    required this.clientId,
    required this.walletService,
    this.onBack,
    this.onBrowseLooks,
    this.appBarActions,
  });

  final String clientId;
  final WalletAndLedgerService walletService;
  final VoidCallback? onBack;
  final VoidCallback? onBrowseLooks;
  final List<Widget>? appBarActions;

  @override
  State<ClientWalletScreen> createState() => _ClientWalletScreenState();
}

class _ClientWalletScreenState extends State<ClientWalletScreen> {
  final TextEditingController _voucherController = TextEditingController();
  String? _voucherFeedback;
  bool _voucherFeedbackIsSuccess = false;

  @override
  void dispose() {
    _voucherController.dispose();
    super.dispose();
  }

  void _addVoucherCode() {
    final raw = _voucherController.text.trim();
    final outcome = widget.walletService.voucherService.saveVoucherToUserWallet(
      rawCode: raw,
      userId: widget.clientId,
    );
    setState(() {
      _voucherFeedback = outcome.message;
      _voucherFeedbackIsSuccess = outcome.valid;
      if (outcome.valid) {
        _voucherController.clear();
      }
    });
  }

  String _formatExpiryLabel(DateTime? expiresAtUtc) {
    if (expiresAtUtc == null) return 'No expiry';
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = expiresAtUtc.toLocal();
    return 'Expires ${local.day} ${months[local.month - 1]} ${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final wallet = widget.walletService.getClientWallet(widget.clientId);
    final entries = widget.walletService.ledgerEntries
        .where((e) => e.userId == widget.clientId)
        .toList()
        .reversed
        .toList();
    final clientVouchers = widget.walletService.voucherService
        .availableVouchersForUser(widget.clientId);

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                key: const Key('client_wallet_back_button'),
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('My Wallet'),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            _buildBalanceCard(textTheme, wallet),
            const SizedBox(height: 16),
            _buildVouchersSection(textTheme, clientVouchers),
            const SizedBox(height: 18),
            Text('Wallet Activity', style: textTheme.headlineMedium),
            const SizedBox(height: 10),
            if (entries.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Text(
                  'No wallet credits or redemptions recorded yet.',
                  style: textTheme.bodyMedium,
                ),
              )
            else
              for (final entry in entries) ...<Widget>[
                _LedgerTile(entry: entry),
                const SizedBox(height: 10),
              ],
          ],
        ),
      ),
    );
  }

  Widget _buildBalanceCard(
    TextTheme textTheme,
    ClosedLoopClientWallet wallet,
  ) {
    return Container(
      key: const Key('client_wallet_balance_card'),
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
          Row(
            children: <Widget>[
              Flexible(
                child: Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: BrandConfig.blushSoft,
                    borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                  ),
                  child: Text(
                    'Wallet Balance',
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.labelMedium?.copyWith(
                      color: BrandConfig.espresso,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              const Icon(
                Icons.account_balance_wallet_outlined,
                color: BrandConfig.roseDark,
              ),
            ],
          ),
          const SizedBox(height: 14),
          Text(
            'R${wallet.balanceZar.toStringAsFixed(2)}',
            key: const Key('client_wallet_balance_value'),
            style: textTheme.displayLarge?.copyWith(
              fontFamily: BrandConfig.bodyFontFamily,
              fontSize: 34,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Use your wallet balance towards any nail booking on Glossit. You can choose how much to spend at checkout.',
            style: textTheme.bodyMedium,
          ),
          const SizedBox(height: 8),
          Text(
            'Closed-loop credit: wallet funds apply automatically at checkout and cannot be withdrawn as cash.',
            key: const Key('client_wallet_closed_loop_note'),
            style: textTheme.bodySmall?.copyWith(
              color: BrandConfig.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (widget.onBrowseLooks != null) ...<Widget>[
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('wallet_browse_looks_button'),
                onPressed: widget.onBrowseLooks,
                child: const Text('Book Now'),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildVouchersSection(
    TextTheme textTheme,
    List<PromoCouponRecord> vouchers,
  ) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('Available Vouchers', style: textTheme.titleMedium),
          const SizedBox(height: 4),
          Text(
            'Enter a voucher code to save it here, or select 1 voucher at checkout (ordered by soonest expiry).',
            style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('wallet_voucher_input'),
                  controller: _voucherController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addVoucherCode(),
                  decoration: const InputDecoration(
                    labelText: 'Enter voucher code',
                    hintText: 'e.g. GLOSSITWELCOME50',
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                key: const Key('wallet_add_voucher_button'),
                onPressed: _addVoucherCode,
                child: const Text('Add'),
              ),
            ],
          ),
          if (_voucherFeedback != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _voucherFeedback!,
              key: const Key('wallet_voucher_feedback'),
              style: textTheme.bodySmall?.copyWith(
                color: _voucherFeedbackIsSuccess
                    ? BrandConfig.sageSuccess
                    : BrandConfig.errorTerracotta,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 12),
          if (vouchers.isEmpty)
            Text(
              'No active vouchers on your account right now.',
              style: textTheme.bodyMedium,
            )
          else
            for (final v in vouchers) ...<Widget>[
              Container(
                key: Key('wallet_voucher_card_${v.code}'),
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandConfig.bgCream,
                  borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Row(
                  children: <Widget>[
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: BrandConfig.sageSoft,
                        borderRadius: BorderRadius.circular(
                          BrandConfig.pillRadius,
                        ),
                      ),
                      child: Text(
                        v.code,
                        style: textTheme.labelMedium?.copyWith(
                          color: BrandConfig.espresso,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            v.discountType == VoucherDiscountType.fixedZar
                                ? 'R${v.discountValue} off (min spend R${v.minSpendZar})'
                                : '${v.discountValue}% off (min spend R${v.minSpendZar})',
                            style: textTheme.bodySmall?.copyWith(
                              color: BrandConfig.espresso,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            _formatExpiryLabel(v.expiresAtUtc),
                            style: textTheme.labelSmall?.copyWith(
                              color: BrandConfig.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

class _LedgerTile extends StatelessWidget {
  const _LedgerTile({required this.entry});

  final FinancialLedgerEntry entry;

  static String _formatTimestamp(DateTime utc) {
    const months = <String>[
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final local = utc.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${local.day} ${months[local.month - 1]} ${local.year} • $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isCredit = entry.direction == 'credit';

    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: BrandConfig.surfaceCard,
          borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          border: Border.all(color: BrandConfig.borderWarm),
        ),
        child: Row(
          children: <Widget>[
            ExcludeSemantics(
              child: Icon(
                isCredit
                    ? Icons.add_circle_outline
                    : Icons.remove_circle_outline,
                color: isCredit ? BrandConfig.sageSuccess : BrandConfig.roseDark,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    entry.description,
                    style: textTheme.titleSmall,
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '${entry.entryType.label} • ${_formatTimestamp(entry.createdAtUtc)}',
                    style: textTheme.bodySmall,
                  ),
                ],
              ),
            ),
            Text(
              '${isCredit ? '+' : '-'}R${entry.amountZar.toStringAsFixed(2)}',
              style: textTheme.labelLarge?.copyWith(
                color: BrandConfig.espresso,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
