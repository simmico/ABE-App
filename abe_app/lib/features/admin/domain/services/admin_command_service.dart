import '../../../../core/config/brand_config.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../booking/domain/models/appointment_lock_models.dart';
import '../../../booking/domain/models/booking_modifier.dart';
import '../../../booking/domain/services/booking_calculator_service.dart';
import '../../../disputes/domain/models/dispute_and_audit_models.dart';
import '../../../disputes/domain/services/dispute_resolution_service.dart';
import '../../../portfolio/domain/models/visual_contract_item.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../../wallet/domain/models/wallet_ledger_models.dart';
import '../../../wallet/domain/services/coupon_voucher_service.dart';
import '../../../wallet/domain/services/wallet_and_ledger_service.dart';
import '../models/admin_telemetry_models.dart';
import '../models/audition_rubric_model.dart';
import '../models/cancellation_abuse_model.dart';
import '../models/salon_addendum_model.dart';

export '../models/admin_telemetry_models.dart';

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

/// Look moderation record pairing a [VisualContractItem] with moderation metadata.
class LookModerationRecord {
  const LookModerationRecord({
    required this.item,
    this.moderationStatus = 'approved',
    this.moderationReason,
    this.seededBy,
  });

  final VisualContractItem item;
  final String moderationStatus;
  final String? moderationReason;
  final String? seededBy;

  LookModerationRecord copyWith({
    VisualContractItem? item,
    String? moderationStatus,
    String? moderationReason,
  }) {
    return LookModerationRecord(
      item: item ?? this.item,
      moderationStatus: moderationStatus ?? this.moderationStatus,
      moderationReason: moderationReason ?? this.moderationReason,
      seededBy: seededBy,
    );
  }
}

