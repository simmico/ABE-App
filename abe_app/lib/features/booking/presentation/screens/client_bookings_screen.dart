import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';

/// Lifecycle status for an active appointment in the Glossit app shell.
enum BookingLifecycleStage {
  confirmed('Confirmed'),
  inProgress('In Progress'),
  completed('Completed'),
  cancelledByClient('Cancelled'),
  cancelledByTech('Cancelled by Artist');

  const BookingLifecycleStage(this.label);

  final String label;
}

/// Lightweight summary of a client booking shared across Client and Tech tabs.
class ActiveBookingSummary {
  const ActiveBookingSummary({
    required this.bookingId,
    required this.lookTitle,
    required this.techId,
    required this.techName,
    required this.clientName,
    required this.venueName,
    required this.city,
    required this.totalPriceZar,
    required this.durationMinutes,
    required this.clientStartPin,
    required this.scheduledLabel,
    this.stage = BookingLifecycleStage.confirmed,
    this.statusNote,
    this.isPartnerChair = false,
    this.chairFeeZar = 0,
    this.salonHouseNote,
    this.isWithin24Hours = true,
  });

  final String bookingId;
  final String lookTitle;
  final String techId;
  final String techName;
  final String clientName;
  final String venueName;
  final String city;
  final int totalPriceZar;
  final int durationMinutes;
  final String clientStartPin;
  final String scheduledLabel;
  final BookingLifecycleStage stage;
  final String? statusNote;
  final bool isPartnerChair;
  final int chairFeeZar;
  final String? salonHouseNote;
  final bool isWithin24Hours;

  ActiveBookingSummary copyWith({
    BookingLifecycleStage? stage,
    String? statusNote,
  }) {
    return ActiveBookingSummary(
      bookingId: bookingId,
      lookTitle: lookTitle,
      techId: techId,
      techName: techName,
      clientName: clientName,
      venueName: venueName,
      city: city,
      totalPriceZar: totalPriceZar,
      durationMinutes: durationMinutes,
      clientStartPin: clientStartPin,
      scheduledLabel: scheduledLabel,
      stage: stage ?? this.stage,
      statusNote: statusNote ?? this.statusNote,
      isPartnerChair: isPartnerChair,
      chairFeeZar: chairFeeZar,
      salonHouseNote: salonHouseNote,
      isWithin24Hours: isWithin24Hours,
    );
  }
}

/// Client Bookings tab showing confirmed appointments, verified studio venues,
/// the randomised 4-digit start PIN, and the Phase 1 100% Glossit Wallet
/// cancellation action (before the 15-minute no-show cutoff).
class ClientBookingsScreen extends StatelessWidget {
  const ClientBookingsScreen({
    super.key,
    required this.bookings,
    required this.onBrowseLooks,
    required this.onOpenWallet,
    required this.onClientLateCancel,
    this.onSubmitDispute,
    this.appBarActions,
  });

