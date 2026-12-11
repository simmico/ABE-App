import '../../../../core/utils/input_sanitiser.dart';

/// Foundation schema for the 3-Photo Dispute Resolution Ticket.
///
/// Compares side-by-side:
/// 1. [portfolioPhotoUrl] (The booked nail look),
/// 2. [techLiveCompletionPhotoUrl] (The tech's in-app live camera completion photo),
/// 3. [clientComplaintPhotoUrl] (The client's submitted dispute photo).
class DisputeTicket {
  DisputeTicket({
    required String id,
    required String bookingId,
    required String clientId,
    required String techId,
    required int bookingAmountCents,
    required String portfolioPhotoUrl,
    required String techLiveCompletionPhotoUrl,
    required String clientComplaintPhotoUrl,
    required String clientReason,
    String status = 'open',
    String? resolutionNotes,
    String? createdAtIso,
    int? refundSplitClientPct,
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        bookingId = InputSanitiser.sanitiseText(bookingId, maxLength: 128),
        clientId = InputSanitiser.sanitiseText(clientId, maxLength: 128),
        techId = InputSanitiser.sanitiseText(techId, maxLength: 128),
        bookingAmountCents = InputSanitiser.requireNonNegativeInt(
          bookingAmountCents,
          fieldName: 'bookingAmountCents',
        ),
        portfolioPhotoUrl =
            InputSanitiser.sanitiseText(portfolioPhotoUrl, maxLength: 500),
        techLiveCompletionPhotoUrl = InputSanitiser.sanitiseText(
          techLiveCompletionPhotoUrl,
          maxLength: 500,
        ),
        clientComplaintPhotoUrl = InputSanitiser.sanitiseText(
          clientComplaintPhotoUrl,
          maxLength: 500,
        ),
        clientReason = InputSanitiser.sanitiseText(clientReason, maxLength: 800),
        status = InputSanitiser.sanitiseText(status, maxLength: 40),
        resolutionNotes = resolutionNotes != null
            ? InputSanitiser.sanitiseText(resolutionNotes, maxLength: 800)
            : null,
        createdAtIso = createdAtIso != null && createdAtIso.trim().isNotEmpty
            ? InputSanitiser.sanitiseText(createdAtIso, maxLength: 64)
            : null,
        refundSplitClientPct = refundSplitClientPct != null
            ? _validateSplitPct(refundSplitClientPct)
            : null {
    if (this.id.isEmpty || this.bookingId.isEmpty) {
      throw ArgumentError('DisputeTicket id and bookingId cannot be empty.');
    }
  }

  static int _validateSplitPct(int pct) {
    final valid = InputSanitiser.requireNonNegativeInt(
      pct,
      fieldName: 'refundSplitClientPct',
    );
    if (valid > 100) {
      throw ArgumentError.value(
        pct,
        'refundSplitClientPct',
        'refundSplitClientPct must be between 0 and 100.',
      );
    }
    return valid;
  }

  final String id;
  final String bookingId;
  final String clientId;
  final String techId;
  final int bookingAmountCents;
  final String portfolioPhotoUrl;
  final String techLiveCompletionPhotoUrl;
  final String clientComplaintPhotoUrl;
  final String clientReason;
  final String status;
  final String? resolutionNotes;
  final String? createdAtIso;
  final int? refundSplitClientPct;

  bool get isResolved => status.startsWith('resolved_');
  double get bookingAmountZar => bookingAmountCents / 100.0;

  DisputeTicket copyWith({
    int? bookingAmountCents,
    String? status,
    String? resolutionNotes,
    String? createdAtIso,
    int? refundSplitClientPct,
  }) {
    return DisputeTicket(
      id: id,
      bookingId: bookingId,
      clientId: clientId,
      techId: techId,
      bookingAmountCents: bookingAmountCents ?? this.bookingAmountCents,
      portfolioPhotoUrl: portfolioPhotoUrl,
      techLiveCompletionPhotoUrl: techLiveCompletionPhotoUrl,
      clientComplaintPhotoUrl: clientComplaintPhotoUrl,
      clientReason: clientReason,
      status: status ?? this.status,
      resolutionNotes: resolutionNotes ?? this.resolutionNotes,
      createdAtIso: createdAtIso ?? this.createdAtIso,
      refundSplitClientPct: refundSplitClientPct ?? this.refundSplitClientPct,
    );
  }

  factory DisputeTicket.fromJson(Map<String, dynamic> json) {
    final rawAmountCents = (json['bookingAmountCents'] as num?)?.toInt();
    final rawTotalZar = json['totalPriceZar'] as num?;
    final resolvedAmountCents = rawAmountCents ??
        (rawTotalZar != null ? (rawTotalZar * 100).round() : 0);

    return DisputeTicket(
      id: (json['id'] ?? '').toString(),
      bookingId: (json['bookingId'] ?? '').toString(),
      clientId: (json['clientId'] ?? '').toString(),
      techId: (json['techId'] ?? '').toString(),
      bookingAmountCents: resolvedAmountCents < 0 ? 0 : resolvedAmountCents,
      portfolioPhotoUrl: (json['portfolioPhotoUrl'] ?? '').toString(),
      techLiveCompletionPhotoUrl:
          (json['techLiveCompletionPhotoUrl'] ?? '').toString(),
      clientComplaintPhotoUrl:
          (json['clientComplaintPhotoUrl'] ?? '').toString(),
      clientReason: (json['clientReason'] ?? '').toString(),
      status: (json['status'] ?? 'open').toString(),
      resolutionNotes: json['resolutionNotes']?.toString(),
      createdAtIso: json['createdAtIso']?.toString(),
      refundSplitClientPct: (json['refundSplitClientPct'] as num?)?.toInt(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'bookingId': bookingId,
      'clientId': clientId,
      'techId': techId,
      'bookingAmountCents': bookingAmountCents,
      'portfolioPhotoUrl': portfolioPhotoUrl,
      'techLiveCompletionPhotoUrl': techLiveCompletionPhotoUrl,
      'clientComplaintPhotoUrl': clientComplaintPhotoUrl,
      'clientReason': clientReason,
      'status': status,
      if (resolutionNotes != null) 'resolutionNotes': resolutionNotes,
      if (createdAtIso != null) 'createdAtIso': createdAtIso,
      if (refundSplitClientPct != null)
        'refundSplitClientPct': refundSplitClientPct,
    };
  }
}

/// Immutable audit log entry recorded whenever an admin, support agent, or
/// warehouse supplier executes a privileged action.
class StaffAuditLog {
  StaffAuditLog({
    required String id,
    required String actorId,
    required String actorUacGroup,
    required String action,
    required String targetId,
    required String timestampIso,
    String notes = '',
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        actorId = InputSanitiser.sanitiseText(actorId, maxLength: 128),
        actorUacGroup =
            InputSanitiser.sanitiseText(actorUacGroup, maxLength: 64),
        action = InputSanitiser.sanitiseText(action, maxLength: 120),
        targetId = InputSanitiser.sanitiseText(targetId, maxLength: 128),
        timestampIso = InputSanitiser.sanitiseText(timestampIso, maxLength: 64),
        notes = InputSanitiser.sanitiseText(notes, maxLength: 500) {
    if (this.id.isEmpty ||
        this.actorId.isEmpty ||
        this.action.isEmpty ||
        this.targetId.isEmpty) {
      throw ArgumentError(
        'StaffAuditLog requires non-empty id, actorId, action, and targetId.',
      );
    }
  }

  final String id;
  final String actorId;
  final String actorUacGroup;
  final String action;
  final String targetId;
  final String timestampIso;
  final String notes;

  factory StaffAuditLog.fromJson(Map<String, dynamic> json) {
    return StaffAuditLog(
      id: (json['id'] ?? '').toString(),
      actorId: (json['actorId'] ?? '').toString(),
      actorUacGroup: (json['actorUacGroup'] ?? '').toString(),
      action: (json['action'] ?? '').toString(),
      targetId: (json['targetId'] ?? '').toString(),
      timestampIso: (json['timestampIso'] ?? '').toString(),
      notes: (json['notes'] ?? '').toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'actorId': actorId,
      'actorUacGroup': actorUacGroup,
      'action': action,
      'targetId': targetId,
      'timestampIso': timestampIso,
      'notes': notes,
    };
  }
}
