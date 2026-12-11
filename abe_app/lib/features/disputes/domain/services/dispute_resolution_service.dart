import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../admin/domain/services/admin_command_service.dart';
import '../../../wallet/domain/services/wallet_and_ledger_service.dart';
import '../models/dispute_and_audit_models.dart';

/// Built-In 3-Photo Dispute Support Queue service.
///
/// Accessible to staff holding `disputes.view` / `disputes.resolve` permissions,
/// presenting side-by-side:
/// 1. Booked Nail Look Portfolio Photo
/// 2. Tech's Live In-App Completion Photo
/// 3. Client's Dispute Photo
class DisputeResolutionService {
  DisputeResolutionService({
    required this.uacMatrix,
    required this.walletService,
    this.adminCommandService,
    List<DisputeTicket>? seedTickets,
  }) {
    final seed = seedTickets ?? _buildDefaultDemoTickets();
    for (final ticket in seed) {
      _tickets[ticket.id] = ticket;
      if (ticket.bookingAmountCents > 0) {
        _ticketAmountsCents[ticket.id] = ticket.bookingAmountCents;
      }
    }
  }

  final UacPermissionMatrix uacMatrix;
  final WalletAndLedgerService walletService;
  final AdminCommandService? adminCommandService;

  final Map<String, DisputeTicket> _tickets = <String, DisputeTicket>{};
  final Map<String, int> _ticketAmountsCents = <String, int>{};

  List<DisputeTicket> getTicketsForStaff({
    required String actorId,
    required String actorUacGroup,
    bool isActive = true,
  }) {
    final canView = _hasAuthorisedPermission(
          actorId: actorId,
          actorUacGroup: actorUacGroup,
          actorIsActive: isActive,
          permissionKey: AbePermissions.disputesView,
        ) ||
        _hasAuthorisedPermission(
          actorId: actorId,
          actorUacGroup: actorUacGroup,
          actorIsActive: isActive,
          permissionKey: AbePermissions.disputesResolve,
        );
    if (!canView) {
      throw StateError(
        'Access denied: actor $actorId lacks disputes.view permission.',
      );
    }
    return List<DisputeTicket>.unmodifiable(_tickets.values);
  }

  void hydrateFromBackend(
    List<DisputeTicket> liveTickets, {
    required bool fallbackToDemoSeed,
  }) {
    _tickets.clear();
    _ticketAmountsCents.clear();
    final source = liveTickets.isNotEmpty
        ? liveTickets
        : (fallbackToDemoSeed
            ? _buildDefaultDemoTickets()
            : const <DisputeTicket>[]);
    for (final ticket in source) {
      _tickets[ticket.id] = ticket;
      if (ticket.bookingAmountCents > 0) {
        _ticketAmountsCents[ticket.id] = ticket.bookingAmountCents;
      }
    }
  }

  void registerTicket(DisputeTicket ticket, {int? bookingAmountCents}) {
    final resolvedCents = bookingAmountCents ?? ticket.bookingAmountCents;
    final validCents = InputSanitiser.requireNonNegativeInt(
      resolvedCents,
      fieldName: 'bookingAmountCents',
      strictlyPositive: true,
    );
    final normalisedTicket = ticket.bookingAmountCents == validCents
        ? ticket
        : ticket.copyWith(bookingAmountCents: validCents);
    _tickets[normalisedTicket.id] = normalisedTicket;
    _ticketAmountsCents[normalisedTicket.id] = validCents;
  }

  int resolveBookingAmountCents(DisputeTicket ticket) {
    final amountCents =
        _ticketAmountsCents[ticket.id] ?? ticket.bookingAmountCents;
    if (amountCents <= 0) {
      throw StateError(
        'Booking amount is unavailable for dispute ${ticket.id} (booking ${ticket.bookingId}).',
      );
    }
    return amountCents;
  }

