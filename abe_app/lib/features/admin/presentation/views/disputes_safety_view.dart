import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/firebase_backend_service.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../booking/domain/models/appointment_lock_models.dart';
import '../../../disputes/domain/models/dispute_and_audit_models.dart';
import '../../../disputes/domain/services/dispute_resolution_service.dart';
import '../../data/admin_firestore_repository.dart';
import '../../domain/models/cancellation_abuse_model.dart';
import '../../domain/services/admin_command_service.dart';
import '../widgets/admin_inspector_drawer.dart';
import '../widgets/three_photo_evidence_panel.dart';
import '../widgets/warm_metric_card.dart';

/// Workspace 5: Disputes, Cancellations & Safety (replaces DisputeSupportQueueScreen
/// per Wave 1 Item #16).
///
/// Includes:
/// - 3-photo dispute evidence inspector with `Image.network` + tap-to-zoom lightbox
/// - Actual booking amounts (`bookingAmountCents` / `bookings.totalPriceZar`) with zero R450 fallback
/// - `Credit Client Wallet (100%)`, `Release Tech & Salon Payout`, and `Partial Split`
/// - Cancellation abuse & 15-minute no-show cutoff review queue
/// - Live `support_security_alerts` PIN lockout queue
class DisputesSafetyView extends StatefulWidget {
  const DisputesSafetyView({
    super.key,
    required this.actorId,
    required this.actorUacGroup,
    required this.disputeService,
    this.adminService,
    this.repository,
    this.actorIsActive = true,
    this.cityFilter = 'ALL',
    this.searchQuery = '',
    this.onResolveDispute,
    this.onUpdateBookingStatus,
    this.onSyncWrite,
    this.onNotifyFeedback,
  });

  final String actorId;
  final String actorUacGroup;
  final DisputeResolutionService disputeService;
  final AdminCommandService? adminService;
  final AdminFirestoreRepository? repository;
  final bool actorIsActive;
  final String cityFilter;
  final String searchQuery;
  final Future<FirebaseWriteResult> Function({
    required DisputeTicket ticket,
    required String bookingStatus,
  })? onResolveDispute;
  final Future<FirebaseWriteResult> Function({
    required String bookingId,
    required String status,
  })? onUpdateBookingStatus;
  final Future<void> Function({
    required Future<FirebaseWriteResult> Function()? persist,
    required String successMessage,
    VoidCallback? onFailureRollback,
  })? onSyncWrite;
  final void Function(String message, {bool isError})? onNotifyFeedback;

  @override
  State<DisputesSafetyView> createState() => _DisputesSafetyViewState();
}

class _DisputesSafetyViewState extends State<DisputesSafetyView> {
  String? _localBanner;
  bool _localBannerError = false;
  String? _splitTicketId;
  final TextEditingController _splitPctCtrl = TextEditingController(text: '50');

  @override
  void dispose() {
    _splitPctCtrl.dispose();
    super.dispose();
  }

  void _emitFeedback(String message, {bool isError = false}) {
    if (widget.onNotifyFeedback != null) {
      widget.onNotifyFeedback!(message, isError: isError);
    } else if (mounted) {
      setState(() {
        _localBanner = message;
        _localBannerError = isError;
      });
    }
  }

  bool _canResolveDisputes() {
    if (widget.adminService != null) {
      return widget.adminService!.hasActivePermission(
        widget.actorId,
        AbePermissions.disputesResolve,
      );
    }
    return widget.disputeService.uacMatrix.hasPermission(
      userId: widget.actorId,
      uacGroupId: widget.actorUacGroup,
      permissionKey: AbePermissions.disputesResolve,
      isActive: widget.actorIsActive,
    );
  }

