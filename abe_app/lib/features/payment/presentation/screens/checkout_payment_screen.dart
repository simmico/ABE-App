import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../booking/domain/models/booking_modifier.dart';
import '../../../booking/domain/models/booking_venue_models.dart';
import '../../../portfolio/domain/models/visual_contract_item.dart';
import '../../../wallet/domain/models/wallet_ledger_models.dart';
import '../../domain/models/payment_models.dart';
import '../../domain/services/checkout_payment_service.dart';

/// South African ZAR Checkout & Payment Screen.
///
/// Automatically applies promo/apology vouchers and the client's closed-loop
/// Glossit Wallet balance before charging the remainder via Peach Payments
/// Growth Plan (Card tokenisation, Apple/Google Pay, or Instant EFT / Pay by Bank / Capitec Pay).
class CheckoutPaymentScreen extends StatefulWidget {
  const CheckoutPaymentScreen({
    super.key,
    required this.bookingId,
    required this.clientId,
    required this.clientEmail,
    required this.contract,
    required this.quote,
    required this.venueSelection,
    required this.paymentService,
    this.scheduledAt,
    this.onBack,
    this.onCheckoutConfirmed,
    this.onViewBookings,
  });

  final String bookingId;
  final String clientId;
  final String clientEmail;
  final VisualContractItem contract;
  final BookingPriceQuote quote;
  final BookingVenueSelection venueSelection;
  final CheckoutPaymentService paymentService;
  final DateTime? scheduledAt;
  final VoidCallback? onBack;
  final void Function(PaymentCheckoutReceipt receipt)? onCheckoutConfirmed;
  final VoidCallback? onViewBookings;

  @override
  State<CheckoutPaymentScreen> createState() => _CheckoutPaymentScreenState();
}

class _CheckoutPaymentScreenState extends State<CheckoutPaymentScreen> {
  final TextEditingController _voucherController = TextEditingController();
  late String? _appliedVoucherCode;
  PaymentMethodType _selectedMethod = PaymentMethodType.card;
  final PaymentGatewayProvider _selectedCardEftProvider =
      PaymentGatewayProvider.peachPayments;
  bool _useWalletBalance = true;
  int? _selectedWalletAmountZar;
  bool _saveCardToken = true;
  bool _isProcessing = false;
  String? _errorBanner;
  PaymentCheckoutReceipt? _confirmedReceipt;
  int _attemptNonce = 1;

  String get _checkoutIdempotencyKey =>
      'chk_${widget.bookingId}_${widget.clientId}_v$_attemptNonce';

  String _formatZar(double amount) {
    final rounded = amount.roundToDouble();
    if ((amount - rounded).abs() < 0.005) {
      return 'R${rounded.toStringAsFixed(0)}';
    }
    return 'R${amount.toStringAsFixed(2)}';
  }

  String _humaniseCheckoutError(Object error) {
    final message = error
        .toString()
        .replaceFirst(
          RegExp(r'^(StateError|Bad state|Invalid argument\(s\)|Exception):\s*'),
          '',
        )
        .trim();
    if (message.isEmpty) {
      return 'Could not complete payment right now. Please review your details and try again.';
    }
    return message;
  }

  @override
  void initState() {
    super.initState();
    _appliedVoucherCode = widget.quote.appliedVoucherCode;
    if (_appliedVoucherCode != null) {
      _voucherController.text = _appliedVoucherCode!;
    }
  }

  @override
  void dispose() {
    _voucherController.dispose();
    super.dispose();
  }