  final List<ActiveBookingSummary> bookings;
  final VoidCallback onBrowseLooks;
  final VoidCallback onOpenWallet;
  final void Function(ActiveBookingSummary booking) onClientLateCancel;
  final void Function(ActiveBookingSummary booking, String reason)?
      onSubmitDispute;
  final List<Widget>? appBarActions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('My Bookings'),
        actions: <Widget>[
          TextButton.icon(
            onPressed: onBrowseLooks,
            icon: const Icon(Icons.add_rounded, size: 18),
            label: const Text('Book Look'),
          ),
          ...?appBarActions,
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: bookings.isEmpty
            ? _buildEmptyState(textTheme)
            : ListView(
                padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: BrandConfig.blushSoft,
                      borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                      border: Border.all(color: BrandConfig.borderWarm),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        const Icon(
                          Icons.verified_user_outlined,
                          color: BrandConfig.roseDark,
                          size: 20,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Show your 4-digit Session PIN to your nail artist when you arrive to start your appointment.',
                            style: textTheme.bodySmall?.copyWith(
                              color: BrandConfig.espresso,
                              height: 1.4,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  for (final booking in bookings) ...<Widget>[
                    _BookingCard(
                      booking: booking,
                      onOpenWallet: onOpenWallet,
                      onClientLateCancel: () => onClientLateCancel(booking),
                      onSubmitDispute: onSubmitDispute != null
                          ? (reason) => onSubmitDispute!(booking, reason)
                          : null,
                    ),
                    const SizedBox(height: 14),
                  ],
                ],
              ),
      ),
    );
  }

  Widget _buildEmptyState(TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 64,
              height: 64,
              decoration: BoxDecoration(
                color: BrandConfig.blushSoft,
                borderRadius: BorderRadius.circular(20),
              ),
              child: const Icon(
                Icons.calendar_today_outlined,
                color: BrandConfig.roseDark,
                size: 28,
              ),
            ),
            const SizedBox(height: 16),
            Text(
              'No Appointments Yet',
              style: textTheme.headlineMedium,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            Text(
              'Browse verified nail sets in Cape Town and Johannesburg to lock in your exact look and price.',
              style: textTheme.bodyMedium?.copyWith(color: BrandConfig.textMuted),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 20),
            ElevatedButton(
              onPressed: onBrowseLooks,
              child: const Text('Explore Nail Looks'),
            ),
          ],
        ),
      ),
    );
  }
}

class _BookingCard extends StatelessWidget {
  const _BookingCard({
    required this.booking,
    required this.onOpenWallet,
    required this.onClientLateCancel,
    this.onSubmitDispute,
  });

  final ActiveBookingSummary booking;
  final VoidCallback onOpenWallet;
  final VoidCallback onClientLateCancel;
  final ValueChanged<String>? onSubmitDispute;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bool isConfirmed = booking.stage == BookingLifecycleStage.confirmed;
    final bool isCompleted = booking.stage == BookingLifecycleStage.completed;
    final bool isCancelled =
        booking.stage == BookingLifecycleStage.cancelledByClient ||
            booking.stage == BookingLifecycleStage.cancelledByTech;

    final Color badgeBg = isCompleted
        ? BrandConfig.sageSoft
        : isCancelled
            ? BrandConfig.errorSoft
            : BrandConfig.blushSoft;
    final Color badgeFg = isCompleted
        ? BrandConfig.sageSuccess
        : isCancelled
            ? BrandConfig.errorTerracotta
            : BrandConfig.roseDark;