  Future<void> _resolveRefund(DisputeTicket ticket) async {
    final confirmed = await AdminInspectorDrawer.confirmAction(
      context: context,
      title: 'Credit Client Wallet (100%)?',
      message:
          'Credit 100% of booking ${ticket.bookingId} to client ${ticket.clientId}\'s closed-loop Glossit Wallet and mark the booking cancelled?',
      confirmLabel: 'Credit Client',
      isDestructive: true,
    );
    if (!confirmed || !mounted) return;

    try {
      await _hydrateMissingAmountIfNeeded(ticket);
      final amountCents = widget.disputeService.resolveBookingAmountCents(ticket);
      const notes =
          'Quality mismatch verified across 3-photo review; credited client Glossit Wallet.';
      final fnRes = await widget.repository?.resolveDisputeViaFunction(
        ticketId: ticket.id,
        resolution: 'resolved_refund_client',
        notes: notes,
      );
      final ranRemoteFunction = fnRes != null && fnRes['mode'] != 'local_domain';
      if (!ranRemoteFunction && widget.onResolveDispute != null) {
        final preview = ticket.copyWith(
          bookingAmountCents: amountCents,
          status: 'resolved_refund_client',
          resolutionNotes: notes,
        );
        final res = await widget.onResolveDispute!(
          ticket: preview,
          bookingStatus: 'cancelled_by_client',
        );
        if (!res.success) {
          _emitFeedback(
            res.errorMessage ?? 'Could not persist dispute resolution.',
            isError: true,
          );
          return;
        }
      }
      widget.disputeService.resolveCreditClientWallet(
        ticketId: ticket.id,
        actorId: widget.actorId,
        actorUacGroup: widget.actorUacGroup,
        actorIsActive: widget.actorIsActive,
        idempotencyKey: 'disp_refund_${ticket.id}',
      );
      if (mounted) setState(() {});
      await _notifyResolved(
        'Dispute ${ticket.id} resolved: credited 100% to client Glossit Wallet.',
      );
    } catch (e) {
      _emitFeedback('Unable to credit client wallet: $e', isError: true);
    }
  }

  Future<void> _resolveReleasePayout(DisputeTicket ticket) async {
    final confirmed = await AdminInspectorDrawer.confirmAction(
      context: context,
      title: 'Release Tech & Salon Payout?',
      message:
          'Release payout for booking ${ticket.bookingId} to nail artist ${ticket.techId} (and Partner Salon if applicable)?',
      confirmLabel: 'Release Payout',
    );
    if (!confirmed || !mounted) return;

    try {
      await _hydrateMissingAmountIfNeeded(ticket);
      final amountCents = widget.disputeService.resolveBookingAmountCents(ticket);
      const notes =
          'Live completion photo matches booked nail look; payout released to nail artist.';
      final fnRes = await widget.repository?.resolveDisputeViaFunction(
        ticketId: ticket.id,
        resolution: 'resolved_payout_tech',
        notes: notes,
      );
      final ranRemoteFunction = fnRes != null && fnRes['mode'] != 'local_domain';
      if (!ranRemoteFunction && widget.onResolveDispute != null) {
        final preview = ticket.copyWith(
          bookingAmountCents: amountCents,
          status: 'resolved_payout_tech',
          resolutionNotes: notes,
        );
        final res = await widget.onResolveDispute!(
          ticket: preview,
          bookingStatus: 'completed',
        );
        if (!res.success) {
          _emitFeedback(
            res.errorMessage ?? 'Could not persist dispute resolution.',
            isError: true,
          );
          return;
        }
      }
      widget.disputeService.resolveReleasePayoutToTech(
        ticketId: ticket.id,
        actorId: widget.actorId,
        actorUacGroup: widget.actorUacGroup,
        actorIsActive: widget.actorIsActive,
        idempotencyKey: 'disp_payout_${ticket.id}',
        notes: notes,
      );
      if (mounted) setState(() {});
      await _notifyResolved(
        'Dispute ${ticket.id} resolved: released payout to nail artist.',
      );
    } catch (e) {
      _emitFeedback('Unable to release tech payout: $e', isError: true);
    }
  }

