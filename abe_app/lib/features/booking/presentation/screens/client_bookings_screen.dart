import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';

/// Lifecycle status for an active appointment in the ABE app shell.
enum BookingLifecycleStage {
  confirmed('Confirmed'),
  inProgress('In Progress'),
  completed('Completed'),
  cancelledByClient('Cancelled (75/25 Split)'),
  cancelledByTech('Cancelled by Tech (100% + Voucher)');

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
    );
  }
}

/// Client Bookings tab showing confirmed appointments, verified studio venues,
/// the randomised 4-digit start PIN, and the 75/25 late cancellation action.
class ClientBookingsScreen extends StatelessWidget {
  const ClientBookingsScreen({
    super.key,
    required this.bookings,
    required this.onBrowseLooks,
    required this.onOpenWallet,
    required this.onClientLateCancel,
  });

  final List<ActiveBookingSummary> bookings;
  final VoidCallback onBrowseLooks;
  final VoidCallback onOpenWallet;
  final void Function(ActiveBookingSummary booking) onClientLateCancel;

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
          const SizedBox(width: 8),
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
                            'Your randomised 4-digit PIN unlocks your appointment at the studio. Never share it before arriving at the verified venue.',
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
  });

  final ActiveBookingSummary booking;
  final VoidCallback onOpenWallet;
  final VoidCallback onClientLateCancel;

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
                'R${booking.totalPriceZar} • ${booking.durationMinutes} mins',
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
                          'CLIENT START PIN',
                          style: textTheme.labelSmall?.copyWith(
                            color: BrandConfig.textMuted,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.9,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Show this to ${booking.techName} at the studio',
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
                  onPressed: onClientLateCancel,
                  icon: const Icon(Icons.cancel_outlined, size: 18),
                  label: const Text('Late Cancel (75/25 Split)'),
                ),
              ],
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
}