/// Orchestrates Rio & Aqeelah's 6-Workspace Admin Studio:
/// 1. Overview & Finance (KPIs, 3-line ledger explorer, Thursday EFT payout batches, SARS CSV, Demo Mode)
/// 2. Artists & Auditions (Onboarding applications, tech directory, 12-point Certified Pro rubric, location moves)
/// 3. Salons & Chairs (Salon applications, commercial venues, 1-page addendum + reception badges, 35% simulator)
/// 4. Looks & Moderation (Nail look gallery, policy warnings, Approve/Hide/Edit, In-App Founding Look Seeder)
/// 5. Disputes, Cancellations & Safety (3-photo evidence, actual booking amount, 15-min no-show & security alerts)
/// 6. Vouchers, Team & Access (Single-use vouchers, UAC groups, staff directory, immutable audit log)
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
            email: 'rio@glossit.co.za',
            uacGroupId: AbeUacGroupId.superAdmin.code,
            city: 'JHB',
          ),
          StaffDirectoryMember(
            userId: 'admin_aqeelah',
            displayName: 'Aqeelah (Co-Founder)',
            email: 'aqeelah@glossit.co.za',
            uacGroupId: AbeUacGroupId.opsAdmin.code,
            city: 'CPT',
          ),
          StaffDirectoryMember(
            userId: 'staff_support_01',
            displayName: 'Zanele D.',
            email: 'zanele.support@glossit.co.za',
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

    _seedDemoCollections();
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
  final Map<String, TechOnboardingApplicationRecord> _techApplications =
      <String, TechOnboardingApplicationRecord>{};
  final Map<String, SalonPartnerApplicationRecord> _salonApplications =
      <String, SalonPartnerApplicationRecord>{};
  final List<CertifiedProAuditionAssessment> _auditions =
      <CertifiedProAuditionAssessment>[];
  final Map<String, LookModerationRecord> _looks =
      <String, LookModerationRecord>{};
  final List<PayoutBatchSummary> _payoutBatches = <PayoutBatchSummary>[];
  final Map<String, SupportSecurityAlert> _securityAlerts =
      <String, SupportSecurityAlert>{};
  final Map<String, CancellationAbuseRecord> _cancellationAbuseRecords =
      <String, CancellationAbuseRecord>{};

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
  List<TechOnboardingApplicationRecord> get techApplications =>
      List<TechOnboardingApplicationRecord>.unmodifiable(
        _techApplications.values,
      );
  List<SalonPartnerApplicationRecord> get salonApplications =>
      List<SalonPartnerApplicationRecord>.unmodifiable(
        _salonApplications.values,
      );
  List<CertifiedProAuditionAssessment> get auditions =>
      List<CertifiedProAuditionAssessment>.unmodifiable(_auditions);
  List<LookModerationRecord> get looks =>
      List<LookModerationRecord>.unmodifiable(_looks.values);
  List<PayoutBatchSummary> get payoutBatches =>
      List<PayoutBatchSummary>.unmodifiable(_payoutBatches);
  List<SupportSecurityAlert> get securityAlerts =>
      List<SupportSecurityAlert>.unmodifiable(_securityAlerts.values);
  List<CancellationAbuseRecord> get cancellationAbuseRecords =>
      List<CancellationAbuseRecord>.unmodifiable(
        _cancellationAbuseRecords.values,
      );

  void _seedDemoCollections() {
    for (final artist in _buildDefaultDemoArtists()) {
      _artists[artist.userId] = artist;
    }
    for (final venue in _buildDefaultDemoVenues()) {
      _venues[venue.id] = venue;
    }
    for (final req in _buildDefaultDemoMoveRequests()) {
      _locationMoveRequests[req.id] = req;
    }
    for (final app in _buildDefaultDemoTechApplications()) {
      _techApplications[app.id] = app;
    }
    for (final app in _buildDefaultDemoSalonApplications()) {
      _salonApplications[app.id] = app;
    }
    for (final look in _buildDefaultDemoLooks()) {
      _looks[look.item.id] = look;
    }
    _payoutBatches.addAll(_buildDefaultDemoPayoutBatches());
    for (final alert in _buildDefaultDemoSecurityAlerts()) {
      _securityAlerts[alert.id] = alert;
    }
    for (final rec in _buildDefaultDemoAbuseRecords()) {
      _cancellationAbuseRecords[rec.id] = rec;
    }
  }

  String? resolveCityForTech(String techId) {
    final artist = _artists[techId];
    if (artist != null) return artist.city;
    for (final look in _looks.values) {
      if (look.item.techId == techId) return look.item.city;
    }
    return null;
  }

  String? resolveCityForVenue(String venueId) => _venues[venueId]?.city;

  String? resolveCityForBookingGroup(AdminBookingLedgerGroup group) {
    for (final e in group.entries) {
      if (e.entryType == LedgerEntryType.techPendingEarning) {
        final city = resolveCityForTech(e.userId);
        if (city != null) return city;
      } else if (e.entryType == LedgerEntryType.salonChairFeeCredit) {
        final city = resolveCityForVenue(e.userId);
        if (city != null) return city;
      }
    }
    return null;
  }

  bool batchMatchesCity(PayoutBatchSummary batch, String cityFilter) {
    if (cityFilter == 'ALL') return true;
    final upperId = '${batch.id} ${batch.peachBatchReference}'.toUpperCase();
    final mentionsCpt = upperId.contains('CPT');
    final mentionsJhb = upperId.contains('JHB');
    if (mentionsCpt || mentionsJhb) {
      return cityFilter == 'CPT' ? mentionsCpt : mentionsJhb;
    }
    final resolvedCities = <String>{};
    for (final b in batch.failedBeneficiaries) {
      final c = resolveCityForTech(b.beneficiaryId) ??
          resolveCityForVenue(b.beneficiaryId);
      if (c != null) resolvedCities.add(c);
    }
    if (resolvedCities.isNotEmpty) {
      return resolvedCities.contains(cityFilter);
    }
    return false;
  }

  AdminTelemetrySnapshot buildTelemetrySnapshot({
    int openDisputesCount = 0,
    String cityFilter = 'ALL',
  }) {
    if (cityFilter == 'ALL') {
      final totalFloat = walletService.totalClientWalletFloatCents +
          walletService.totalPendingTechPayoutsCents +
          walletService.totalPendingSalonPayoutsCents;
      return AdminTelemetrySnapshot(
        totalFloatCents: totalFloat,
        totalGmvCents: walletService.totalGmvCents,
        platformRevenueCents: walletService.platformRevenueCents,
        cptBookingsCount: cptBookingsCount,
        jhbBookingsCount: jhbBookingsCount,
        chairTurnoverRate: chairTurnoverRate,
        salonPayoutsPendingCents: walletService.totalPendingSalonPayoutsCents,
        openDisputesCount: openDisputesCount,
        openSecurityAlertsCount:
            _securityAlerts.values.where((a) => !a.isResolved).length,
      );
    }

    final cityGroups = buildBookingLedgerGroups(cityFilter: cityFilter);
    final cityGmvCents = cityGroups.fold<int>(
      0,
      (sum, g) => sum + g.grossAmountCents,
    );
    final cityPlatformRevenueCents = cityGroups.fold<int>(
      0,
      (sum, g) => sum + g.platformFeeCents,
    );
    final citySalonPendingCents = _venues.values
        .where((v) => v.city == cityFilter)
        .fold<int>(
          0,
          (sum, v) => sum + walletService.getSalonPendingPayoutCents(v.id),
        );
    final cityTechPendingCents = _artists.values
        .where((a) => a.city == cityFilter)
        .fold<int>(
          0,
          (sum, a) =>
              sum + walletService.getTechAccount(a.userId).unpaidNetEarningsCents,
        );
    final cityTotalFloatCents = cityTechPendingCents + citySalonPendingCents;
    final cityAlertsCount = _securityAlerts.values
        .where((a) => !a.isResolved && resolveCityForTech(a.techId) == cityFilter)
        .length;
    final totalBookings = cptBookingsCount + jhbBookingsCount;
    final cityBookings =
        cityFilter == 'CPT' ? cptBookingsCount : jhbBookingsCount;
    final cityTurnover = totalBookings > 0
        ? chairTurnoverRate * (cityBookings / totalBookings)
        : 0.0;

    return AdminTelemetrySnapshot(
      totalFloatCents: cityTotalFloatCents,
      totalGmvCents: cityGmvCents,
      platformRevenueCents: cityPlatformRevenueCents,
      cptBookingsCount: cptBookingsCount,
      jhbBookingsCount: jhbBookingsCount,
      chairTurnoverRate: cityTurnover,
      salonPayoutsPendingCents: citySalonPendingCents,
      openDisputesCount: openDisputesCount,
      openSecurityAlertsCount: cityAlertsCount,
    );
  }

  /// Groups ledger entries by `bookingId` into 3-line audit summaries.
  List<AdminBookingLedgerGroup> buildBookingLedgerGroups({
    String cityFilter = 'ALL',
  }) {
    final byBooking = <String, List<FinancialLedgerEntry>>{};
    for (final entry in walletService.ledgerEntries) {
      final bid = entry.bookingId;
      if (bid == null || bid.isEmpty) continue;
      if (entry.entryType != LedgerEntryType.platformCommission &&
          entry.entryType != LedgerEntryType.salonChairFeeCredit &&
          entry.entryType != LedgerEntryType.techPendingEarning) {
        continue;
      }
      byBooking.putIfAbsent(bid, () => <FinancialLedgerEntry>[]).add(entry);
    }

    final groups = <AdminBookingLedgerGroup>[];
    byBooking.forEach((bookingId, entries) {
      var platformFee = 0;
      var salonFee = 0;
      var techNet = 0;
      var foundingZero = false;
      for (final e in entries) {
        switch (e.entryType) {
          case LedgerEntryType.platformCommission:
            platformFee += e.amountZarCents;
            if (e.description.toLowerCase().contains('founding artist')) {
              foundingZero = true;
            }
          case LedgerEntryType.salonChairFeeCredit:
            salonFee += e.amountZarCents;
          case LedgerEntryType.techPendingEarning:
            techNet += e.amountZarCents;
          default:
            break;
        }
      }
      final group = AdminBookingLedgerGroup(
        bookingId: bookingId,
        grossAmountCents: platformFee + salonFee + techNet,
        platformFeeCents: platformFee,
        salonChairFeeCents: salonFee,
        techNetCents: techNet,
        isFoundingZeroFee: foundingZero,
        entries: List<FinancialLedgerEntry>.unmodifiable(entries),
      );
      if (cityFilter == 'ALL' || resolveCityForBookingGroup(group) == cityFilter) {
        groups.add(group);
      }
    });
    return groups;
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

  PromoCouponRecord createSingleUsePromo({
    required String actorId,
    required String id,
    required String code,
    required VoucherDiscountType discountType,
    required int discountValue,
    int minSpendZar = 250,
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

  void removeCustomUacGroup(String groupId) {
    final existing = _groupDefinitions[groupId];
    if (existing != null && existing.isCustom) {
      _groupDefinitions.remove(groupId);
      for (final perm in uacMatrix.permissionsForGroup(groupId).toList()) {
        uacMatrix.revokePermissionFromGroup(groupId, perm);
      }
    }
  }

  void removeStaffMember(String userId) {
    _staffDirectory.remove(userId);
    uacMatrix.setUserActiveStatus(userId, isActive: false);
  }

  void rollbackTechApplication({
    required TechOnboardingApplicationRecord previousApplication,
    String? removeCreatedTechId,
  }) {
    _techApplications[previousApplication.id] = previousApplication;
    if (removeCreatedTechId != null && removeCreatedTechId.isNotEmpty) {
      _artists.remove(removeCreatedTechId);
    }
  }

  void restoreLocationMoveRequest({
    required LocationMoveRequest previousRequest,
    TechProfile? previousArtist,
  }) {
    _locationMoveRequests[previousRequest.id] = previousRequest;
    if (previousArtist != null) {
      _artists[previousArtist.userId] = previousArtist;
    }
  }

  void rollbackSalonApplication({
    required SalonPartnerApplicationRecord previousApplication,
    String? removeCreatedVenueId,
  }) {
    _salonApplications[previousApplication.id] = previousApplication;
    if (removeCreatedVenueId != null && removeCreatedVenueId.isNotEmpty) {
      _venues.remove(removeCreatedVenueId);
    }
  }

  void removeLook(String lookId) {
    _looks.remove(lookId);
  }

  void restoreCancellationAbuseRecord(CancellationAbuseRecord previous) {
    _cancellationAbuseRecords[previous.id] = previous;
  }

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

  void hydrateFounderConsoleData({
    required List<TechProfile> liveArtists,
    required List<CommercialVenue> liveVenues,
    required List<LocationMoveRequest> liveMoveRequests,
    required List<PromoCouponRecord> liveCoupons,
    required bool fallbackToDemoSeed,
    DisputeResolutionService? disputeService,
    List<DisputeTicket> liveDisputes = const <DisputeTicket>[],
    List<TechOnboardingApplicationRecord> liveTechApplications =
        const <TechOnboardingApplicationRecord>[],
    List<SalonPartnerApplicationRecord> liveSalonApplications =
        const <SalonPartnerApplicationRecord>[],
    List<LookModerationRecord> liveLooks = const <LookModerationRecord>[],
    List<PayoutBatchSummary> livePayoutBatches = const <PayoutBatchSummary>[],
    List<SupportSecurityAlert> liveSecurityAlerts =
        const <SupportSecurityAlert>[],
    List<CancellationAbuseRecord> liveAbuseRecords =
        const <CancellationAbuseRecord>[],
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

    _techApplications.clear();
    final techAppSource = liveTechApplications.isNotEmpty
        ? liveTechApplications
        : (fallbackToDemoSeed
            ? _buildDefaultDemoTechApplications()
            : const <TechOnboardingApplicationRecord>[]);
    for (final app in techAppSource) {
      _techApplications[app.id] = app;
    }

    _salonApplications.clear();
    final salonAppSource = liveSalonApplications.isNotEmpty
        ? liveSalonApplications
        : (fallbackToDemoSeed
            ? _buildDefaultDemoSalonApplications()
            : const <SalonPartnerApplicationRecord>[]);
    for (final app in salonAppSource) {
      _salonApplications[app.id] = app;
    }

    _looks.clear();
    final lookSource = liveLooks.isNotEmpty
        ? liveLooks
        : (fallbackToDemoSeed
            ? _buildDefaultDemoLooks()
            : const <LookModerationRecord>[]);
    for (final look in lookSource) {
      _looks[look.item.id] = look;
    }

    _payoutBatches
      ..clear()
      ..addAll(
        livePayoutBatches.isNotEmpty
            ? livePayoutBatches
            : (fallbackToDemoSeed
                ? _buildDefaultDemoPayoutBatches()
                : const <PayoutBatchSummary>[]),
      );

    _securityAlerts.clear();
    final alertSource = liveSecurityAlerts.isNotEmpty
        ? liveSecurityAlerts
        : (fallbackToDemoSeed
            ? _buildDefaultDemoSecurityAlerts()
            : const <SupportSecurityAlert>[]);
    for (final alert in alertSource) {
      _securityAlerts[alert.id] = alert;
    }

    _cancellationAbuseRecords.clear();
    final abuseSource = liveAbuseRecords.isNotEmpty
        ? liveAbuseRecords
        : (fallbackToDemoSeed
            ? _buildDefaultDemoAbuseRecords()
            : const <CancellationAbuseRecord>[]);
    for (final rec in abuseSource) {
      _cancellationAbuseRecords[rec.id] = rec;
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

  /// Records a 6-standard 12-point Certified Pro audition (`techs.award_pro`).
  CertifiedProAuditionAssessment submitCertifiedProAudition({
    required String actorId,
    required String techId,
    required int cuticleNeatnessScore,
    required int apexBalanceScore,
    required int shapingConsistencyScore,
    required int surfaceFinishScore,
    required int hygieneVenueScore,
    required int photoHonestyScore,
    int evaluatedSetCount = CertifiedProAuditionAssessment.requiredSetCount,
    String feedback = '',
  }) {
    _requirePermission(actorId, AbePermissions.techsAwardPro);
    final existing = _artists[techId];
    if (existing == null) {
      throw StateError('Artist $techId not found.');
    }
    final now = _clock().toUtc();
    final assessment = CertifiedProAuditionAssessment(
      id: 'aud_${techId}_${now.millisecondsSinceEpoch}',
      techId: techId,
      assessorId: actorId,
      evaluatedSetCount: evaluatedSetCount,
      cuticleNeatnessScore: cuticleNeatnessScore,
      apexBalanceScore: apexBalanceScore,
      shapingConsistencyScore: shapingConsistencyScore,
      surfaceFinishScore: surfaceFinishScore,
      hygieneVenueScore: hygieneVenueScore,
      photoHonestyScore: photoHonestyScore,
      createdAtIso: now.toIso8601String(),
      feedback: feedback,
    );
    _auditions.add(assessment);

    if (assessment.passed) {
      _artists[techId] = existing.copyWith(
        tierBadge: TechTierBadge.certifiedPro,
        adminTierOverride: TechTierBadge.certifiedPro,
        adminTierOverrideReason:
            'Certified Pro audition passed (${assessment.averageScore.toStringAsFixed(0)}/12 across $evaluatedSetCount sets)',
      );
    }

    recordAuditLog(
      actorId: actorId,
      action: assessment.passed ? 'tech.audition_pass' : 'tech.audition_fail',
      targetId: techId,
      notes: assessment.passed
          ? 'Passed Certified Pro rubric (${assessment.averageScore.toStringAsFixed(0)}/12)'
          : 'Failed Certified Pro rubric (${assessment.averageScore.toStringAsFixed(0)}/12); retry after 14 days',
    );
    return assessment;
  }

  TechOnboardingApplicationRecord resolveTechApplication({
    required String actorId,
    required String applicationId,
    required bool approved,
    String? assignedStudioId,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final app = _techApplications[applicationId];
    if (app == null) {
      throw StateError('Tech onboarding application $applicationId not found.');
    }
    final nextStatus = approved ? 'approved' : 'rejected';
    final updated = app.copyWith(status: nextStatus);
    _techApplications[applicationId] = updated;

    if (approved) {
      final fallbackVenue = _venues.values.firstWhere(
        (v) => v.city == app.city && v.isVerified,
        orElse: () => _venues.values.first,
      );
      final studioId = (assignedStudioId != null && assignedStudioId.isNotEmpty)
          ? assignedStudioId
          : fallbackVenue.id;
      final newUid = 'tech_${app.id}';
      _artists[newUid] = TechProfile(
        userId: newUid,
        displayName: app.fullName,
        tierBadge: TechTierBadge.rising,
        verifiedStudioId: studioId,
        city: app.city,
        bio: '${app.specialty} (${app.instagramHandle})',
        isApproved: true,
      );
    }

    recordAuditLog(
      actorId: actorId,
      action: approved ? 'tech_app.approve' : 'tech_app.reject',
      targetId: applicationId,
      notes: '${approved ? 'Approved' : 'Rejected'} ${app.fullName} (${app.city})',
    );
    return updated;
  }

  SalonPartnerApplicationRecord resolveSalonApplication({
    required String actorId,
    required String applicationId,
    required bool approved,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final app = _salonApplications[applicationId];
    if (app == null) {
      throw StateError('Salon partner application $applicationId not found.');
    }
    final updated = app.copyWith(
      status: approved ? 'approved' : 'rejected',
    );
    _salonApplications[applicationId] = updated;

    if (approved) {
      final venueId = 'venue_${app.id}';
      _venues[venueId] = CommercialVenue(
        id: venueId,
        name: app.salonName,
        city: app.city,
        suburb: app.suburb,
        address: app.streetAddress,
        type: CommercialVenueType.partnerSalon,
        isVerified: false, // Blocked until 1-page Addendum + Reception Check-In confirmed
        hourlyChairRateCents: app.suggestedChairFeeZar * 100,
        operatingHours: app.quietDaysWindow,
        chairCount: app.availableChairs,
        abeChairAllocation: app.availableChairs,
      );
    }

    recordAuditLog(
      actorId: actorId,
      action: approved ? 'salon_app.approve' : 'salon_app.reject',
      targetId: applicationId,
      notes: '${approved ? 'Approved' : 'Rejected'} ${app.salonName} (${app.city})',
    );
    return updated;
  }

  LocationMoveRequest submitLocationMoveRequest(LocationMoveRequest request) {
    _locationMoveRequests[request.id] = request;
    return request;
  }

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
      throw StateError(
        'Location move request $requestId is already ${existing.status}.',
      );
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

  CommercialVenue upsertVenue({
    required String actorId,
    required CommercialVenue venue,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    if (venue.type == CommercialVenueType.partnerSalon &&
        venue.isVerified &&
        (!venue.addendumAccepted || !venue.receptionCheckInReady)) {
      throw StateError(
        'Partner Salon ${venue.name} cannot be verified until the 1-page Addendum is signed and Reception Check-In is ready.',
      );
    }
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
    if (isVerified &&
        existing.type == CommercialVenueType.partnerSalon &&
        (!existing.addendumAccepted || !existing.receptionCheckInReady)) {
      throw StateError(
        'Partner Salon ${existing.name} requires signed 1-page Addendum and Reception Check-In before verification.',
      );
    }
    final updated = CommercialVenue(
      id: existing.id,
      name: existing.name,
      city: existing.city,
      suburb: existing.suburb,
      address: existing.address,
      type: existing.type,
      isVerified: isVerified,
      hourlyChairRateCents: existing.hourlyChairRateCents,
      addendumAccepted: existing.addendumAccepted,
      addendumAcceptedAtIso: existing.addendumAcceptedAtIso,
      addendumVersion: existing.addendumVersion,
      receptionCheckInReady: existing.receptionCheckInReady,
      bankDetailsVerified: existing.bankDetailsVerified,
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

  CommercialVenue updatePartnerSalonCompliance({
    required String actorId,
    required String venueId,
    bool? addendumAccepted,
    String? addendumVersion,
    bool? receptionCheckInReady,
    bool? bankDetailsVerified,
    int? hourlyChairRateCents,
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    final existing = _venues[venueId];
    if (existing == null) {
      throw StateError('Commercial venue $venueId not found.');
    }
    final nextAddendum = addendumAccepted ?? existing.addendumAccepted;
    final nextReception = receptionCheckInReady ?? existing.receptionCheckInReady;
    final updated = CommercialVenue(
      id: existing.id,
      name: existing.name,
      city: existing.city,
      suburb: existing.suburb,
      address: existing.address,
      type: existing.type,
      isVerified: existing.type == CommercialVenueType.partnerSalon &&
              (!nextAddendum || !nextReception)
          ? false
          : existing.isVerified,
      hourlyChairRateCents:
          hourlyChairRateCents ?? existing.hourlyChairRateCents,
      addendumAccepted: nextAddendum,
      addendumAcceptedAtIso: nextAddendum
          ? (existing.addendumAcceptedAtIso ?? _clock().toUtc().toIso8601String())
          : null,
      addendumVersion: nextAddendum
          ? (addendumVersion ?? existing.addendumVersion ?? 'v1.0')
          : null,
      receptionCheckInReady: nextReception,
      bankDetailsVerified: bankDetailsVerified ?? existing.bankDetailsVerified,
      latitude: existing.latitude,
      longitude: existing.longitude,
      operatingHours: existing.operatingHours,
      chairCount: existing.chairCount,
      abeChairAllocation: existing.abeChairAllocation,
    );
    _venues[venueId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: 'venue.compliance_update',
      targetId: venueId,
      notes:
          'Updated ${existing.name}: addendum=${updated.addendumAccepted}, reception=${updated.receptionCheckInReady}, rate=${updated.hourlyChairRateCents}c/hr',
    );
    return updated;
  }

  LookModerationRecord moderateLook({
    required String actorId,
    required String lookId,
    required String moderationStatus,
    String? moderationReason,
    int? updatedBasePriceZar,
    int? updatedBaseDurationMinutes,
  }) {
    if (!_actorHasPermission(actorId, AbePermissions.techsApprove) &&
        !_actorHasPermission(actorId, AbePermissions.techsAwardPro)) {
      throw StateError(
        'Access denied: requires techs.approve or techs.award_pro to moderate looks.',
      );
    }
    final existing = _looks[lookId];
    if (existing == null) {
      throw StateError('Look $lookId not found.');
    }
    final nextPrice = updatedBasePriceZar ?? existing.item.basePriceZar;
    final nextDuration =
        updatedBaseDurationMinutes ?? existing.item.baseDurationMinutes;
    if (nextPrice < BrandConfig.minBasePriceZar) {
      throw ArgumentError.value(
        nextPrice,
        'updatedBasePriceZar',
        'Catalogue floor is R${BrandConfig.minBasePriceZar}.',
      );
    }

    final updatedItem = VisualContractItem(
      id: existing.item.id,
      techId: existing.item.techId,
      techDisplayName: existing.item.techDisplayName,
      techTierBadge: existing.item.techTierBadge,
      photoUrl: existing.item.photoUrl,
      title: existing.item.title,
      basePriceZar: nextPrice,
      baseDurationMinutes: nextDuration,
      city: existing.item.city,
      venueId: existing.item.venueId,
      venueName: existing.item.venueName,
      venueType: existing.item.venueType,
      styleCategory: existing.item.styleCategory,
      allowedModifiers: existing.item.allowedModifiers,
    );

    final updated = existing.copyWith(
      item: updatedItem,
      moderationStatus: moderationStatus,
      moderationReason: moderationReason,
    );
    _looks[lookId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: 'look.moderate_$moderationStatus',
      targetId: lookId,
      notes: moderationReason ?? 'Set look $lookId status to $moderationStatus',
    );
    return updated;
  }

  /// In-App Founding Look Seeder (replaces deleted `public-site/admin-seeder.html`).
  LookModerationRecord seedFoundingLook({
    required String actorId,
    required String techId,
    required String title,
    required String photoUrl,
    required int basePriceZar,
    required int baseDurationMinutes,
    required String venueId,
    String styleCategory = 'BIAB & Structured Gel',
  }) {
    _requirePermission(actorId, AbePermissions.techsApprove);
    if (basePriceZar < BrandConfig.minBasePriceZar) {
      throw ArgumentError.value(
        basePriceZar,
        'basePriceZar',
        'Base price must meet the R${BrandConfig.minBasePriceZar} catalogue floor.',
      );
    }
    final venue = _venues[venueId];
    if (venue == null || !venue.isVerified) {
      throw StateError('Venue $venueId must exist and be verified.');
    }
    final artist = _artists[techId];
    if (artist == null) {
      throw StateError('Artist $techId not found.');
    }

    if (venue.type == CommercialVenueType.partnerSalon) {
      final blocks = (baseDurationMinutes + 29) ~/ 30;
      final chairFeeCents = ((blocks * venue.hourlyChairRateCents) / 2).round();
      if (!BookingCalculatorService.isChairFeeCompliant(
        basePriceZar * 100,
        chairFeeCents,
      )) {
        final minPriceZar =
            (BookingCalculatorService.minimumCompliantLookPriceCents(
                      chairFeeCents,
                    ) /
                    100)
                .ceil();
        throw ArgumentError.value(
          basePriceZar,
          'basePriceZar',
          'Chair fee exceeds 35% of R$basePriceZar. Minimum compliant price at ${venue.name} is R$minPriceZar.',
        );
      }
    }

    final cleanTitle = InputSanitiser.sanitiseText(title, maxLength: 140);
    final lowerTitle = cleanTitle.toLowerCase();
    if (lowerTitle.contains('house call') ||
        lowerTitle.contains('home visit') ||
        lowerTitle.contains('mobile tech')) {
      throw ArgumentError('House calls are prohibited under Strict Venue-Only Policy.');
    }

    final now = _clock().toUtc();
    final look = VisualContractItem(
      id: 'look_${venue.city.toLowerCase()}_${now.millisecondsSinceEpoch}',
      techId: artist.userId,
      techDisplayName: artist.displayName,
      techTierBadge: artist.tierBadge,
      photoUrl: photoUrl,
      title: cleanTitle,
      basePriceZar: basePriceZar,
      baseDurationMinutes: baseDurationMinutes,
      city: venue.city,
      venueId: venue.id,
      venueName: venue.name,
      venueType: venue.type,
      styleCategory: styleCategory,
      allowedModifiers: BookingModifier.standardPresets()
          .map(
            (m) => ContractModifier(
              id: m.id,
              name: m.name,
              additionalPriceZar: m.priceZar,
              additionalDurationMinutes: m.durationMinutes,
            ),
          )
          .toList(),
    );
    final record = LookModerationRecord(
      item: look,
      moderationStatus: 'approved',
      seededBy: actorId,
    );
    _looks[look.id] = record;
    recordAuditLog(
      actorId: actorId,
      action: 'look.seed_founding',
      targetId: look.id,
      notes: 'Seeded ${look.title} (R$basePriceZar) for ${artist.displayName}',
    );
    return record;
  }

  /// Computes policy warnings on a look listing (`< R250 Floor`, `> 35% Chair Fee`, `Unverified Venue`).
  List<String> evaluateLookPolicyWarnings(LookModerationRecord record) {
    final warnings = <String>[];
    final item = record.item;
    if (item.basePriceZar < BrandConfig.minBasePriceZar) {
      warnings.add('< R250 Floor');
    }
    final venue = _venues[item.venueId];
    if (venue == null || !venue.isVerified) {
      warnings.add('Unverified Venue');
    } else if (venue.type == CommercialVenueType.partnerSalon &&
        venue.hourlyChairRateCents > 0) {
      final blocks = (item.baseDurationMinutes + 29) ~/ 30;
      final chairFeeCents = ((blocks * venue.hourlyChairRateCents) / 2).round();
      if (!BookingCalculatorService.isChairFeeCompliant(
        item.basePriceZar * 100,
        chairFeeCents,
      )) {
        warnings.add('> 35% Chair Fee');
      }
    }
    return warnings;
  }

  SupportSecurityAlert resolveSecurityAlert({
    required String actorId,
    required String alertId,
  }) {
    _requirePermission(actorId, AbePermissions.disputesResolve);
    final alert = _securityAlerts[alertId];
    if (alert == null) {
      throw StateError('Security alert $alertId not found.');
    }
    final updated = SupportSecurityAlert(
      id: alert.id,
      bookingId: alert.bookingId,
      clientId: alert.clientId,
      techId: alert.techId,
      alertType: alert.alertType,
      message: alert.message,
      createdAtUtc: alert.createdAtUtc,
      isResolved: true,
    );
    _securityAlerts[alertId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: 'security_alert.resolve',
      targetId: alertId,
      notes: 'Resolved ${alert.alertType} for booking ${alert.bookingId}',
    );
    return updated;
  }

  CancellationAbuseRecord toggleUserPromoRestriction({
    required String actorId,
    required String recordId,
    required bool promoRestricted,
  }) {
    if (!_actorHasPermission(actorId, AbePermissions.disputesResolve) &&
        !_actorHasPermission(actorId, AbePermissions.uacManageRoles)) {
      throw StateError('Access denied: disputes.resolve or uac.manage_roles required.');
    }
    final rec = _cancellationAbuseRecords[recordId];
    if (rec == null) {
      throw StateError('Cancellation abuse record $recordId not found.');
    }
    final updated = rec.copyWith(promoRestricted: promoRestricted);
    _cancellationAbuseRecords[recordId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: promoRestricted ? 'abuse.restrict_promo' : 'abuse.unrestrict_promo',
      targetId: rec.userId,
      notes: '${promoRestricted ? 'Restricted' : 'Restored'} promo access for ${rec.displayName}',
    );
    return updated;
  }

  CancellationAbuseRecord resolveNoShowReview({
    required String actorId,
    required String recordId,
    required String outcomeStatus,
  }) {
    _requirePermission(actorId, AbePermissions.disputesResolve);
    final rec = _cancellationAbuseRecords[recordId];
    if (rec == null) {
      throw StateError('No-show record $recordId not found.');
    }
    final updated = rec.copyWith(
      bookingStatus: outcomeStatus,
      notes: 'Admin no-show review resolved as $outcomeStatus',
    );
    _cancellationAbuseRecords[recordId] = updated;
    recordAuditLog(
      actorId: actorId,
      action: 'booking.resolve_no_show',
      targetId: rec.latestBookingId ?? rec.id,
      notes: 'Resolved 15-min no-show cutoff for ${rec.displayName} as $outcomeStatus',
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
        verifiedStudioId: 'venue_cpt_century_03',
        city: 'CPT',
        bio: 'Established Cape Town nail artist onboarding into Glossit.',
        rating: 5.0,
        completedBookingsCount: 0,
        isApproved: false,
      ),
      TechProfile(
        userId: 'tech_cpt_04',
        displayName: 'Kayla Hendricks',
        tierBadge: TechTierBadge.certifiedPro,
        verifiedStudioId: 'venue_cpt_gardens_04',
        city: 'CPT',
        bio: 'Minimalist espresso art and champagne chrome specialist in Gardens.',
        rating: 4.92,
        completedBookingsCount: 31,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_cpt_05',
        displayName: 'Tarryn September',
        tierBadge: TechTierBadge.verified,
        verifiedStudioId: 'venue_cpt_greenpoint_05',
        city: 'CPT',
        bio: 'Tortoiseshell sets and sheer rose rubber base in Green Point.',
        rating: 4.86,
        completedBookingsCount: 22,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_cpt_06',
        displayName: 'Mia Botha',
        tierBadge: TechTierBadge.verified,
        verifiedStudioId: 'venue_cpt_century_03',
        city: 'CPT',
        bio: 'Milky baby boomer ombre and builder gel sets in Century City.',
        rating: 4.84,
        completedBookingsCount: 18,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_cpt_07',
        displayName: 'Zara Davids',
        tierBadge: TechTierBadge.certifiedPro,
        verifiedStudioId: 'venue_cpt_claremont_02',
        city: 'CPT',
        bio: 'Sculpted pearl chrome Gel-X and 24k gold foil accents in Claremont.',
        rating: 4.94,
        completedBookingsCount: 39,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_cpt_08',
        displayName: 'Liyema Nkomo',
        tierBadge: TechTierBadge.rising,
        verifiedStudioId: 'venue_cpt_gardens_04',
        city: 'CPT',
        bio: 'Clean short BIAB and soft blush overlays in Gardens.',
        rating: 4.78,
        completedBookingsCount: 7,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_cpt_09',
        displayName: 'Jade Petersen',
        tierBadge: TechTierBadge.verified,
        verifiedStudioId: 'venue_cpt_seapoint_01',
        city: 'CPT',
        bio: 'Editorial micro French and caramel tortoiseshell sets in Sea Point.',
        rating: 4.88,
        completedBookingsCount: 27,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_cpt_10',
        displayName: 'Robyn Cloete',
        tierBadge: TechTierBadge.rising,
        verifiedStudioId: 'venue_cpt_greenpoint_05',
        city: 'CPT',
        bio: 'Velvet rose gel overlays and pearl soft gel tips in Green Point.',
        rating: 4.8,
        completedBookingsCount: 9,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_03',
        displayName: 'Zinhle Dlamini',
        tierBadge: TechTierBadge.rising,
        verifiedStudioId: 'venue_jhb_melville_03',
        city: 'JHB',
        bio: 'Magnetic velvet cat-eye and nude rubber base in Melville.',
        rating: 4.82,
        completedBookingsCount: 11,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_04',
        displayName: 'Boitumelo Sithole',
        tierBadge: TechTierBadge.certifiedPro,
        verifiedStudioId: 'venue_jhb_parkhurst_04',
        city: 'JHB',
        bio: 'Micro French BIAB and espresso gold leaf Gel-X in Parkhurst.',
        rating: 4.96,
        completedBookingsCount: 45,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_05',
        displayName: 'Naledi Mahlangu',
        tierBadge: TechTierBadge.verified,
        verifiedStudioId: 'venue_jhb_fourways_05',
        city: 'JHB',
        bio: 'Soft blush baby boomer and glazed almond extensions in Fourways.',
        rating: 4.87,
        completedBookingsCount: 25,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_06',
        displayName: 'Dineo Motsepe',
        tierBadge: TechTierBadge.certifiedPro,
        verifiedStudioId: 'venue_jhb_rosebank_01',
        city: 'JHB',
        bio: 'Luxury amber tortoiseshell and Russian cuticle BIAB in Rosebank.',
        rating: 4.93,
        completedBookingsCount: 34,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_07',
        displayName: 'Kgalalelo Mashaba',
        tierBadge: TechTierBadge.verified,
        verifiedStudioId: 'venue_jhb_parkhurst_04',
        city: 'JHB',
        bio: 'Dark chocolate gold foil and milky white French in Parkhurst.',
        rating: 4.85,
        completedBookingsCount: 21,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_08',
        displayName: 'Bianca Ferreira',
        tierBadge: TechTierBadge.rising,
        verifiedStudioId: 'venue_jhb_fourways_05',
        city: 'JHB',
        bio: 'Natural gloss squoval rubber base and pink ombre in Fourways.',
        rating: 4.79,
        completedBookingsCount: 8,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_09',
        displayName: 'Ayanda Zulu',
        tierBadge: TechTierBadge.verified,
        verifiedStudioId: 'venue_jhb_sandton_02',
        city: 'JHB',
        bio: 'Champagne glaze extensions and autumn tortoiseshell in Sandton.',
        rating: 4.89,
        completedBookingsCount: 29,
        isApproved: true,
      ),
      TechProfile(
        userId: 'tech_jhb_10',
        displayName: 'Refilwe Modise',
        tierBadge: TechTierBadge.rising,
        verifiedStudioId: 'venue_jhb_melville_03',
        city: 'JHB',
        bio: 'Blush quartz BIAB and crisp micro French overlays in Melville.',
        rating: 4.81,
        completedBookingsCount: 10,
        isApproved: true,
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
        hourlyChairRateCents: 7000,
        addendumAccepted: true,
        addendumAcceptedAtIso: '2026-12-01T09:00:00.000Z',
        addendumVersion: 'v1.0',
        receptionCheckInReady: true,
        bankDetailsVerified: true,
        latitude: -33.9806,
        longitude: 18.4650,
        operatingHours: 'Mon - Sat 08:30 - 17:30',
        chairCount: 8,
        abeChairAllocation: 3,
      ),
      CommercialVenue(
        id: 'venue_cpt_century_03',
        name: 'Canal Walk Partner Salon, Century City',
        city: 'CPT',
        suburb: 'Century City',
        address: '490 Century Boulevard, Century City, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 6000,
        addendumAccepted: true,
        addendumAcceptedAtIso: '2026-12-03T09:00:00.000Z',
        addendumVersion: 'v1.0',
        receptionCheckInReady: true,
        bankDetailsVerified: true,
        latitude: -33.8934,
        longitude: 18.5117,
        operatingHours: 'Mon - Sun 09:00 - 18:00',
        chairCount: 10,
        abeChairAllocation: 4,
      ),
      CommercialVenue(
        id: 'venue_cpt_gardens_04',
        name: 'Kloof Botanica Nail Bar, Gardens',
        city: 'CPT',
        suburb: 'Gardens',
        address: '72 Kloof Street, Gardens, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 7000,
        addendumAccepted: true,
        addendumAcceptedAtIso: '2026-12-04T09:00:00.000Z',
        addendumVersion: 'v1.0',
        receptionCheckInReady: true,
        bankDetailsVerified: true,
        latitude: -33.9316,
        longitude: 18.4112,
        operatingHours: 'Tue - Sat 09:00 - 18:00',
        chairCount: 7,
        abeChairAllocation: 3,
      ),
      CommercialVenue(
        id: 'venue_cpt_greenpoint_05',
        name: 'Somerset Silk Studio, Green Point',
        city: 'CPT',
        suburb: 'Green Point',
        address: '108 Somerset Road, Green Point, Cape Town',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
        latitude: -33.9097,
        longitude: 18.4095,
        operatingHours: 'Tue - Sat 09:00 - 17:30',
        chairCount: 5,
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
      CommercialVenue(
        id: 'venue_jhb_melville_03',
        name: '7th Street Beauty Collective, Melville',
        city: 'JHB',
        suburb: 'Melville',
        address: '31 7th Street, Melville, Johannesburg',
        type: CommercialVenueType.partnerSalon,
        isVerified: false,
        hourlyChairRateCents: 8000,
        addendumAccepted: false,
        receptionCheckInReady: false,
        bankDetailsVerified: false,
        latitude: -26.1763,
        longitude: 28.0063,
        operatingHours: 'Tue - Thu 09:00 - 16:00',
        chairCount: 6,
        abeChairAllocation: 2,
      ),
      CommercialVenue(
        id: 'venue_jhb_parkhurst_04',
        name: '4th Avenue Gloss Lounge, Parkhurst',
        city: 'JHB',
        suburb: 'Parkhurst',
        address: '38 4th Avenue, Parkhurst, Johannesburg',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 7000,
        addendumAccepted: true,
        addendumAcceptedAtIso: '2026-12-05T09:00:00.000Z',
        addendumVersion: 'v1.0',
        receptionCheckInReady: true,
        bankDetailsVerified: true,
        latitude: -26.1404,
        longitude: 28.0169,
        operatingHours: 'Tue - Sat 09:00 - 17:30',
        chairCount: 8,
        abeChairAllocation: 3,
      ),
      CommercialVenue(
        id: 'venue_jhb_fourways_05',
        name: 'Pineslopes Beauty Collective, Fourways',
        city: 'JHB',
        suburb: 'Fourways',
        address: '14 Witkoppen Road, Fourways, Johannesburg',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 6000,
        addendumAccepted: true,
        addendumAcceptedAtIso: '2026-12-06T09:00:00.000Z',
        addendumVersion: 'v1.0',
        receptionCheckInReady: true,
        bankDetailsVerified: true,
        latitude: -26.0175,
        longitude: 28.0085,
        operatingHours: 'Mon - Sat 08:30 - 17:30',
        chairCount: 9,
        abeChairAllocation: 4,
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

  static List<TechOnboardingApplicationRecord> _buildDefaultDemoTechApplications() {
    return <TechOnboardingApplicationRecord>[
      TechOnboardingApplicationRecord(
        id: 'app_tech_cpt_01',
        fullName: 'Mikayla Petersen',
        instagramHandle: '@mikaylanails.cpt',
        email: 'mikayla@glossit.co.za',
        phone: '+27 82 555 0144',
        city: 'CPT',
        venueType: 'verified_studio',
        venueName: 'Atelier Rose Studio, Sea Point',
        venueAddress: '142 Regent Road, Sea Point, Cape Town',
        specialty: 'Structured BIAB & Micro French',
        basePriceRangeZar: 'R350 - R520',
        createdAtIso: '2026-12-09T09:30:00.000Z',
      ),
    ];
  }

  static List<SalonPartnerApplicationRecord>
      _buildDefaultDemoSalonApplications() {
    return <SalonPartnerApplicationRecord>[
      SalonPartnerApplicationRecord(
        id: 'app_salon_cpt_01',
        salonName: 'Kloof Botanica Nail Bar',
        ownerName: 'Candice Louw',
        email: 'candice@kloofbotanica.co.za',
        phone: '+27 21 555 0198',
        city: 'CPT',
        suburb: 'Gardens',
        streetAddress: '74 Kloof Street, Gardens, Cape Town',
        availableChairs: 3,
        quietDaysWindow: 'Mon - Wed 09:00 - 15:00',
        suggestedChairFeeZar: 80,
        createdAtIso: '2026-12-09T11:00:00.000Z',
      ),
    ];
  }

  static List<LookModerationRecord> _buildDefaultDemoLooks() {
    return <LookModerationRecord>[
      LookModerationRecord(
        item: VisualContractItem(
          id: 'vc_cpt_biab_french',
          techId: 'tech_cpt_01',
          techDisplayName: 'Nadia Jacobs',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl:
              'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/demo%2Fnadia_biab_french.jpg?alt=media',
          title: 'Almond Sheer BIAB & Micro French',
          basePriceZar: 450,
          baseDurationMinutes: 90,
          city: 'CPT',
          venueId: 'venue_cpt_seapoint_01',
          venueName: 'Atelier Rose Studio, Sea Point',
          venueType: CommercialVenueType.verifiedStudio,
          styleCategory: 'BIAB & Structured Gel',
        ),
        moderationStatus: 'approved',
      ),
      LookModerationRecord(
        item: VisualContractItem(
          id: 'vc_jhb_glazed_gelx',
          techId: 'tech_jhb_01',
          techDisplayName: 'Lerato Khumalo',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl:
              'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/demo%2Flerato_glazed_gelx.jpg?alt=media',
          title: 'Rose Quartz Glazed Gel-X',
          basePriceZar: 520,
          baseDurationMinutes: 105,
          city: 'JHB',
          venueId: 'venue_jhb_rosebank_01',
          venueName: 'House of Alabaster, Rosebank',
          venueType: CommercialVenueType.verifiedStudio,
          styleCategory: 'Gel-X & Extensions',
        ),
        moderationStatus: 'approved',
      ),
    ];
  }

  static List<PayoutBatchSummary> _buildDefaultDemoPayoutBatches() {
    return <PayoutBatchSummary>[
      PayoutBatchSummary(
        id: 'batch_2026_12_10',
        scheduledDateIso: '2026-12-10T08:00:00+02:00',
        status: 'partial_failure',
        peachBatchReference: 'PEACH-EFT-20261210-01',
        techCount: 8,
        salonCount: 2,
        totalAmountCents: 685000,
        failedBeneficiaries: <PayoutBatchFailedBeneficiary>[
          PayoutBatchFailedBeneficiary(
            beneficiaryId: 'tech_cpt_03',
            name: 'Chloe van der Merwe',
            reason:
                'BANV mismatch: Capitec Live Better / GoTyme SME account (53*) requires personal transactional EFT account.',
          ),
        ],
      ),
    ];
  }

  static List<SupportSecurityAlert> _buildDefaultDemoSecurityAlerts() {
    return <SupportSecurityAlert>[
      SupportSecurityAlert(
        id: 'alert_pin_01',
        bookingId: 'bk_demo_lock_88',
        clientId: 'client_thabo',
        techId: 'tech_cpt_02',
        alertType: 'pin_lockout',
        message:
            '5 consecutive failed 4-digit PIN attempts triggered a 15-minute start lock.',
        createdAtUtc: DateTime.utc(2026, 12, 10, 13, 45),
      ),
    ];
  }

  static List<CancellationAbuseRecord> _buildDefaultDemoAbuseRecords() {
    return <CancellationAbuseRecord>[
      CancellationAbuseRecord(
        id: 'abuse_noshow_01',
        userId: 'client_sipho',
        displayName: 'Sipho N.',
        role: 'client',
        city: 'JHB',
        cancellationStrikesLast90Days: 2,
        noShowStrikesLast90Days: 1,
        latestBookingId: 'bk_noshow_404',
        bookingStatus: 'no_show_review',
        scheduledAtIso: '2026-12-10T10:00:00.000Z',
        notes: 'Self-service refund blocked past 15-minute no-show cutoff.',
      ),
    ];
  }
}