  Future<void> _resolveSplit(DisputeTicket ticket) async {
    final pct = int.tryParse(_splitPctCtrl.text.trim());
    if (pct == null || pct < 1 || pct > 99) {
      _emitFeedback(
        'Enter a client refund split percentage between 1 and 99.',
        isError: true,
      );
      return;
    }
    final confirmed = await AdminInspectorDrawer.confirmAction(
      context: context,
      title: 'Apply $pct% Client Refund Split?',
      message:
          'Credit $pct% of booking ${ticket.bookingId} to client ${ticket.clientId}\'s Glossit Wallet and release ${100 - pct}% to ${ticket.techId}?',
      confirmLabel: 'Apply Split',
    );
    if (!confirmed || !mounted) return;

    try {
      await _hydrateMissingAmountIfNeeded(ticket);
      final amountCents = widget.disputeService.resolveBookingAmountCents(ticket);
      final notes = 'Partial split approved: $pct% client refund.';
      final fnRes = await widget.repository?.resolveDisputeViaFunction(
        ticketId: ticket.id,
        resolution: 'resolved_split',
        refundSplitClientPct: pct,
        notes: notes,
      );
      final ranRemoteFunction = fnRes != null && fnRes['mode'] != 'local_domain';
      if (!ranRemoteFunction && widget.onResolveDispute != null) {
        final preview = ticket.copyWith(
          bookingAmountCents: amountCents,
          status: 'resolved_split',
          refundSplitClientPct: pct,
          resolutionNotes: notes,
        );
        final res = await widget.onResolveDispute!(
          ticket: preview,
          bookingStatus: 'completed',
        );
        if (!res.success) {
          _emitFeedback(
            res.errorMessage ?? 'Could not persist dispute resolution.',
            isError: true,
          );
          return;
        }
      }
      widget.disputeService.resolvePartialSplit(
        ticketId: ticket.id,
        actorId: widget.actorId,
        actorUacGroup: widget.actorUacGroup,
        actorIsActive: widget.actorIsActive,
        idempotencyKey: 'disp_split_${ticket.id}_$pct',
        refundSplitClientPct: pct,
      );
      if (mounted) setState(() => _splitTicketId = null);
      await _notifyResolved(
        'Dispute ${ticket.id} resolved with $pct% client split.',
      );
    } catch (e) {
      _emitFeedback('Unable to resolve partial split: $e', isError: true);
    }
  }

  Future<void> _hydrateMissingAmountIfNeeded(DisputeTicket ticket) async {
    if (ticket.bookingAmountCents > 0 || widget.repository == null) return;
    final loadedCents =
        await widget.repository!.loadBookingAmountCents(ticket.bookingId);
    if (loadedCents != null && loadedCents > 0) {
      widget.disputeService.registerTicket(
        ticket.copyWith(bookingAmountCents: loadedCents),
        bookingAmountCents: loadedCents,
      );
    }
  }

  Future<void> _notifyResolved(String successMessage) async {
    if (widget.onSyncWrite != null) {
      await widget.onSyncWrite!(
        persist: null,
        successMessage: successMessage,
      );
    } else {
      _emitFeedback(successMessage);
    }
  }

