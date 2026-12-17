import 'package:material_ui/material_ui.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../../core/config/brand_config.dart';
import '../../../venue/domain/models/commercial_venue.dart';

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
    this.bookedLookPhotoUrl,
    this.completionPhotoUrl,
    this.scheduledAtUtc,
    this.venueId,
    this.venueAddress,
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
  final String? bookedLookPhotoUrl;
  final String? completionPhotoUrl;
  final DateTime? scheduledAtUtc;
  final String? venueId;
  final String? venueAddress;

  ActiveBookingSummary copyWith({
    BookingLifecycleStage? stage,
    String? statusNote,
    String? bookedLookPhotoUrl,
    String? completionPhotoUrl,
    DateTime? scheduledAtUtc,
    String? venueId,
    String? venueAddress,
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
      bookedLookPhotoUrl: bookedLookPhotoUrl ?? this.bookedLookPhotoUrl,
      completionPhotoUrl: completionPhotoUrl ?? this.completionPhotoUrl,
      scheduledAtUtc: scheduledAtUtc ?? this.scheduledAtUtc,
      venueId: venueId ?? this.venueId,
      venueAddress: venueAddress ?? this.venueAddress,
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
    this.onShareFinishedSet,
    this.venueById,
    this.launchDirectionsOverride,
    this.appBarActions,
  });

  final List<ActiveBookingSummary> bookings;
  final VoidCallback onBrowseLooks;
  final VoidCallback onOpenWallet;
  final void Function(ActiveBookingSummary booking) onClientLateCancel;
  final void Function(ActiveBookingSummary booking, String reason)?
      onSubmitDispute;
  final Future<void> Function(ActiveBookingSummary booking)? onShareFinishedSet;
  final Map<String, CommercialVenue>? venueById;
  final Future<bool> Function(Uri uri)? launchDirectionsOverride;
  final List<Widget>? appBarActions;

  static bool _isUpcomingStage(BookingLifecycleStage stage) {
    return stage == BookingLifecycleStage.confirmed ||
        stage == BookingLifecycleStage.inProgress;
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final upcomingBookings =
        bookings.where((b) => _isUpcomingStage(b.stage)).toList(growable: false);
    final pastBookings =
        bookings.where((b) => !_isUpcomingStage(b.stage)).toList(growable: false);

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
                  if (upcomingBookings.isNotEmpty) ...<Widget>[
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
                    const SizedBox(height: 18),
                    _buildSectionHeader(
                      textTheme,
                      title: 'Upcoming',
                      count: upcomingBookings.length,
                      sectionKey: const Key('bookings_section_upcoming'),
                    ),
                    const SizedBox(height: 10),
                    for (final booking in upcomingBookings) ...<Widget>[
                      _BookingCard(
                        booking: booking,
                        venue: (booking.venueId != null && venueById != null)
                            ? venueById![booking.venueId!]
                            : null,
                        launchDirectionsOverride: launchDirectionsOverride,
                        onOpenWallet: onOpenWallet,
                        onClientLateCancel: () => onClientLateCancel(booking),
                        onSubmitDispute: onSubmitDispute != null
                            ? (reason) => onSubmitDispute!(booking, reason)
                            : null,
                        onShareFinishedSet: onShareFinishedSet != null
                            ? () => onShareFinishedSet!(booking)
                            : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                  if (pastBookings.isNotEmpty) ...<Widget>[
                    if (upcomingBookings.isNotEmpty) const SizedBox(height: 8),
                    _buildSectionHeader(
                      textTheme,
                      title: 'Past & Cancelled',
                      count: pastBookings.length,
                      sectionKey: const Key('bookings_section_past'),
                    ),
                    const SizedBox(height: 10),
                    for (final booking in pastBookings) ...<Widget>[
                      _BookingCard(
                        booking: booking,
                        venue: (booking.venueId != null && venueById != null)
                            ? venueById![booking.venueId!]
                            : null,
                        launchDirectionsOverride: launchDirectionsOverride,
                        onOpenWallet: onOpenWallet,
                        onClientLateCancel: () => onClientLateCancel(booking),
                        onSubmitDispute: onSubmitDispute != null
                            ? (reason) => onSubmitDispute!(booking, reason)
                            : null,
                        onShareFinishedSet: onShareFinishedSet != null
                            ? () => onShareFinishedSet!(booking)
                            : null,
                      ),
                      const SizedBox(height: 14),
                    ],
                  ],
                ],
              ),
      ),
    );
  }

  Widget _buildSectionHeader(
    TextTheme textTheme, {
    required String title,
    required int count,
    required Key sectionKey,
  }) {
    return Row(
      key: sectionKey,
      children: <Widget>[
        Text(title, style: textTheme.titleLarge),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
          decoration: BoxDecoration(
            color: BrandConfig.blushSoft,
            borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
          ),
          child: Text(
            '$count',
            style: textTheme.labelSmall?.copyWith(
              color: BrandConfig.espresso,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
      ],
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
    this.venue,
    this.launchDirectionsOverride,
    required this.onOpenWallet,
    required this.onClientLateCancel,
    this.onSubmitDispute,
    this.onShareFinishedSet,
  });

  final ActiveBookingSummary booking;
  final CommercialVenue? venue;
  final Future<bool> Function(Uri uri)? launchDirectionsOverride;
  final VoidCallback onOpenWallet;
  final VoidCallback onClientLateCancel;
  final ValueChanged<String>? onSubmitDispute;
  final Future<void> Function()? onShareFinishedSet;

  Uri _buildMapsUri() {
    final lat = venue?.latitude;
    final lng = venue?.longitude;
    final String query;
    if (lat != null && lng != null) {
      query = '$lat,$lng';
    } else {
      final venueAddr = venue?.address.trim();
      final bookingAddr = booking.venueAddress?.trim();
      if (venueAddr != null && venueAddr.isNotEmpty) {
        query = '${venue!.name}, $venueAddr, ${venue!.city}';
      } else if (bookingAddr != null && bookingAddr.isNotEmpty) {
        query = '${booking.venueName}, $bookingAddr, ${booking.city}';
      } else {
        query = '${booking.venueName}, ${booking.city}';
      }
    }
    return Uri.https(
      'www.google.com',
      '/maps/search/',
      <String, String>{'api': '1', 'query': query},
    );
  }

  Future<void> _openDirections(BuildContext context) async {
    final uri = _buildMapsUri();
    var launched = false;
    try {
      launched = launchDirectionsOverride != null
          ? await launchDirectionsOverride!(uri)
          : await launchUrl(uri, mode: LaunchMode.externalApplication);
    } catch (_) {
      launched = false;
    }
    if (!launched && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Could not open Maps for ${booking.venueName}.',
          ),
        ),
      );
    }
  }

  /// Never leak internal tech payout ledger copy onto the client card.
  String? _clientFacingStatusNote(bool isCompleted) {
    final raw = booking.statusNote?.trim();
    if (raw == null || raw.isEmpty) {
      return isCompleted
          ? 'Your appointment is complete. Tap above to view or share your finished set.'
          : null;
    }
    final lower = raw.toLowerCase();
    if (lower.contains('net earnings') ||
        lower.contains('payout ledger') ||
        lower.contains('85%')) {
      return 'Your appointment is complete. Tap above to view or share your finished set.';
    }
    return raw;
  }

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
                  onPressed: () => _openDirections(context),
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
                onPressed: () => _openFinishedSetSheet(context),
                icon: const Icon(Icons.photo_library_outlined, size: 18),
                label: const Text('View Finished Set / Report Issue'),
              ),
            ),
          ],
          if (_clientFacingStatusNote(isCompleted) != null) ...<Widget>[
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
                      _clientFacingStatusNote(isCompleted)!,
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

  Future<void> _shareFinishedSet(BuildContext context) async {
    if (onShareFinishedSet != null) {
      await onShareFinishedSet!();
      return;
    }
    final photoLine = (booking.completionPhotoUrl != null &&
            booking.completionPhotoUrl!.startsWith('https://'))
        ? '\n${booking.completionPhotoUrl!}'
        : '';
    final message =
        'Fresh "${booking.lookTitle}" set by ${booking.techName} at ${booking.venueName} (${booking.city}) booked on Glossit!$photoLine';
    try {
      await SharePlus.instance.share(
        ShareParams(
          text: message,
          subject: 'My new nails from Glossit',
        ),
      );
    } catch (_) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not open the share sheet right now.'),
        ),
      );
    }
  }

  Widget _buildPhotoComparisonTile({
    required TextTheme textTheme,
    required String label,
    required String? imageUrl,
    required Color fallbackBg,
    required Color fallbackIconColor,
    required IconData fallbackIcon,
  }) {
    final hasNetworkImage =
        imageUrl != null && imageUrl.startsWith('https://');
    return Container(
      height: 140,
      decoration: BoxDecoration(
        color: fallbackBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: Stack(
          fit: StackFit.expand,
          children: <Widget>[
            if (hasNetworkImage)
              Image.network(
                imageUrl,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => Center(
                  child: Icon(fallbackIcon, color: fallbackIconColor, size: 30),
                ),
              )
            else
              Center(
                child: Icon(fallbackIcon, color: fallbackIconColor, size: 30),
              ),
            Positioned(
              left: 8,
              right: 8,
              bottom: 8,
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                decoration: BoxDecoration(
                  color: const Color(0xEBFAF6F5),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(
                  label,
                  textAlign: TextAlign.center,
                  style: textTheme.labelSmall?.copyWith(
                    color: BrandConfig.espresso,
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

  void _openFinishedSetSheet(BuildContext context) {
    final reasonController = TextEditingController();
    var showReportForm = false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        final platform = Theme.of(sheetContext).platform;
        final bool isApple = platform == TargetPlatform.iOS ||
            platform == TargetPlatform.macOS;
        final IconData shareIcon =
            isApple ? Icons.ios_share_rounded : Icons.share_rounded;

        return StatefulBuilder(
          builder: (modalContext, setSheetState) {
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                18,
                20,
                MediaQuery.of(sheetContext).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      showReportForm ? 'Report an Issue' : 'Your Finished Set',
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      showReportForm
                          ? 'Tell us what did not match your booked nail look so Glossit Support can review both photos.'
                          : 'Here is your booked look alongside the live photo taken by ${booking.techName} at the end of your appointment.',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: _buildPhotoComparisonTile(
                            textTheme: textTheme,
                            label: 'Booked Look',
                            imageUrl: booking.bookedLookPhotoUrl,
                            fallbackBg: BrandConfig.blushSoft,
                            fallbackIconColor: BrandConfig.roseDark,
                            fallbackIcon: Icons.spa_outlined,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _buildPhotoComparisonTile(
                            textTheme: textTheme,
                            label: 'Finished Nails',
                            imageUrl: booking.completionPhotoUrl,
                            fallbackBg: BrandConfig.sageSoft,
                            fallbackIconColor: BrandConfig.sageSuccess,
                            fallbackIcon: Icons.photo_camera_outlined,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    if (!showReportForm) ...<Widget>[
                      Container(
                        key: const Key('client_variation_disclaimer'),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: BrandConfig.surfaceCard,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: BrandConfig.borderWarm),
                        ),
                        child: Text(
                          'Please note: if you requested a different colour, length, or slight variation during your appointment, your finished set may differ slightly from the original look photo.',
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                            height: 1.4,
                          ),
                        ),
                      ),
                      const SizedBox(height: 14),
                      ElevatedButton.icon(
                        key: const Key('client_share_finished_set_button'),
                        onPressed: () => _shareFinishedSet(context),
                        icon: Icon(shareIcon, size: 18),
                        label: const Text('Share to Socials'),
                      ),
                      const SizedBox(height: 10),
                      OutlinedButton.icon(
                        key: const Key('client_open_report_issue_button'),
                        onPressed: () =>
                            setSheetState(() => showReportForm = true),
                        icon: const Icon(Icons.flag_outlined, size: 18),
                        label: const Text('Report an Issue'),
                      ),
                    ] else ...<Widget>[
                      TextField(
                        key: const Key('client_dispute_reason_input'),
                        controller: reasonController,
                        maxLines: 3,
                        decoration: const InputDecoration(
                          labelText: 'What did not match?',
                          hintText:
                              'Describe the issue so our team can review both photos',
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
                        child: const Text('Submit Issue'),
                      ),
                      const SizedBox(height: 8),
                      TextButton(
                        key: const Key('client_dispute_back_button'),
                        onPressed: () =>
                            setSheetState(() => showReportForm = false),
                        child: const Text('Back to Finished Set'),
                      ),
                    ],
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }
}