  CheckoutBreakdownPreview get _preview {
    final fullPreview = widget.paymentService.previewCheckoutBreakdown(
      clientId: widget.clientId,
      subtotalZar: widget.quote.subtotalPriceZar,
      rawVoucherCode: _appliedVoucherCode,
    );
    if (!_useWalletBalance || fullPreview.walletAvailableZarCents == 0) {
      return widget.paymentService.previewCheckoutBreakdown(
        clientId: widget.clientId,
        subtotalZar: widget.quote.subtotalPriceZar,
        rawVoucherCode: _appliedVoucherCode,
        maxWalletToApplyCents: 0,
      );
    }
    final int maxSpendableCents = fullPreview.walletAppliedZarCents;
    final int chosenCents = _selectedWalletAmountZar == null
        ? maxSpendableCents
        : (_selectedWalletAmountZar! * 100).clamp(0, maxSpendableCents);
    return widget.paymentService.previewCheckoutBreakdown(
      clientId: widget.clientId,
      subtotalZar: widget.quote.subtotalPriceZar,
      rawVoucherCode: _appliedVoucherCode,
      maxWalletToApplyCents: chosenCents,
    );
  }

  void _applyVoucher() {
    setState(() {
      _errorBanner = null;
      _attemptNonce++;
      _appliedVoucherCode = _voucherController.text.trim().isEmpty
          ? null
          : _voucherController.text.trim().toUpperCase();
    });
  }

  void _toggleAvailableVoucher(String code) {
    final normalized = code.trim().toUpperCase();
    setState(() {
      _errorBanner = null;
      _attemptNonce++;
      if (_appliedVoucherCode?.toUpperCase() == normalized) {
        _appliedVoucherCode = null;
        _voucherController.clear();
      } else {
        _appliedVoucherCode = normalized;
        _voucherController.text = normalized;
      }
    });
  }

  String _formatVoucherExpiry(DateTime? expiresAtUtc) {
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
    return 'Expires ${local.day} ${months[local.month - 1]}';
  }

