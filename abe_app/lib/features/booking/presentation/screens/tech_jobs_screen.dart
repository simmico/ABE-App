import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import 'client_bookings_screen.dart';

/// Nail Tech Jobs tab linking active studio bookings directly to the
/// Biometric + 4-Digit PIN Start Lock and Live Camera Completion Lock.
class TechJobsScreen extends StatelessWidget {
  const TechJobsScreen({
    super.key,
    required this.bookings,
    required this.onStartAppointment,
    required this.onCompleteAppointment,
    required this.onTechCancelBooking,
  });

  final List<ActiveBookingSummary> bookings;
  final void Function(ActiveBookingSummary booking) onStartAppointment;
  final void Function(ActiveBookingSummary booking) onCompleteAppointment;
  final void Function(ActiveBookingSummary booking) onTechCancelBooking;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Studio Appointments'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.lock_outline_rounded,
                    color: BrandConfig.roseDark,
                    size: 20,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Start Lock requires your biometric check and the client\'s 4-digit PIN. Completion Lock requires a live in-app camera photo to release 85% net earnings.',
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
              _TechJobCard(
                booking: booking,
                onStart: () => onStartAppointment(booking),
                onComplete: () => onCompleteAppointment(booking),
                onTechCancel: () => onTechCancelBooking(booking),
              ),
              const SizedBox(height: 14),
            ],
          ],
        ),
      ),
    );
  }
}

class _TechJobCard extends StatelessWidget {
  const _TechJobCard({
    required this.booking,
    required this.onStart,
    required this.onComplete,
    required this.onTechCancel,
  });

  final ActiveBookingSummary booking;
  final VoidCallback onStart;
  final VoidCallback onComplete;
  final VoidCallback onTechCancel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final int abeFeeZar = (booking.totalPriceZar * 0.15).round();
    final int chairFeeZar = booking.isPartnerChair ? booking.chairFeeZar : 0;
    final int netEarningsZar =
        (booking.totalPriceZar - abeFeeZar - chairFeeZar).clamp(0, booking.totalPriceZar);
    final bool isConfirmed = booking.stage == BookingLifecycleStage.confirmed;
    final bool isInProgress = booking.stage == BookingLifecycleStage.inProgress;
    final bool isCompleted = booking.stage == BookingLifecycleStage.completed;

    return Container(
      key: Key('tech_job_card_${booking.bookingId}'),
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
                  color: isCompleted
                      ? BrandConfig.sageSoft
                      : BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                ),
                child: Text(
                  booking.stage.label,
                  style: textTheme.labelMedium?.copyWith(
                    color: isCompleted
                        ? BrandConfig.sageSuccess
                        : BrandConfig.roseDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                booking.isPartnerChair && chairFeeZar > 0
                    ? 'Net R$netEarningsZar (after 15% + R$chairFeeZar chair)'
                    : 'Net R$netEarningsZar (85%)',
                style: textTheme.titleSmall?.copyWith(
                  color: BrandConfig.sageSuccess,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            booking.lookTitle,
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Client: ${booking.clientName} • ${booking.scheduledLabel}',
            style: textTheme.bodySmall?.copyWith(
              color: BrandConfig.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${booking.venueName} (${booking.city}) • ${booking.durationMinutes} mins',
            style: textTheme.bodySmall?.copyWith(color: BrandConfig.espresso),
          ),
          if (booking.isPartnerChair && isConfirmed) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: BrandConfig.champagneSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: BrandConfig.champagne),
              ),
              child: Text(
                'Partner Chair Prep: Arrive 15 mins early to set up your kit (bring your own lamp, gels, and tools).'
                '${booking.salonHouseNote != null ? ' House note: ${booking.salonHouseNote}' : ''}',
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (isConfirmed) ...<Widget>[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: Key('tech_start_job_${booking.bookingId}'),
                onPressed: onStart,
                icon: const Icon(Icons.lock_open_rounded, size: 18),
                label: const Text('Start Appointment (Biometric + PIN)'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onTechCancel,
                icon: const Icon(Icons.event_busy_outlined, size: 18),
                label: const Text('Cancel as Tech (100% Client Wallet + Voucher)'),
              ),
            ),
          ] else if (isInProgress) ...<Widget>[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: Key('tech_complete_job_${booking.bookingId}'),
                onPressed: onComplete,
                icon: const Icon(Icons.camera_alt_outlined, size: 18),
                label: const Text('Complete with Live Camera Photo'),
              ),
            ),
          ] else if (booking.statusNote != null) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandConfig.bgCream,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Text(
                booking.statusNote!,
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }
}