  /// 1-click resolution: credits 100% to the client's closed-loop Glossit Wallet idempotently.
  DisputeTicket resolveCreditClientWallet({
    required String ticketId,
    required String actorId,
    required String actorUacGroup,
    required String idempotencyKey,
    bool actorIsActive = true,
    String notes =
        'Quality mismatch verified across 3-photo review; credited client Glossit Wallet.',
  }) {
    _requireResolvePermissions(
      actorId: actorId,
      actorUacGroup: actorUacGroup,
      actorIsActive: actorIsActive,
      requireWalletCredit: true,
    );

    final ticket = _requireOpenTicket(ticketId);
    final amountCents = resolveBookingAmountCents(ticket);

    walletService.creditClientWallet(
      clientId: ticket.clientId,
      amountCents: amountCents,
      idempotencyKey: idempotencyKey,
      reason: 'Dispute ${ticket.id} wallet credit',
      bookingId: ticket.bookingId,
    );

    final resolved = ticket.copyWith(
      bookingAmountCents: amountCents,
      status: 'resolved_refund_client',
      resolutionNotes: notes,
    );
    _tickets[ticket.id] = resolved;

    adminCommandService?.recordAuditLog(
      actorId: actorId,
      action: 'dispute.resolve_refund_client',
      targetId: ticket.id,
      notes: notes,
    );
    return resolved;
  }

  /// 1-click resolution: releases payout to the nail artist (and partner salon if applicable).
  DisputeTicket resolveReleasePayoutToTech({
    required String ticketId,
    required String actorId,
    required String actorUacGroup,
    required String idempotencyKey,
    bool actorIsActive = true,
    int chairFeeCents = 0,
    String? salonVenueId,
    int artistCompletedBookingsCount = 3,
    String notes =
        'Live completion photo matches booked nail look; payout released to nail artist.',
  }) {
    _requireResolvePermissions(
      actorId: actorId,
      actorUacGroup: actorUacGroup,
      actorIsActive: actorIsActive,
      requireWalletCredit: false,
    );

    final ticket = _requireOpenTicket(ticketId);
    final amountCents = resolveBookingAmountCents(ticket);

    if (!walletService.isBookingSettled(ticket.bookingId)) {
      walletService.recordCompletedBookingSettlement(
        bookingId: ticket.bookingId,
        techId: ticket.techId,
        grossAmountCents: amountCents,
        completionPhotoUrl: ticket.techLiveCompletionPhotoUrl,
        idempotencyKey: idempotencyKey,
        chairFeeCents: chairFeeCents,
        salonVenueId: salonVenueId,
        artistCompletedBookingsCount: artistCompletedBookingsCount,
      );
    }

    final resolved = ticket.copyWith(
      bookingAmountCents: amountCents,
      status: 'resolved_payout_tech',
      resolutionNotes: notes,
    );
    _tickets[ticket.id] = resolved;

    adminCommandService?.recordAuditLog(
      actorId: actorId,
      action: 'dispute.resolve_payout_tech',
      targetId: ticket.id,
      notes: notes,
    );
    return resolved;
  }

  /// Partial split resolution (`1..99%` credited to client Glossit Wallet; remainder settled to tech).
  DisputeTicket resolvePartialSplit({
    required String ticketId,
    required String actorId,
    required String actorUacGroup,
    required String idempotencyKey,
    required int refundSplitClientPct,
    bool actorIsActive = true,
    int chairFeeCents = 0,
    String? salonVenueId,
    int artistCompletedBookingsCount = 3,
    String? notes,
  }) {
    _requireResolvePermissions(
      actorId: actorId,
      actorUacGroup: actorUacGroup,
      actorIsActive: actorIsActive,
      requireWalletCredit: true,
    );
    if (refundSplitClientPct < 1 || refundSplitClientPct > 99) {
      throw ArgumentError.value(
        refundSplitClientPct,
        'refundSplitClientPct',
        'Partial split percentage must be between 1 and 99.',
      );
    }

    final ticket = _requireOpenTicket(ticketId);
    final amountCents = resolveBookingAmountCents(ticket);
    final clientRefundCents =
        ((amountCents * refundSplitClientPct) / 100.0).round();
    final remainingTechGrossCents = amountCents - clientRefundCents;

    if (clientRefundCents > 0) {
      walletService.creditClientWallet(
        clientId: ticket.clientId,
        amountCents: clientRefundCents,
        idempotencyKey: '${idempotencyKey}_client',
        reason: 'Dispute ${ticket.id} partial split ($refundSplitClientPct%)',
        bookingId: ticket.bookingId,
      );
    }

    if (remainingTechGrossCents > 0 &&
        !walletService.isBookingSettled(ticket.bookingId)) {
      final proportionalChairFee =
          chairFeeCents > 0 && chairFeeCents <= remainingTechGrossCents
              ? chairFeeCents
              : 0;
      walletService.recordCompletedBookingSettlement(
        bookingId: ticket.bookingId,
        techId: ticket.techId,
        grossAmountCents: remainingTechGrossCents,
        completionPhotoUrl: ticket.techLiveCompletionPhotoUrl,
        idempotencyKey: '${idempotencyKey}_tech',
        chairFeeCents: proportionalChairFee,
        salonVenueId: proportionalChairFee > 0 ? salonVenueId : null,
        artistCompletedBookingsCount: artistCompletedBookingsCount,
      );
    }

    final resolvedNotes = notes != null && notes.trim().isNotEmpty
        ? notes
        : 'Partial split resolved: $refundSplitClientPct% credited to client Glossit Wallet, '
            '${100 - refundSplitClientPct}% released to nail artist.';

    final resolved = ticket.copyWith(
      bookingAmountCents: amountCents,
      status: 'resolved_split',
      refundSplitClientPct: refundSplitClientPct,
      resolutionNotes: resolvedNotes,
    );
    _tickets[ticket.id] = resolved;

    adminCommandService?.recordAuditLog(
      actorId: actorId,
      action: 'dispute.resolve_split',
      targetId: ticket.id,
      notes: resolvedNotes,
    );
    return resolved;
  }