  Future<void> _submitPayment() async {
    if (_isProcessing) return;
    setState(() {
      _isProcessing = true;
      _errorBanner = null;
    });

    try {
      final preview = _preview;
      final effectiveMethod = preview.remainingGatewayDueZarCents == 0
          ? PaymentMethodType.walletFullCover
          : _selectedMethod;

      final request = PaymentCheckoutRequest(
        bookingId: widget.bookingId,
        clientId: widget.clientId,
        techId: widget.contract.techId,
        clientEmail: widget.clientEmail,
        quote: widget.quote,
        venueSelection: widget.venueSelection,
        paymentMethod: effectiveMethod,
        preferredCardOrEftProvider: _selectedCardEftProvider,
        voucherCode: preview.appliedVoucherCode,
        maxWalletToApplyCents: preview.walletAppliedZarCents,
        saveCardForFutureBookings: _saveCardToken,
        idempotencyKey: _checkoutIdempotencyKey,
      );

      var receipt = await widget.paymentService.initiateCheckout(
        request,
        lookId: widget.contract.id,
        scheduledAt: widget.scheduledAt ??
            DateTime.now().toUtc().add(const Duration(days: 1)),
      );
      if (!receipt.isConfirmed) {
        receipt = await widget.paymentService.confirmGatewayPayment(
          idempotencyKey: _checkoutIdempotencyKey,
        );
      }

      if (!mounted) return;
      setState(() {
        _confirmedReceipt = receipt;
        _isProcessing = false;
      });
      widget.onCheckoutConfirmed?.call(receipt);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorBanner = _humaniseCheckoutError(error);
        _isProcessing = false;
      });
    }
  }

  String _formatScheduledDateTime(DateTime? dt) {
    if (dt == null) return 'Next available studio slot';
    const weekdays = <String>[
      'Mon',
      'Tue',
      'Wed',
      'Thu',
      'Fri',
      'Sat',
      'Sun',
    ];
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
    final local = dt.toLocal();
    final hh = local.hour.toString().padLeft(2, '0');
    final mm = local.minute.toString().padLeft(2, '0');
    return '${weekdays[local.weekday - 1]}, ${local.day} ${months[local.month - 1]} ${local.year} at $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final preview = _preview;
    final bool lockNavigation = _isProcessing || _confirmedReceipt != null;

    return PopScope(
      canPop: !lockNavigation,
      child: Scaffold(
        backgroundColor: BrandConfig.bgCream,
        appBar: AppBar(
          backgroundColor: BrandConfig.bgCream,
          surfaceTintColor: Colors.transparent,
          automaticallyImplyLeading: !lockNavigation,
          leading: widget.onBack != null
              ? IconButton(
                  key: const Key('checkout_back_button'),
                  tooltip: 'Back to booking summary',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: lockNavigation ? null : widget.onBack,
                )
              : null,
          title: Text(
            'Secure ZAR Checkout',
            style: textTheme.headlineMedium,
          ),
        ),
        body: SafeArea(
          child: _confirmedReceipt != null
              ? _buildConfirmationView(textTheme, _confirmedReceipt!)
              : _buildCheckoutForm(textTheme, preview),
        ),
      ),
    );
  }

  Widget _buildCheckoutForm(
    TextTheme textTheme,
    CheckoutBreakdownPreview preview,
  ) {
    final dueZar = preview.remainingGatewayDueZar;

    return SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _buildBookingAndVenueCard(textTheme),
          const SizedBox(height: 16),
          _buildVoucherAndWalletCard(textTheme, preview),
          const SizedBox(height: 16),
          if (preview.remainingGatewayDueZarCents > 0) ...<Widget>[
            _buildGatewaySelectionCard(textTheme),
            const SizedBox(height: 16),
          ],
          if (_errorBanner != null) ...<Widget>[
            Semantics(
              container: true,
              liveRegion: true,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BrandConfig.errorSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                  border: Border.all(color: BrandConfig.errorTerracotta),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.error_outline_rounded,
                      color: BrandConfig.errorTerracotta,
                      size: 18,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorBanner!,
                        style: textTheme.bodyMedium?.copyWith(
                          color: BrandConfig.espresso,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
          ],
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 54),
            child: ElevatedButton(
              key: const Key('checkout_pay_button'),
              onPressed: _isProcessing ? null : _submitPayment,
              style: ElevatedButton.styleFrom(
                backgroundColor: BrandConfig.roseDark,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                ),
              ),
              child: Text(
                _isProcessing
                    ? 'Processing payment...'
                    : (preview.remainingGatewayDueZarCents == 0
                        ? 'Confirm Booking with Glossit Wallet'
                        : 'Pay ${_formatZar(dueZar)} Securely'),
                style: textTheme.titleMedium?.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildBookingAndVenueCard(TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            widget.contract.title,
            style: textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'With ${widget.contract.techDisplayName} • Est. ${BrandConfig.formatDuration(widget.quote.totalDurationMinutes)}',
            style: textTheme.bodyMedium?.copyWith(color: BrandConfig.textMuted),
          ),
          const SizedBox(height: 8),
          Row(
            children: <Widget>[
              const Icon(
                Icons.event_outlined,
                size: 16,
                color: BrandConfig.roseDark,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  _formatScheduledDateTime(widget.scheduledAt),
                  key: const Key('checkout_scheduled_datetime_label'),
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.espresso,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: BrandConfig.sageSoft,
              borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.storefront_outlined,
                  size: 18,
                  color: BrandConfig.sageSuccess,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Verified Commercial Venue: ${widget.venueSelection.venue.name} '
                    '(${widget.venueSelection.venue.city})',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.espresso,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVoucherAndWalletCard(
    TextTheme textTheme,
    CheckoutBreakdownPreview preview,
  ) {
    final availableVouchers = widget.paymentService.walletService.voucherService
        .availableVouchersForUser(widget.clientId);

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text('Wallet & Promo Voucher', style: textTheme.titleMedium),
          ),
          const SizedBox(height: 12),
          Row(
            children: <Widget>[
              Expanded(
                child: TextField(
                  key: const Key('checkout_voucher_input'),
                  controller: _voucherController,
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _applyVoucher(),
                  decoration: InputDecoration(
                    labelText: 'Promo or apology voucher code',
                    hintText: 'e.g. GLOSSIT_CARE_50 or GLOSSITWELCOME50',
                    filled: true,
                    fillColor: BrandConfig.bgCream,
                    border: OutlineInputBorder(
                      borderRadius:
                          BorderRadius.circular(BrandConfig.inputRadius),
                      borderSide:
                          const BorderSide(color: Color(0xFFA89592)),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              OutlinedButton(
                key: const Key('checkout_apply_voucher_button'),
                onPressed: _applyVoucher,
                child: const Text('Apply'),
              ),
            ],
          ),
          if (preview.voucherMessage != null) ...<Widget>[
            const SizedBox(height: 8),
            Semantics(
              container: true,
              liveRegion: true,
              child: Text(
                preview.voucherMessage!,
                style: textTheme.bodySmall?.copyWith(
                  color: preview.voucherDiscountZarCents > 0
                      ? const Color(0xFF3D6B55)
                      : BrandConfig.espresso,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
          if (availableVouchers.isNotEmpty) ...<Widget>[
            const SizedBox(height: 14),
            Text(
              'Or select 1 available voucher (soonest expiry first)',
              style: textTheme.bodySmall?.copyWith(
                color: BrandConfig.textMuted,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 8),
            for (final v in availableVouchers) ...<Widget>[
              Builder(
                builder: (context) {
                  final isSelected =
                      _appliedVoucherCode?.toUpperCase() == v.code.toUpperCase();
                  final meetsMinSpend =
                      widget.quote.subtotalPriceZar >= v.minSpendZar;
                  final discountLabel =
                      v.discountType == VoucherDiscountType.fixedZar
                          ? 'R${v.discountValue} off'
                          : '${v.discountValue}% off';
                  return InkWell(
                    key: Key('checkout_voucher_option_${v.code}'),
                    borderRadius:
                        BorderRadius.circular(BrandConfig.inputRadius),
                    onTap: () => _toggleAvailableVoucher(v.code),
                    child: Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? BrandConfig.blushSoft
                            : BrandConfig.bgCream,
                        borderRadius:
                            BorderRadius.circular(BrandConfig.inputRadius),
                        border: Border.all(
                          color: isSelected
                              ? BrandConfig.rosePrimary
                              : BrandConfig.borderWarm,
                          width: isSelected ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: <Widget>[
                          Icon(
                            isSelected
                                ? Icons.radio_button_checked_rounded
                                : Icons.radio_button_off_rounded,
                            size: 20,
                            color: isSelected
                                ? BrandConfig.roseDark
                                : BrandConfig.textMuted,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  '${v.code} \u2022 $discountLabel',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: BrandConfig.espresso,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${_formatVoucherExpiry(v.expiresAtUtc)} \u2022 Min R${v.minSpendZar}${meetsMinSpend ? '' : ' (subtotal too low)'}',
                                  style: textTheme.labelSmall?.copyWith(
                                    color: meetsMinSpend
                                        ? BrandConfig.textMuted
                                        : BrandConfig.errorTerracotta,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ],
          ],
          const Divider(height: 24, color: BrandConfig.borderWarm),
          if (preview.walletAvailableZarCents > 0) ...<Widget>[
            _buildWalletControls(textTheme, preview),
            const Divider(height: 24, color: BrandConfig.borderWarm),
          ],
          _priceRow(
            textTheme,
            'Booking Subtotal',
            _formatZar(preview.grossTotalZar),
          ),
          if (preview.voucherDiscountZarCents > 0) ...<Widget>[
            const SizedBox(height: 6),
            _priceRow(
              textTheme,
              'Voucher Discount',
              '-${_formatZar(preview.voucherDiscountZar)}',
              valueColor: const Color(0xFF3D6B55),
            ),
          ],
          if (preview.walletAvailableZarCents > 0) ...<Widget>[
            const SizedBox(height: 6),
            _priceRow(
              textTheme,
              'Wallet Credit Applied',
              '-${_formatZar(preview.walletAppliedZar)}',
              valueColor: preview.walletAppliedZarCents > 0
                  ? const Color(0xFF3D6B55)
                  : BrandConfig.textMuted,
            ),
          ],
          const Divider(height: 20, color: BrandConfig.borderWarm),
          _priceRow(
            textTheme,
            'Remaining Due Today',
            _formatZar(preview.remainingGatewayDueZar),
            isBold: true,
          ),
        ],
      ),
    );
  }

  Widget _buildWalletControls(
    TextTheme textTheme,
    CheckoutBreakdownPreview preview,
  ) {
    final int afterVoucherCents =
        (preview.grossTotalZarCents - preview.voucherDiscountZarCents)
            .clamp(0, preview.grossTotalZarCents);
    final int maxUsableZar =
        (preview.walletAvailableZarCents.clamp(0, afterVoucherCents)) ~/ 100;
    final int currentZar = (_selectedWalletAmountZar ?? maxUsableZar)
        .clamp(0, maxUsableZar);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Material(
          type: MaterialType.transparency,
          child: SwitchListTile.adaptive(
            key: const Key('checkout_use_wallet_switch'),
            contentPadding: EdgeInsets.zero,
            activeTrackColor: BrandConfig.roseDark,
            title: Text(
              'Use wallet balance (${_formatZar(preview.walletAvailableZar)} available)',
              style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
            ),
            subtitle: const Text(
              'Choose how much of your wallet credit to put towards this booking.',
            ),
            value: _useWalletBalance,
            onChanged: (value) => setState(() {
              _attemptNonce++;
              _useWalletBalance = value;
            }),
          ),
        ),
        if (_useWalletBalance && maxUsableZar > 0) ...<Widget>[
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text(
                'Amount to use from wallet',
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.textMuted,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Text(
                'R$currentZar of R$maxUsableZar',
                key: const Key('checkout_wallet_chosen_label'),
                style: textTheme.titleSmall?.copyWith(
                  color: BrandConfig.roseDark,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          Slider(
            key: const Key('checkout_wallet_slider'),
            value: currentZar.toDouble(),
            min: 0,
            max: maxUsableZar.toDouble(),
            divisions: maxUsableZar > 0 ? maxUsableZar : 1,
            activeColor: BrandConfig.roseDark,
            label: 'R$currentZar',
            onChanged: (value) {
              setState(() {
                _attemptNonce++;
                _selectedWalletAmountZar = value.round();
              });
            },
          ),
        ],
      ],
    );
  }

  Widget _buildGatewaySelectionCard(TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Semantics(
            header: true,
            child: Text('Peach Payments ZAR Checkout', style: textTheme.titleMedium),
          ),
          const SizedBox(height: 12),
          _methodOption(
            key: const Key('payment_method_card'),
            method: PaymentMethodType.card,
            title: 'Debit or Credit Card',
            subtitle: 'Peach Payments: Visa, Mastercard, Apple Pay & Google Pay',
            icon: Icons.credit_card_rounded,
          ),
          const SizedBox(height: 10),
          _methodOption(
            key: const Key('payment_method_eft'),
            method: PaymentMethodType.instantEft,
            title: 'Instant EFT / Pay by Bank',
            subtitle: 'Capitec Pay, FNB, Standard Bank, Absa, Nedbank & TymeBank',
            icon: Icons.account_balance_outlined,
          ),
          if (_selectedMethod == PaymentMethodType.card) ...<Widget>[
            const SizedBox(height: 8),
            Material(
              type: MaterialType.transparency,
              child: SwitchListTile.adaptive(
                key: const Key('checkout_save_card_switch'),
                contentPadding: EdgeInsets.zero,
                activeTrackColor: BrandConfig.roseDark,
                title: const Text('Save card securely for faster rebooking'),
                subtitle: const Text(
                  'Your card details are tokenised and encrypted by Peach Payments.',
                ),
                value: _saveCardToken,
                onChanged: (value) => setState(() => _saveCardToken = value),
              ),
            ),
          ],
          const SizedBox(height: 8),
          Text(
            'Phase 1 policy: cancel before the 15-minute start cutoff for an automatic 100% Glossit Wallet refund.',
            style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _methodOption({
    required Key key,
    required PaymentMethodType method,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final selected = _selectedMethod == method;
    return Semantics(
      button: true,
      selected: selected,
      inMutuallyExclusiveGroup: true,
      excludeSemantics: true,
      label: '$title, $subtitle',
      child: InkWell(
        key: key,
        borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
        onTap: () => setState(() {
          _attemptNonce++;
          _selectedMethod = method;
        }),
        child: Container(
          constraints: const BoxConstraints(minHeight: 56),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: selected ? BrandConfig.blushSoft : BrandConfig.bgCream,
            borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
            border: Border.all(
              color: selected ? BrandConfig.roseDark : const Color(0xFFA89592),
              width: selected ? 1.5 : 1,
            ),
          ),
          child: Row(
            children: <Widget>[
              Icon(
                icon,
                color: selected ? BrandConfig.roseDark : BrandConfig.espresso,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: BrandConfig.espresso,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 12,
                        color: BrandConfig.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                selected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_unchecked,
                color: selected ? BrandConfig.roseDark : BrandConfig.textMuted,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmationView(
    TextTheme textTheme,
    PaymentCheckoutReceipt receipt,
  ) {
    final pinDigitsLabel = receipt.clientBookingPin == null
        ? ''
        : receipt.clientBookingPin!.split('').join(' ');

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Container(
        padding: const EdgeInsets.all(24),
        decoration: BoxDecoration(
          color: BrandConfig.surfaceCard,
          borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
          border: Border.all(color: BrandConfig.borderWarm),
          boxShadow: BrandConfig.softCardShadow,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Icon(
              Icons.verified_rounded,
              color: Color(0xFF3D6B55),
              size: 48,
            ),
            const SizedBox(height: 12),
            Semantics(
              header: true,
              child: Text(
                'Booking Confirmed',
                textAlign: TextAlign.center,
                style: textTheme.headlineMedium,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              'Reference: ${receipt.reference} (${receipt.provider.displayName})',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium?.copyWith(color: BrandConfig.textMuted),
            ),
            const SizedBox(height: 20),
            if (receipt.clientBookingPin != null)
              Container(
                key: const Key('checkout_confirmed_pin_card'),
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.roseDark),
                ),
                child: Column(
                  children: <Widget>[
                    Text(
                      'Your Session PIN',
                      style: textTheme.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    Semantics(
                      label: '4-digit start PIN: $pinDigitsLabel',
                      child: ExcludeSemantics(
                        child: Text(
                          receipt.clientBookingPin!,
                          style: textTheme.headlineLarge?.copyWith(
                            fontFamily: BrandConfig.bodyFontFamily,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 6,
                            color: BrandConfig.espresso,
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Share this PIN only when you are seated at the verified venue.',
                      textAlign: TextAlign.center,
                      style: textTheme.bodySmall,
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 20),
            ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: ElevatedButton(
                key: const Key('checkout_done_button'),
                onPressed: widget.onViewBookings ??
                    () => Navigator.of(context).maybePop(),
                style: ElevatedButton.styleFrom(
                  backgroundColor: BrandConfig.roseDark,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                  ),
                ),
                child: Text(
                  widget.onViewBookings != null ? 'View My Bookings' : 'Done',
                  style: textTheme.titleMedium?.copyWith(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _priceRow(
    TextTheme textTheme,
    String label,
    String value, {
    Color? valueColor,
    bool isBold = false,
  }) {
    final style = (isBold ? textTheme.titleMedium : textTheme.bodyMedium)
        ?.copyWith(
      fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
    );
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(child: Text(label, style: style)),
        Text(
          value,
          style: style?.copyWith(
            color: valueColor ?? BrandConfig.espresso,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
