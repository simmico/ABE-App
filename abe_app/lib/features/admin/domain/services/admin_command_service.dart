import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../disputes/domain/models/dispute_and_audit_models.dart';
import '../../../disputes/domain/services/dispute_resolution_service.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../../wallet/domain/models/wallet_ledger_models.dart';
import '../../../wallet/domain/services/coupon_voucher_service.dart';
import '../../../wallet/domain/services/wallet_and_ledger_service.dart';

/// Artist studio/salon move request stored in `location_move_requests/{requestId}`.
class LocationMoveRequest {
  LocationMoveRequest({
    required String id,
    required String techId,
    required String techName,
    required String fromVenueName,
    required String toVenueId,
    required String toVenueName,
    required String city,
    String? reason,
    String status = 'pending',
    required String createdAtIso,
    String? reviewedBy,
    String? reviewedAtIso,
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        techId = InputSanitiser.sanitiseText(techId, maxLength: 128),
        techName = InputSanitiser.sanitiseText(techName, maxLength: 120),
        fromVenueName =
            InputSanitiser.sanitiseText(fromVenueName, maxLength: 140),
        toVenueId = InputSanitiser.sanitiseText(toVenueId, maxLength: 128),
        toVenueName = InputSanitiser.sanitiseText(toVenueName, maxLength: 140),
        city = InputSanitiser.validateCityCode(city),
        reason = _normaliseOptionalText(reason, maxLength: 300),
        status = _validateStatus(status),
        createdAtIso = InputSanitiser.sanitiseText(createdAtIso, maxLength: 64),
        reviewedBy = _normaliseOptionalText(reviewedBy, maxLength: 128),
        reviewedAtIso = _normaliseOptionalText(reviewedAtIso, maxLength: 64) {
    if (this.id.isEmpty ||
        this.techId.isEmpty ||
        this.techName.isEmpty ||
        this.fromVenueName.isEmpty ||
        this.toVenueId.isEmpty ||
        this.toVenueName.isEmpty ||
        this.createdAtIso.isEmpty) {
      throw ArgumentError(
        'LocationMoveRequest requires id, techId, techName, fromVenueName, toVenueId, toVenueName, and createdAtIso.',
      );
    }
    final combined =
        '${this.fromVenueName} ${this.toVenueId} ${this.toVenueName} ${this.reason ?? ''}'
            .toLowerCase();
    const forbidden = <String>[
      'house call',
      'house_call',
      'housecall',
      'home visit',
      'home_visit',
      'residential',
      'private home',
      'client address',
      'mobile tech',
    ];
    if (forbidden.any(combined.contains)) {
      throw ArgumentError(
        'Strict Venue-Only Policy violation: location move must target a commercial venue.',
      );
    }
  }

  static String? _normaliseOptionalText(String? raw, {required int maxLength}) {
    if (raw == null) return null;
    final clean = InputSanitiser.sanitiseText(raw, maxLength: maxLength);
    return clean.isEmpty ? null : clean;
  }

  static String _validateStatus(String raw) {
    final clean = InputSanitiser.sanitiseText(raw, maxLength: 32).toLowerCase();
    if (clean != 'pending' && clean != 'approved' && clean != 'declined') {
      throw ArgumentError.value(
        raw,
        'status',
        'Location move status must be pending, approved, or declined.',
      );
    }
    return clean;
  }

  final String id;
  final String techId;
  final String techName;
  final String fromVenueName;
  final String toVenueId;
  final String toVenueName;
  final String city;
  final String? reason;
  final String status;
  final String createdAtIso;
  final String? reviewedBy;
  final String? reviewedAtIso;

  LocationMoveRequest copyWith({
    String? status,
    String? reviewedBy,
    String? reviewedAtIso,
  }) {
    return LocationMoveRequest(
      id: id,
      techId: techId,
      techName: techName,
      fromVenueName: fromVenueName,
      toVenueId: toVenueId,
      toVenueName: toVenueName,
      city: city,
      reason: reason,
      status: status ?? this.status,
      createdAtIso: createdAtIso,
      reviewedBy: reviewedBy ?? this.reviewedBy,
      reviewedAtIso: reviewedAtIso ?? this.reviewedAtIso,
    );
  }

  factory LocationMoveRequest.fromJson(Map<String, dynamic> json) {
    return LocationMoveRequest(
      id: (json['id'] ?? '').toString(),
      techId: (json['techId'] ?? '').toString(),
      techName: (json['techName'] ?? '').toString(),
      fromVenueName: (json['fromVenueName'] ?? '').toString(),
      toVenueId: (json['toVenueId'] ?? '').toString(),
      toVenueName: (json['toVenueName'] ?? '').toString(),
      city: (json['city'] ?? 'CPT').toString(),
      reason: json['reason']?.toString(),
      status: (json['status'] ?? 'pending').toString(),
      createdAtIso: (json['createdAtIso'] ?? '').toString(),
      reviewedBy: json['reviewedBy']?.toString(),
      reviewedAtIso: json['reviewedAtIso']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return <String, dynamic>{
      'id': id,
      'techId': techId,
      'techName': techName,
      'fromVenueName': fromVenueName,
      'toVenueId': toVenueId,
      'toVenueName': toVenueName,
      'city': city,
      if (reason != null && reason!.isNotEmpty) 'reason': reason,
      'status': status,
      'createdAtIso': createdAtIso,
      if (reviewedBy != null && reviewedBy!.isNotEmpty) 'reviewedBy': reviewedBy,
      if (reviewedAtIso != null && reviewedAtIso!.isNotEmpty)
        'reviewedAtIso': reviewedAtIso,
    };
  }
}

/// Staff / partner directory entry visible inside the Dynamic UAC Manager.
class StaffDirectoryMember {
  StaffDirectoryMember({
    required String userId,
    required String displayName,
    required String email,
    required String uacGroupId,
    required String city,
    this.isActive = true,
  })  : userId = InputSanitiser.sanitiseText(userId, maxLength: 128),
        displayName = InputSanitiser.sanitiseText(displayName, maxLength: 120),
        email = InputSanitiser.sanitiseText(email, maxLength: 160),
        uacGroupId = InputSanitiser.sanitiseText(uacGroupId, maxLength: 64),
        city = InputSanitiser.validateCityCode(city) {
    if (this.userId.isEmpty ||
        this.displayName.isEmpty ||
        this.uacGroupId.isEmpty) {
      throw ArgumentError('Staff userId, displayName, and uacGroupId are required.');
    }
    if (!this.email.contains('@') || !this.email.contains('.')) {
      throw ArgumentError('A valid staff email address is required.');
    }
  }

  final String userId;
  final String displayName;
  final String email;
  final String uacGroupId;
  final String city;
  final bool isActive;

  StaffDirectoryMember copyWith({
    String? uacGroupId,
    bool? isActive,
  }) {
    return StaffDirectoryMember(
      userId: userId,
      displayName: displayName,
      email: email,
      uacGroupId: uacGroupId ?? this.uacGroupId,
      city: city,
      isActive: isActive ?? this.isActive,
    );
  }
}

/// Metadata for a registered or custom UAC group.
class UacGroupMetadata {
  UacGroupMetadata({
    required String groupId,
    required String displayName,
    this.isCustom = false,
  })  : groupId = InputSanitiser.sanitiseText(groupId, maxLength: 64),
        displayName = InputSanitiser.sanitiseText(displayName, maxLength: 120) {
    if (this.groupId.isEmpty || this.displayName.isEmpty) {
      throw ArgumentError('UAC groupId and displayName cannot be empty.');
    }
  }

  final String groupId;
  final String displayName;
  final bool isCustom;
}

/// Executive telemetry snapshot for Rio & Aqeelah's Master Admin Command Centre.
class AdminTelemetrySnapshot {
  const AdminTelemetrySnapshot({
    required this.totalFloatCents,
    required this.totalGmvCents,
    required this.platformRevenueCents,
    required this.cptBookingsCount,
    required this.jhbBookingsCount,
    required this.chairTurnoverRate,
  });

  final int totalFloatCents;
  final int totalGmvCents;
  final int platformRevenueCents;
  final int cptBookingsCount;
  final int jhbBookingsCount;
  final double chairTurnoverRate;

  double get totalFloatZar => totalFloatCents / 100.0;
  double get totalGmvZar => totalGmvCents / 100.0;
  double get platformRevenueZar => platformRevenueCents / 100.0;
}

/// Orchestrates Rio & Aqeelah's Master Admin Command Centre:
/// - Telemetry & SARS CSV ledger exports
/// - Dynamic UAC Group creation, permission toggling, staff invites, and 1-click revocation
/// - Immutable [StaffAuditLog] tracking
/// - Promo Coupon & Voucher management
class AdminCommandService {
  AdminCommandService({
    required this.uacMatrix,
    required this.walletService,
    DateTime Function()? clock,
    List<StaffDirectoryMember>? initialStaff,
    this.cptBookingsCount = 42,
    this.jhbBookingsCount = 38,
    this.chairTurnoverRate = 3.4,
  }) : _clock = clock ?? DateTime.now {
    for (final g in AbeUacGroupId.values) {
      _groupDefinitions[g.code] = UacGroupMetadata(
        groupId: g.code,
        displayName: g.displayName,
      );
    }

    final seedStaff = initialStaff ??
        <StaffDirectoryMember>[
          StaffDirectoryMember(
            userId: 'admin_rio',
            displayName: 'Rio (Co-Founder)',
            email: 'rio@abe.co.za',
            uacGroupId: AbeUacGroupId.superAdmin.code,
            city: 'JHB',
          ),
          StaffDirectoryMember(
            userId: 'admin_aqeelah',
            displayName: 'Aqeelah (Co-Founder)',
            email: 'aqeelah@abe.co.za',
            uacGroupId: AbeUacGroupId.opsAdmin.code,
            city: 'CPT',
          ),
          StaffDirectoryMember(
            userId: 'staff_support_01',
            displayName: 'Zanele D.',
            email: 'zanele.support@abe.co.za',
            uacGroupId: AbeUacGroupId.supportAgent.code,
            city: 'CPT',
          ),
          StaffDirectoryMember(
            userId: 'supplier_cpt_01',
            displayName: 'Cape Nail Supply Hub',
            email: 'dispatch@capenailsupply.co.za',
            uacGroupId: AbeUacGroupId.supplierPartner.code,
            city: 'CPT',
          ),
        ];

    for (final member in seedStaff) {
      _staffDirectory[member.userId] = member;
      uacMatrix.assignUserGroup(member.userId, member.uacGroupId);
      uacMatrix.setUserActiveStatus(member.userId, isActive: member.isActive);
    }

    for (final artist in _buildDefaultDemoArtists()) {
      _artists[artist.userId] = artist;
    }
    for (final venue in _buildDefaultDemoVenues()) {
      _venues[venue.id] = venue;
    }
    for (final req in _buildDefaultDemoMoveRequests()) {
      _locationMoveRequests[req.id] = req;
    }
  }

  final UacPermissionMatrix uacMatrix;
  final WalletAndLedgerService walletService;
  final DateTime Function() _clock;

  int cptBookingsCount;
  int jhbBookingsCount;
  double chairTurnoverRate;
  bool _globalDemoModeEnabled = true;

  final Map<String, UacGroupMetadata> _groupDefinitions =
      <String, UacGroupMetadata>{};
  final Map<String, StaffDirectoryMember> _staffDirectory =
      <String, StaffDirectoryMember>{};
  final List<StaffAuditLog> _auditLogs = <StaffAuditLog>[];
  final Map<String, TechProfile> _artists = <String, TechProfile>{};
  final Map<String, CommercialVenue> _venues = <String, CommercialVenue>{};
  final Map<String, LocationMoveRequest> _locationMoveRequests =
      <String, LocationMoveRequest>{};

  CouponVoucherService get voucherService => walletService.voucherService;

  bool get globalDemoModeEnabled => _globalDemoModeEnabled;

  List<UacGroupMetadata> get groups =>
      List<UacGroupMetadata>.unmodifiable(_groupDefinitions.values);

  List<StaffDirectoryMember> get staffMembers =>
      List<StaffDirectoryMember>.unmodifiable(_staffDirectory.values);

  List<StaffAuditLog> get auditLogs =>
      List<StaffAuditLog>.unmodifiable(_auditLogs);

  List<TechProfile> get artists =>
      List<TechProfile>.unmodifiable(_artists.values);

  List<CommercialVenue> get venues =>
      List<CommercialVenue>.unmodifiable(_venues.values);

  List<LocationMoveRequest> get locationMoveRequests =>
      List<LocationMoveRequest>.unmodifiable(_locationMoveRequests.values);

  AdminTelemetrySnapshot buildTelemetrySnapshot() {
    final totalFloat = walletService.totalClientWalletFloatCents +
        walletService.totalPendingTechPayoutsCents;
    return AdminTelemetrySnapshot(
      totalFloatCents: totalFloat,
      totalGmvCents: walletService.totalGmvCents,
      platformRevenueCents: walletService.platformRevenueCents,
      cptBookingsCount: cptBookingsCount,
      jhbBookingsCount: jhbBookingsCount,
      chairTurnoverRate: chairTurnoverRate,
    );
  }

  bool hasActivePermission(String actorId, String permissionKey) =>
      _actorHasPermission(actorId, permissionKey);

  bool isStaffMember(String actorId) =>
      _staffDirectory[actorId]?.isActive == true;

  bool _actorHasPermission(String actorId, String permissionKey) {
    final actor = _staffDirectory[actorId];
    if (actor == null) return false;
    return uacMatrix.hasPermission(
      userId: actor.userId,
      uacGroupId: actor.uacGroupId,
      permissionKey: permissionKey,
      isActive: actor.isActive,
    );
  }

  void _requirePermission(String actorId, String permissionKey) {
    if (!_actorHasPermission(actorId, permissionKey)) {
      throw StateError(
        'Access denied: actor $actorId lacks active permission $permissionKey.',
      );
    }
  }

  void recordAuditLog({
    required String actorId,
    required String action,
    required String targetId,
    String notes = '',
  }) {
    final actor = _staffDirectory[actorId];
    if (actor == null || !actor.isActive) {
      throw StateError(
        'Access denied: only active registered staff may append audit logs.',
      );
    }
    final cleanAction = InputSanitiser.sanitiseText(action, maxLength: 80);
    final cleanTarget = InputSanitiser.sanitiseText(targetId, maxLength: 128);
    final cleanNotes = InputSanitiser.sanitiseText(notes, maxLength: 400);
    if (cleanAction.isEmpty || cleanTarget.isEmpty) {
      throw ArgumentError('Audit action and targetId cannot be empty.');
    }
    final now = _clock().toUtc();
    _auditLogs.add(
      StaffAuditLog(
        id: 'audit_${_auditLogs.length + 1}_${now.millisecondsSinceEpoch}',
        actorId: actor.userId,
        actorUacGroup: actor.uacGroupId,
        action: cleanAction,
        targetId: cleanTarget,
        timestampIso: now.toIso8601String(),
        notes: cleanNotes,
      ),
    );
  }

  /// Creates a custom UAC group dynamically and records an immutable [StaffAuditLog].
  UacGroupMetadata createCustomUacGroup({
    required String actorId,
    required String groupId,
    required String displayName,
    required Iterable<String> permissions,
  }) {
    _requirePermission(actorId, AbePermissions.uacManageRoles);

    final cleanId = InputSanitiser.sanitiseText(groupId, maxLength: 64)
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_]+'), '_');
    if (cleanId.isEmpty) {
      throw ArgumentError('Custom UAC groupId cannot be empty.');
    }

    final meta = UacGroupMetadata(
      groupId: cleanId,
      displayName: displayName,
      isCustom: true,
    );
    _groupDefinitions[cleanId] = meta;
    for (final perm in permissions) {
      if (AbePermissions.allKeys.contains(perm)) {
        uacMatrix.grantPermissionToGroup(cleanId, perm);
      }
    }

    recordAuditLog(
      actorId: actorId,
      action: 'uac.create_group',
      targetId: cleanId,
      notes: 'Created custom UAC group ${meta.displayName}',
    );
    return meta;
  }

  /// Toggles a granular permission on any UAC group and records an immutable [StaffAuditLog].
  void toggleGroupPermission({
    required String actorId,
    required String groupId,
    required String permissionKey,
    required bool enabled,
  }) {
    _requirePermission(actorId, AbePermissions.uacManageRoles);
    if (!_groupDefinitions.containsKey(groupId)) {
      throw ArgumentError.value(groupId, 'groupId', 'Unknown UAC group.');
    }
    if (!AbePermissions.allKeys.contains(permissionKey)) {
      throw ArgumentError.value(permissionKey, 'permissionKey', 'Unknown permission.');
    }
    if (!enabled &&
        groupId == AbeUacGroupId.superAdmin.code &&
        permissionKey == AbePermissions.uacManageRoles) {
      throw StateError(
        'Lockout protection: super_admin must retain uac.manage_roles permission.',
      );
    }

    if (enabled) {
      uacMatrix.grantPermissionToGroup(groupId, permissionKey);
    } else {
      uacMatrix.revokePermissionFromGroup(groupId, permissionKey);
    }

    recordAuditLog(
      actorId: actorId,
      action: enabled ? 'uac.grant_permission' : 'uac.revoke_permission',
      targetId: '$groupId:$permissionKey',
      notes: '${enabled ? 'Granted' : 'Revoked'} $permissionKey on $groupId',
    );
  }

  /// Invites a staff or partner member into a UAC group and logs the invite.
  StaffDirectoryMember inviteStaffMember({
    required String actorId,
    required String userId,
    required String displayName,
    required String email,
    required String uacGroupId,
    required String city,
  }) {
    _requirePermission(actorId, AbePermissions.uacManageRoles);
    if (!_groupDefinitions.containsKey(uacGroupId)) {
      throw ArgumentError.value(uacGroupId, 'uacGroupId', 'Unknown UAC group.');
    }

    final member = StaffDirectoryMember(
      userId: userId,
      displayName: displayName,
      email: email,
      uacGroupId: uacGroupId,
      city: city,
      isActive: true,
    );
    _staffDirectory[member.userId] = member;
    uacMatrix.assignUserGroup(member.userId, member.uacGroupId);
    uacMatrix.setUserActiveStatus(member.userId, isActive: true);

    recordAuditLog(
      actorId: actorId,
      action: 'uac.invite_staff',
      targetId: member.userId,
      notes: 'Invited ${member.displayName} to ${member.uacGroupId}',
    );
    return member;
  }

  /// 1-click instant access revocation for a staff/partner member.
  StaffDirectoryMember revokeStaffAccess({
    required String actorId,
    required String targetUserId,
    String reason = 'Revoked by Admin',
  }) {
    _requirePermission(actorId, AbePermissions.uacManageRoles);
    if (actorId == targetUserId) {
      throw StateError('Admins cannot revoke their own active session.');
    }
    final existing = _staffDirectory[targetUserId];
    if (existing == null) {
      throw StateError('Staff member $targetUserId not found.');
    }

    final updated = existing.copyWith(isActive: false);
    _staffDirectory[targetUserId] = updated;
    uacMatrix.setUserActiveStatus(targetUserId, isActive: false);

    recordAuditLog(
      actorId: actorId,
      action: 'uac.revoke_access',
      targetId: targetUserId,
      notes: reason,
    );
    return updated;
  }

  /// Exports the SARS / Accountant ledger CSV when actor holds `ledger.export`.
  String exportSarsLedgerCsv({required String actorId}) {
    _requirePermission(actorId, AbePermissions.ledgerExport);
    recordAuditLog(
      actorId: actorId,
      action: 'ledger.export_csv',
      targetId: 'financial_ledger',
      notes: 'Exported SARS/Accountant CSV ledger',
    );
    return walletService.exportLedgerCsv();
  }

  /// Creates or pauses a promo/voucher code (`vouchers.manage` required).
  PromoCouponRecord createCoupon({
    required String actorId,
    required PromoCouponRecord coupon,
  }) {
    _requirePermission(actorId, AbePermissions.vouchersManage);
    final saved = voucherService.createOrUpdateCoupon(coupon);
    recordAuditLog(
      actorId: actorId,
      action: 'voucher.create',
      targetId: saved.code,
      notes: 'Created coupon ${saved.code}',
    );
    return saved;
  }

  PromoCouponRecord toggleCouponActive({
    required String actorId,
    required String code,
    required bool isActive,
  }) {
    _requirePermission(actorId, AbePermissions.vouchersManage);
    final updated = voucherService.setCouponActive(code, isActive: isActive);
    recordAuditLog(
      actorId: actorId,
      action: isActive ? 'voucher.resume' : 'voucher.pause',
      targetId: updated.code,
      notes: '${isActive ? 'Resumed' : 'Paused'} coupon ${updated.code}',
    );
    return updated;
  }

  /// Creates a single-use-per-account promo voucher (`perUserLimit: 1`, no stacking).
  PromoCouponRecord createSingleUsePromo({
    required String actorId,
    required String id,
    required String code,
    required VoucherDiscountType discountType,
    required int discountValue,
    int minSpendZar = 200,
    int maxRedemptions = 250,
    DateTime? expiresAtUtc,
    String issuedForReason = 'admin_campaign',
  }) {
    final coupon = PromoCouponRecord(
      id: id,
      code: code,
      discountType: discountType,
      discountValue: discountValue,
      minSpendZar: minSpendZar,
      maxRedemptions: maxRedemptions,
      perUserLimit: 1,
      expiresAtUtc: expiresAtUtc,
      issuedForReason: issuedForReason,
    );
    return createCoupon(actorId: actorId, coupon: coupon);
  }

  /// Permanently deactivates a promo voucher (`vouchers.manage` required).
  PromoCouponRecord revokeCoupon({
    required String actorId,
    required String code,
  }) {
    _requirePermission(actorId, AbePermissions.vouchersManage);
    final updated = voucherService.setCouponActive(code, isActive: false);
    recordAuditLog(
      actorId: actorId,
      action: 'voucher.revoke',
      targetId: updated.code,
      notes: 'Revoked coupon ${updated.code}',
    );
    return updated;
  }

  /// Registers or updates an authenticated staff member from Firestore `users/{uid}`.
  void ensureStaffMember({
    required String userId,
    required String displayName,
    required String email,
    required String uacGroupId,
    required String city,
    bool isActive = true,
  }) {
    final member = StaffDirectoryMember(
      userId: userId,
      displayName: displayName,
      email: email,
      uacGroupId: uacGroupId,
      city: city,
      isActive: isActive,
    );
    _staffDirectory[member.userId] = member;
    uacMatrix.assignUserGroup(member.userId, member.uacGroupId);
    uacMatrix.setUserActiveStatus(member.userId, isActive: member.isActive);
  }

  /// Hydrates Founder Admin Console collections from Firestore and honours Global Demo Mode.
  void hydrateFounderConsoleData({
    required List<TechProfile> liveArtists,
    required List<CommercialVenue> liveVenues,
    required List<LocationMoveRequest> liveMoveRequests,
    required List<PromoCouponRecord> liveCoupons,
    required bool fallbackToDemoSeed,
    DisputeResolutionService? disputeService,
    List<DisputeTicket> liveDisputes = const <DisputeTicket>[],
  }) {
    _globalDemoModeEnabled = fallbackToDemoSeed;

    _artists.clear();
    final artistSource = liveArtists.isNotEmpty
        ? liveArtists
        : (fallbackToDemoSeed
            ? _buildDefaultDemoArtists()
            : const <TechProfile>[]);
    for (final artist in artistSource) {
      _artists[artist.userId] = artist;
    }

    _venues.clear();
    final venueSource = liveVenues.isNotEmpty
        ? liveVenues
        : (fallbackToDemoSeed
            ? _buildDefaultDemoVenues()
            : const <CommercialVenue>[]);
    for (final venue in venueSource) {
      _venues[venue.id] = venue;
    }

    _locationMoveRequests.clear();
    final moveSource = liveMoveRequests.isNotEmpty
        ? liveMoveRequests
        : (fallbackToDemoSeed
            ? _buildDefaultDemoMoveRequests()
            : const <LocationMoveRequest>[]);
    for (final req in moveSource) {
      _locationMoveRequests[req.id] = req;
    }

    voucherService.hydrateFromBackend(
      liveCoupons,
      fallbackToDemoSeed: fallbackToDemoSeed,
    );
    disputeService?.hydrateFromBackend(
      liveDisputes,
      fallbackToDemoSeed: fallbackToDemoSeed,
    );
  }

  /// Updates the Global Demo Mode fallback flag (`uac.manage_roles` or `techs.approve`).
  bool setGlobalDemoMode({
    required String actorId,
    required bool enabled,
  }) {
    if (!_actorHasPermission(actorId, AbePermissions.uacManageRoles) &&
        !_actorHasPermission(actorId, AbePermissions.techsApprove)) {
      throw StateError(
        'Access denied: actor $actorId lacks permission to toggle Global Demo Mode.',
      );
    }
    _globalDemoModeEnabled = enabled;
    recordAuditLog(
      actorId: actorId,
      action: 'config.toggle_demo_mode',
      targetId: 'runtime_flags',
      notes: enabled
          ? 'Enabled demo seed fallback mode'
          : 'Disabled demo seed fallback (live CPT & JHB data only)',
    );
    return _globalDemoModeEnabled;
  }

  /// Adds or edits a nail artist profile (`techs.approve` required).
  TechProfile upsertArtist({
    required String actorId,
    required TechProfile artist,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final isNew = !_artists.containsKey(artist.userId);
    _artists[artist.userId] = artist;
    recordAuditLog(
      actorId: actorId,
      action: isNew ? 'tech.add' : 'tech.edit',
      targetId: artist.userId,
      notes: '${isNew ? 'Added' : 'Updated'} artist ${artist.displayName} (${artist.city})',
    );
    return artist;
  }

  /// Approves or unapproves a nail artist (`techs.approve` required).
  TechProfile setArtistApproved({
    required String actorId,
    required String techId,
    required bool isApproved,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final existing = _artists[techId];
    if (existing == null) {
      throw StateError('Artist $techId not found.');
    }
    final updated = existing.copyWith(isApproved: isApproved);
    _artists[techId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: isApproved ? 'tech.approve' : 'tech.unapprove',
      targetId: techId,
      notes: '${isApproved ? 'Approved' : 'Unapproved'} ${existing.displayName}',
    );
    return updated;
  }

  /// Suspends or reactivates a nail artist (`techs.approve` required).
  TechProfile setArtistSuspended({
    required String actorId,
    required String techId,
    required bool isSuspended,
    String reason = '',
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final existing = _artists[techId];
    if (existing == null) {
      throw StateError('Artist $techId not found.');
    }
    final updated = existing.copyWith(isSuspended: isSuspended);
    _artists[techId] = updated;
    final cleanReason = InputSanitiser.sanitiseText(reason, maxLength: 200);
    recordAuditLog(
      actorId: actorId,
      action: isSuspended ? 'tech.suspend' : 'tech.reactivate',
      targetId: techId,
      notes: cleanReason.isNotEmpty
          ? cleanReason
          : '${isSuspended ? 'Suspended' : 'Reactivated'} ${existing.displayName}',
    );
    return updated;
  }

  /// Applies a merit tier fast-track override (`techs.award_pro` required).
  TechProfile applyTierOverride({
    required String actorId,
    required String techId,
    required TechTierBadge newTier,
    required String reason,
  }) {
    _requirePermission(actorId, AbePermissions.techsAwardPro);
    final existing = _artists[techId];
    if (existing == null) {
      throw StateError('Artist $techId not found.');
    }
    final cleanReason = InputSanitiser.sanitiseText(reason, maxLength: 200);
    if (cleanReason.isEmpty) {
      throw ArgumentError('A reason is required for a tier fast-track override.');
    }
    final updated = existing.copyWith(
      tierBadge: newTier,
      adminTierOverride: newTier,
      adminTierOverrideReason: cleanReason,
    );
    _artists[techId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: 'tech.tier_override',
      targetId: techId,
      notes: 'Set ${existing.displayName} to ${newTier.code}: $cleanReason',
    );
    return updated;
  }

  /// Records a pending commercial venue move request.
  LocationMoveRequest submitLocationMoveRequest(LocationMoveRequest request) {
    _locationMoveRequests[request.id] = request;
    return request;
  }

  /// Approves or declines a pending artist location move request (`techs.approve` required).
  LocationMoveRequest resolveLocationMoveRequest({
    required String actorId,
    required String requestId,
    required bool approved,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final existing = _locationMoveRequests[requestId];
    if (existing == null) {
      throw StateError('Location move request $requestId not found.');
    }
    if (existing.status != 'pending') {
      throw StateError('Location move request $requestId is already ${existing.status}.');
    }
    if (approved) {
      final targetVenue = _venues[existing.toVenueId];
      if (targetVenue != null &&
          (!targetVenue.isVerified || targetVenue.city != existing.city)) {
        throw StateError(
          'Destination venue ${existing.toVenueId} must be verified in ${existing.city}.',
        );
      }
      final existingArtist = _artists[existing.techId];
      if (existingArtist != null) {
        _artists[existing.techId] = existingArtist.copyWith(
          verifiedStudioId: existing.toVenueId,
          city: existing.city,
        );
      }
    }

    final updated = existing.copyWith(
      status: approved ? 'approved' : 'declined',
      reviewedBy: actorId,
      reviewedAtIso: _clock().toUtc().toIso8601String(),
    );
    _locationMoveRequests[requestId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: approved ? 'tech.move_approve' : 'tech.move_decline',
      targetId: requestId,
      notes:
          '${approved ? 'Approved' : 'Declined'} move for ${existing.techName} to ${existing.toVenueName}',
    );
    return updated;
  }

  /// Adds or edits a commercial studio or partner salon (`techs.approve` required).
  CommercialVenue upsertVenue({
    required String actorId,
    required CommercialVenue venue,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final isNew = !_venues.containsKey(venue.id);
    _venues[venue.id] = venue;
    recordAuditLog(
      actorId: actorId,
      action: isNew ? 'venue.add' : 'venue.edit',
      targetId: venue.id,
      notes: '${isNew ? 'Added' : 'Updated'} venue ${venue.name} (${venue.city})',
    );
    return venue;
  }

  /// Verifies or unverifies a commercial venue (`techs.approve` required).
  CommercialVenue setVenueVerified({
    required String actorId,
    required String venueId,
    required bool isVerified,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final existing = _venues[venueId];
    if (existing == null) {
      throw StateError('Commercial venue $venueId not found.');
    }
    final updated = CommercialVenue(
      id: existing.id,
      name: existing.name,
      city: existing.city,
      suburb: existing.suburb,
      address: existing.address,
      type: existing.type,
      isVerified: isVerified,
      emptyChairFeeZar: existing.emptyChairFeeZar,
      latitude: existing.latitude,
      longitude: existing.longitude,
      operatingHours: existing.operatingHours,
      chairCount: existing.chairCount,
      abeChairAllocation: existing.abeChairAllocation,
    );
    _venues[venueId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: isVerified ? 'venue.verify' : 'venue.unverify',
      targetId: venueId,
      notes: '${isVerified ? 'Verified' : 'Unverified'} ${existing.name}',
    );
    return updated;
  }

  static List<TechProfile> _buildDefaultDemoArtists() {
    return <TechProfile>[
      TechProfile(
        userId: 'tech_cpt_01',
        displayName: 'Nadia Jacobs',
        tierBadge: TechTierBadge.certifiedPro,
        verifiedStudioId: 'venue_cpt_seapoint_01',
        city: 'CPT',
        bio: 'Structured BIAB and micro French specialist in Sea Point.',
        rating: 4.95,
        completedBookingsCount: 42,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_01',
        displayName: 'Lerato Khumalo',
        tierBadge: TechTierBadge.certifiedPro,
        verifiedStudioId: 'venue_jhb_rosebank_01',
        city: 'JHB',
        bio: 'Gel-X extensions and glazed chrome sets in Rosebank.',
        rating: 4.9,
        completedBookingsCount: 36,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_cpt_02',
        displayName: 'Amina Abrahams',
        tierBadge: TechTierBadge.verified,
        verifiedStudioId: 'venue_cpt_claremont_02',
        city: 'CPT',
        bio: 'Soft blush ombre and natural nail strengthening.',
        rating: 4.85,
        completedBookingsCount: 24,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_02',
        displayName: 'Thando Mokoena',
        tierBadge: TechTierBadge.verified,
        verifiedStudioId: 'venue_jhb_sandton_02',
        city: 'JHB',
        bio: 'Tortoiseshell nail art and sculpted gel sets in Sandton.',
        rating: 4.8,
        completedBookingsCount: 19,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_cpt_03',
        displayName: 'Chloe van der Merwe',
        tierBadge: TechTierBadge.rising,
        verifiedStudioId: 'venue_cpt_seapoint_01',
        city: 'CPT',
        bio: 'Established Cape Town nail artist onboarding into Glossit.',
        rating: 5.0,
        completedBookingsCount: 0,
        isApproved: false,
      ),
    ];
  }

  static List<CommercialVenue> _buildDefaultDemoVenues() {
    return <CommercialVenue>[
      CommercialVenue(
        id: 'venue_cpt_seapoint_01',
        name: 'Atelier Rose Studio, Sea Point',
        city: 'CPT',
        suburb: 'Sea Point',
        address: '142 Regent Road, Sea Point, Cape Town',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
        latitude: -33.9180,
        longitude: 18.3880,
        operatingHours: 'Tue - Sat 09:00 - 18:00',
        chairCount: 6,
        abeChairAllocation: 4,
      ),
      CommercialVenue(
        id: 'venue_cpt_claremont_02',
        name: 'Cavendish Lane Nail Bar, Claremont',
        city: 'CPT',
        suburb: 'Claremont',
        address: '18 Dreyer Street, Claremont, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        emptyChairFeeZar: 65,
        latitude: -33.9806,
        longitude: 18.4650,
        operatingHours: 'Mon - Sat 08:30 - 17:30',
        chairCount: 8,
        abeChairAllocation: 3,
      ),
      CommercialVenue(
        id: 'venue_jhb_rosebank_01',
        name: 'House of Alabaster, Rosebank',
        city: 'JHB',
        suburb: 'Rosebank',
        address: '24 Cradock Avenue, Rosebank, Johannesburg',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
        latitude: -26.1467,
        longitude: 28.0416,
        operatingHours: 'Tue - Sun 09:00 - 18:00',
        chairCount: 6,
        abeChairAllocation: 4,
      ),
      CommercialVenue(
        id: 'venue_jhb_sandton_02',
        name: 'Sandton Square Studio, Sandton',
        city: 'JHB',
        suburb: 'Sandton',
        address: '88 Maude Street, Sandton, Johannesburg',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
        latitude: -26.1076,
        longitude: 28.0567,
        operatingHours: 'Mon - Sat 09:00 - 18:00',
        chairCount: 5,
        abeChairAllocation: 3,
      ),
    ];
  }

  static List<LocationMoveRequest> _buildDefaultDemoMoveRequests() {
    return <LocationMoveRequest>[
      LocationMoveRequest(
        id: 'loc_req_01',
        techId: 'tech_jhb_02',
        techName: 'Thando Mokoena',
        fromVenueName: 'Sandton Square Studio, Sandton',
        toVenueId: 'venue_jhb_rosebank_01',
        toVenueName: 'House of Alabaster, Rosebank',
        city: 'JHB',
        reason: 'Moving closer to existing Rosebank clientele.',
        status: 'pending',
        createdAtIso: '2026-12-08T10:00:00.000Z',
      ),
    ];
  }
}