  bool _hasAuthorisedPermission({
    required String actorId,
    required String actorUacGroup,
    required bool actorIsActive,
    required String permissionKey,
  }) {
    if (adminCommandService != null) {
      return adminCommandService!.hasActivePermission(actorId, permissionKey);
    }
    // Without an authoritative directory wired, reject self-asserted admin roles.
    if (actorUacGroup == AbeUacGroupId.superAdmin.code ||
        actorUacGroup == AbeUacGroupId.opsAdmin.code) {
      return false;
    }
    return uacMatrix.hasPermission(
      userId: actorId,
      uacGroupId: actorUacGroup,
      permissionKey: permissionKey,
      isActive: actorIsActive,
    );
  }

  void _requireResolvePermissions({
    required String actorId,
    required String actorUacGroup,
    required bool actorIsActive,
    required bool requireWalletCredit,
  }) {
    final canResolve = _hasAuthorisedPermission(
      actorId: actorId,
      actorUacGroup: actorUacGroup,
      actorIsActive: actorIsActive,
      permissionKey: AbePermissions.disputesResolve,
    );
    if (!canResolve) {
      throw StateError(
        'Access denied: actor $actorId lacks disputes.resolve permission.',
      );
    }
    if (requireWalletCredit &&
        !_hasAuthorisedPermission(
          actorId: actorId,
          actorUacGroup: actorUacGroup,
          actorIsActive: actorIsActive,
          permissionKey: AbePermissions.walletCreditClient,
        )) {
      throw StateError(
        'Access denied: actor $actorId lacks wallet.credit_client permission.',
      );
    }
  }

  DisputeTicket _requireOpenTicket(String ticketId) {
    final ticket = _tickets[ticketId];
    if (ticket == null) {
      throw StateError('Dispute ticket $ticketId not found.');
    }
    if (ticket.status.startsWith('resolved_')) {
      throw StateError('Dispute ticket $ticketId has already been resolved.');
    }
    return ticket;
  }

  static List<DisputeTicket> _buildDefaultDemoTickets() {
    return <DisputeTicket>[
      DisputeTicket(
        id: 'disp_01',
        bookingId: 'bk_disp_901',
        clientId: 'client_naledi',
        techId: 'tech_cpt_01',
        bookingAmountCents: 45000,
        portfolioPhotoUrl:
            'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/demo%2Fnadia_biab_french.jpg?alt=media',
        techLiveCompletionPhotoUrl:
            'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_disp_901_live.jpg?alt=media',
        clientComplaintPhotoUrl:
            'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/disputes%2Fbk_disp_901_client.jpg?alt=media',
        clientReason:
            'French tip thickness on thumb differs from the booked nail look photo.',
        status: 'open',
        createdAtIso: '2026-12-10T11:30:00.000Z',
      ),
      DisputeTicket(
        id: 'disp_02',
        bookingId: 'bk_disp_902',
        clientId: 'client_taryn',
        techId: 'tech_jhb_01',
        bookingAmountCents: 52000,
        portfolioPhotoUrl:
            'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/demo%2Flerato_glazed_gelx.jpg?alt=media',
        techLiveCompletionPhotoUrl:
            'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_disp_902_live.jpg?alt=media',
        clientComplaintPhotoUrl:
            'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/disputes%2Fbk_disp_902_client.jpg?alt=media',
        clientReason: 'Chrome glaze chipped on index nail within 24 hours.',
        status: 'under_review',
        createdAtIso: '2026-12-10T14:15:00.000Z',
      ),
    ];
  }
}