    return Container(
      key: Key('client_booking_card_${booking.bookingId}'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: badgeBg,
                  borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                ),
                child: Text(
                  booking.stage.label,
                  style: textTheme.labelMedium?.copyWith(
                    color: badgeFg,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'R${booking.totalPriceZar} • ${BrandConfig.formatDuration(booking.durationMinutes)}',
                style: textTheme.titleSmall?.copyWith(
                  color: BrandConfig.espresso,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            booking.lookTitle,
            style: textTheme.titleLarge?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Nail Tech: ${booking.techName} • ${booking.scheduledLabel}',
            style: textTheme.bodySmall?.copyWith(
              color: BrandConfig.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 10),
          Row(
            children: <Widget>[
              const Icon(
                Icons.storefront_outlined,
                size: 16,
                color: BrandConfig.sageSuccess,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  '${booking.venueName} (${booking.city}) • Verified Venue',
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.espresso,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          if (isConfirmed) ...<Widget>[
            const SizedBox(height: 14),
            Container(
              key: Key('client_pin_box_${booking.bookingId}'),
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: BrandConfig.bgCream,
                borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                border: Border.all(color: BrandConfig.champagne),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'SESSION PIN',
                          style: textTheme.labelSmall?.copyWith(
                            color: BrandConfig.textMuted,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Show this to ${booking.techName} when you arrive',
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: BrandConfig.espresso,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      booking.clientStartPin,
                      style: textTheme.titleLarge?.copyWith(
                        fontFamily: BrandConfig.bodyFontFamily,
                        color: BrandConfig.surfaceCard,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 10,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton.icon(
                  key: Key('client_directions_${booking.bookingId}'),
                  onPressed: () {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Opening directions to ${booking.venueName} (${booking.city}) in Maps.',
                        ),
                      ),
                    );
                  },
                  icon: const Icon(Icons.directions_outlined, size: 18),
                  label: const Text('Get Directions'),
                ),
                OutlinedButton.icon(
                  key: Key('client_late_cancel_${booking.bookingId}'),
                  onPressed: () => _showCancelConfirmationDialog(context),
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('Cancel Booking'),
                ),
              ],
            ),
          ],
          if (isCompleted) ...<Widget>[
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                key: Key('client_dispute_${booking.bookingId}'),
                onPressed: () => _openDisputeSheet(context),
                icon: const Icon(Icons.compare_outlined, size: 18),
                label: const Text('View Finished Set / Report Issue'),
              ),
            ),
          ],
          if (booking.statusNote != null) ...<Widget>[
            const SizedBox(height: 12),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandConfig.champagneSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Text(
                      booking.statusNote!,
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.espresso,
                      ),
                    ),
                  ),
                  if (isCancelled)
                    TextButton(
                      onPressed: onOpenWallet,
                      child: const Text('View Wallet'),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showCancelConfirmationDialog(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: BrandConfig.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          ),
          title: const Text('Would you like to cancel?'),
          content: Text(
            '100% (R${booking.totalPriceZar}) will be credited straight to your Glossit Wallet to use on your next booking. Self-service cancellations close 15 minutes after your scheduled start time.',
          ),
          actions: <Widget>[
            TextButton(
              key: const Key('cancel_dialog_keep_button'),
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep Booking'),
            ),
            ElevatedButton(
              key: const Key('cancel_dialog_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Yes, Cancel'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      onClientLateCancel();
    }
  }

  void _openDisputeSheet(BuildContext context) {
    final reasonController = TextEditingController();
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return Padding(
          padding: EdgeInsets.fromLTRB(
            20,
            18,
            20,
            MediaQuery.of(sheetContext).viewInsets.bottom + 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Text('Compare Your Finished Set', style: textTheme.headlineSmall),
              const SizedBox(height: 6),
              Text(
                'Check the booked look against the finished photo taken at your appointment.',
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.textMuted,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: <Widget>[
                  Expanded(
                    child: Container(
                      height: 110,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: BrandConfig.blushSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: BrandConfig.borderWarm),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const Icon(Icons.spa_outlined,
                              color: BrandConfig.roseDark),
                          const SizedBox(height: 6),
                          Text(
                            'Booked Look',
                            style: textTheme.labelMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      height: 110,
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: BrandConfig.sageSoft,
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: BrandConfig.borderWarm),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          const Icon(Icons.photo_camera_outlined,
                              color: BrandConfig.sageSuccess),
                          const SizedBox(height: 6),
                          Text(
                            'Finished Nails',
                            style: textTheme.labelMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              TextField(
                key: const Key('client_dispute_reason_input'),
                controller: reasonController,
                maxLines: 2,
                decoration: const InputDecoration(
                  labelText: 'What did not match? (Optional)',
                  hintText: 'Describe the issue so our team can review',
                ),
              ),
              const SizedBox(height: 14),
              ElevatedButton(
                key: const Key('client_dispute_submit_button'),
                onPressed: () {
                  final reason = reasonController.text.trim();
                  Navigator.of(sheetContext).pop();
                  onSubmitDispute?.call(
                    reason.isEmpty
                        ? 'Finished set did not match the booked look.'
                        : reason,
                  );
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'Issue submitted to Glossit Support. We will review both photos and follow up.',
                      ),
                    ),
                  );
                },
                child: const Text('Report an Issue'),
              ),
            ],
          ),
        );
      },
    );
  }
}