  Future<void> _handleResolveNoShow(CancellationAbuseRecord rec) async {
    final confirmed = await AdminInspectorDrawer.confirmAction(
      context: context,
      title: 'Resolve 15-Minute No-Show?',
      message:
          'Resolve ${rec.displayName}\'s 15-minute no-show cutoff review${rec.latestBookingId != null ? ' for booking ${rec.latestBookingId}' : ''} as cancelled_by_client?',
      confirmLabel: 'Resolve No-Show',
    );
    if (!confirmed || !mounted) return;

    const outcomeStatus = 'cancelled_by_client';
    final prev = rec;
    try {
      widget.adminService!.resolveNoShowReview(
        actorId: widget.actorId,
        recordId: rec.id,
        outcomeStatus: outcomeStatus,
      );
      if (mounted) setState(() {});

      final bookingId = rec.latestBookingId?.trim() ?? '';
      if (bookingId.isNotEmpty) {
        final updater = widget.onUpdateBookingStatus ??
            ({required String bookingId, required String status}) =>
                FirebaseBackendService.instance.updateBookingStatus(
                  bookingId: bookingId,
                  status: status,
                );
        final res = await updater(
          bookingId: bookingId,
          status: outcomeStatus,
        );
        if (!res.success) {
          widget.adminService!.restoreCancellationAbuseRecord(prev);
          if (mounted) setState(() {});
          _emitFeedback(
            res.errorMessage ?? 'Could not update booking status in Firestore.',
            isError: true,
          );
          return;
        }
      }
      await _notifyResolved(
        'Resolved 15-minute no-show review for ${rec.displayName}.',
      );
    } catch (e) {
      widget.adminService!.restoreCancellationAbuseRecord(prev);
      if (mounted) setState(() {});
      _emitFeedback('Could not resolve no-show review: $e', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    late final List<DisputeTicket> allTickets;
    try {
      allTickets = widget.disputeService.getTicketsForStaff(
        actorId: widget.actorId,
        actorUacGroup: widget.actorUacGroup,
        isActive: widget.actorIsActive,
      );
    } catch (_) {
      return AdminSurfaceCard(
        borderColor: BrandConfig.errorTerracotta,
        child: Text(
          'Access denied: active dispute support permission is required.',
          key: const Key('dispute_access_denied_text'),
          style: textTheme.titleMedium?.copyWith(color: BrandConfig.espresso),
        ),
      );
    }

    final q = widget.searchQuery.trim().toLowerCase();
    final tickets = allTickets.where((t) {
      if (widget.cityFilter != 'ALL') {
        final city = widget.adminService?.resolveCityForTech(t.techId);
        if (city != widget.cityFilter) return false;
      }
      if (q.isEmpty) return true;
      return '${t.id} ${t.bookingId} ${t.clientId} ${t.techId} ${t.clientReason}'
          .toLowerCase()
          .contains(q);
    }).toList();

    final canResolve = _canResolveDisputes();
    final abuseRecords = widget.adminService?.cancellationAbuseRecords
            .where((r) {
          if (widget.cityFilter != 'ALL' && r.city != widget.cityFilter) {
            return false;
          }
          if (q.isNotEmpty &&
              !'${r.displayName} ${r.userId} ${r.latestBookingId ?? ''}'
                  .toLowerCase()
                  .contains(q)) {
            return false;
          }
          return true;
        }).toList() ??
        const <CancellationAbuseRecord>[];

    final securityAlerts = widget.adminService?.securityAlerts.where((a) {
          if (widget.cityFilter != 'ALL') {
            final city = widget.adminService?.resolveCityForTech(a.techId);
            if (city != widget.cityFilter) return false;
          }
          if (q.isEmpty) return true;
          return '${a.id} ${a.bookingId} ${a.techId} ${a.message}'
              .toLowerCase()
              .contains(q);
        }).toList() ??
        const <SupportSecurityAlert>[];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          '3-Photo Disputes (${tickets.length})',
          style: textTheme.headlineMedium,
        ),
        const SizedBox(height: 6),
        Text(
          'Compare the booked nail look, the tech live camera proof, and the client complaint photo side-by-side.',
          style: textTheme.bodyMedium,
        ),
        if (_localBanner != null) ...<Widget>[
          const SizedBox(height: 10),
          Semantics(
            liveRegion: true,
            child: Container(
              key: const Key('dispute_status_banner'),
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: _localBannerError
                    ? BrandConfig.errorSoft
                    : BrandConfig.sageSoft,
                borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                border: Border.all(
                  color: _localBannerError
                      ? BrandConfig.errorTerracotta
                      : BrandConfig.sageSuccess,
                ),
              ),
              child: Text(
                _localBanner!,
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ),
        ],
        const SizedBox(height: 12),
        if (tickets.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No open or resolved dispute tickets match this filter.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final ticket in tickets)
            _buildDisputeCard(textTheme, ticket, canResolve),
        if (widget.adminService != null) ...<Widget>[
          const SizedBox(height: 18),
          Text(
            'Cancellation Abuse & 15-Min No-Show Queue (${abuseRecords.length})',
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          if (abuseRecords.isEmpty)
            AdminSurfaceCard(
              child: Text(
                'No cancellation abuse or 15-minute no-show cutoff reviews.',
                style: textTheme.bodySmall,
              ),
            )
          else
            for (final rec in abuseRecords)
              _buildAbuseCard(textTheme, rec, canResolve),
          const SizedBox(height: 18),
          Text(
            'PIN Lockout & Safety Alerts (${securityAlerts.length})',
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          if (securityAlerts.isEmpty)
            AdminSurfaceCard(
              child: Text(
                'No active PIN lockout security alerts.',
                style: textTheme.bodySmall,
              ),
            )
          else
            for (final alert in securityAlerts)
              _buildSecurityAlertCard(textTheme, alert, canResolve),
        ],
      ],
    );
  }

  Widget _buildDisputeCard(
    TextTheme textTheme,
    DisputeTicket ticket,
    bool canResolve,
  ) {
    final isResolved = ticket.isResolved;
    final hasAmount = ticket.bookingAmountCents > 0;
    final amountText = hasAmount
        ? 'R${ticket.bookingAmountZar.toStringAsFixed(2)}'
        : 'Amount unavailable (hydrate booking)';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdminSurfaceCard(
        key: Key('dispute_card_${ticket.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    'Ticket ${ticket.id} • Booking ${ticket.bookingId}',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                AdminStatusPill(
                  label: isResolved ? 'Resolved' : 'Needs Review',
                  background: isResolved
                      ? BrandConfig.sageSoft
                      : BrandConfig.blushSoft,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              'Booking Value: $amountText • Client: ${ticket.clientId} • Artist: ${ticket.techId}',
              key: Key('dispute_amount_${ticket.id}'),
              style: textTheme.bodySmall?.copyWith(
                color: hasAmount
                    ? BrandConfig.espresso
                    : BrandConfig.errorTerracotta,
                fontWeight: FontWeight.w700,
                fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
              ),
            ),
            const SizedBox(height: 6),
            Text(ticket.clientReason, style: textTheme.bodyMedium),
            const SizedBox(height: 10),
            ThreePhotoEvidencePanel(
              ticketId: ticket.id,
              portfolioPhotoUrl: ticket.portfolioPhotoUrl,
              techLiveCompletionPhotoUrl: ticket.techLiveCompletionPhotoUrl,
              clientComplaintPhotoUrl: ticket.clientComplaintPhotoUrl,
            ),
            const SizedBox(height: 12),
            if (!isResolved && canResolve) ...<Widget>[
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  OutlinedButton(
                    key: Key('dispute_refund_client_${ticket.id}'),
                    onPressed: () => _resolveRefund(ticket),
                    child: const Text('Credit Client Wallet (100%)'),
                  ),
                  ElevatedButton(
                    key: Key('dispute_release_tech_${ticket.id}'),
                    onPressed: () => _resolveReleasePayout(ticket),
                    child: const Text('Release Tech & Salon Payout'),
                  ),
                  OutlinedButton(
                    key: Key('dispute_split_button_${ticket.id}'),
                    onPressed: () => setState(() {
                      _splitTicketId =
                          _splitTicketId == ticket.id ? null : ticket.id;
                    }),
                    child: const Text('Partial Split'),
                  ),
                ],
              ),
              if (_splitTicketId == ticket.id) ...<Widget>[
                const SizedBox(height: 10),
                Row(
                  children: <Widget>[
                    Expanded(
                      child: TextField(
                        key: Key('dispute_split_pct_input_${ticket.id}'),
                        controller: _splitPctCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Client Refund Split % (1-99)',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    ElevatedButton(
                      key: Key('dispute_split_confirm_${ticket.id}'),
                      onPressed: () => _resolveSplit(ticket),
                      child: const Text('Apply Split'),
                    ),
                  ],
                ),
              ],
            ] else if (ticket.resolutionNotes != null) ...<Widget>[
              Text(
                ticket.resolutionNotes!,
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAbuseCard(
    TextTheme textTheme,
    CancellationAbuseRecord rec,
    bool canResolve,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AdminSurfaceCard(
        key: Key('admin_abuse_card_${rec.id}'),
        borderColor: rec.isNoShowReview
            ? BrandConfig.errorTerracotta
            : BrandConfig.borderWarm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${rec.displayName} (${rec.role}, ${rec.city})',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                AdminStatusPill(
                  label: rec.isNoShowReview
                      ? '15-MIN NO-SHOW REVIEW'
                      : (rec.promoRestricted ? 'PROMO RESTRICTED' : 'MONITORED'),
                  background: rec.isNoShowReview || rec.promoRestricted
                      ? BrandConfig.errorSoft
                      : BrandConfig.champagneSoft,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '90-day cancels: ${rec.cancellationStrikesLast90Days} • 90-day no-shows: ${rec.noShowStrikesLast90Days}'
              '${rec.latestBookingId != null ? ' • Booking: ${rec.latestBookingId}' : ''}',
              style: textTheme.bodySmall,
            ),
            if (rec.notes != null && rec.notes!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(rec.notes!, style: textTheme.bodySmall),
            ],
            if (canResolve) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  if (rec.isNoShowReview)
                    ElevatedButton(
                      key: Key('admin_noshow_resolve_${rec.id}'),
                      onPressed: () => _handleResolveNoShow(rec),
                      child: const Text('Resolve No-Show'),
                    ),
                  OutlinedButton(
                    key: Key('admin_promo_restrict_${rec.id}'),
                    onPressed: () async {
                      final next = !rec.promoRestricted;
                      if (next) {
                        final confirmed =
                            await AdminInspectorDrawer.confirmAction(
                          context: context,
                          title: 'Restrict Promo Eligibility?',
                          message:
                              'Restrict ${rec.displayName} from redeeming promotional vouchers due to cancellation strikes?',
                          confirmLabel: 'Restrict Promos',
                          isDestructive: true,
                        );
                        if (!confirmed || !mounted) return;
                      }
                      widget.adminService!.toggleUserPromoRestriction(
                        actorId: widget.actorId,
                        recordId: rec.id,
                        promoRestricted: next,
                      );
                      final res = await widget.repository?.setUserPromoRestricted(
                        userId: rec.userId,
                        promoRestricted: next,
                      );
                      if (res != null && !res.success) {
                        widget.adminService!.toggleUserPromoRestriction(
                          actorId: widget.actorId,
                          recordId: rec.id,
                          promoRestricted: !next,
                        );
                        if (mounted) setState(() {});
                        _emitFeedback(
                          res.errorMessage ??
                              'Could not update promo restriction status.',
                          isError: true,
                        );
                        return;
                      }
                      if (mounted) setState(() {});
                      _emitFeedback(
                        '${next ? 'Restricted' : 'Restored'} promo eligibility for ${rec.displayName}.',
                      );
                    },
                    child: Text(
                      rec.promoRestricted
                          ? 'Restore Promo Access'
                          : 'Restrict Promos',
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildSecurityAlertCard(
    TextTheme textTheme,
    SupportSecurityAlert alert,
    bool canResolve,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AdminSurfaceCard(
        key: Key('admin_security_alert_${alert.id}'),
        borderColor: alert.isResolved
            ? BrandConfig.borderWarm
            : BrandConfig.errorTerracotta,
        child: Row(
          children: <Widget>[
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${alert.alertType.toUpperCase()} • Booking ${alert.bookingId}',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(alert.message, style: textTheme.bodySmall),
                ],
              ),
            ),
            const SizedBox(width: 8),
            if (alert.isResolved)
              const AdminStatusPill(
                label: 'RESOLVED',
                background: BrandConfig.sageSoft,
              )
            else if (canResolve)
              OutlinedButton(
                key: Key('admin_resolve_alert_${alert.id}'),
                onPressed: () async {
                  final res = await widget.repository?.resolveSecurityAlert(
                    alertId: alert.id,
                    isResolved: true,
                  );
                  if (res != null && !res.success) {
                    _emitFeedback(
                      res.errorMessage ?? 'Could not update security alert.',
                      isError: true,
                    );
                    return;
                  }
                  widget.adminService!.resolveSecurityAlert(
                    actorId: widget.actorId,
                    alertId: alert.id,
                  );
                  if (mounted) setState(() {});
                  _emitFeedback('Resolved security alert ${alert.id}.');
                },
                child: const Text('Resolve Alert'),
              ),
          ],
        ),
      ),
    );
  }
}
