import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/firebase_backend_service.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../disputes/domain/models/dispute_and_audit_models.dart';
import '../../../disputes/domain/services/dispute_resolution_service.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../../wallet/domain/models/wallet_ledger_models.dart';
import '../../domain/services/admin_command_service.dart';

/// Rio & Aqeelah's Founder Admin Console:
/// 1. Overview: Telemetry, Global Demo Mode switch, and SARS CSV export
/// 2. Artists: Add, edit, approve, suspend, tier fast-track, and location move queue
/// 3. Studios & Salons: Add, edit, and verify CPT/JHB commercial venues
/// 4. Vouchers: Single-use-per-account promo code manager (no stacking)
/// 5. Disputes: 3-photo dispute resolution queue
/// 6. Team & Access: Dynamic UAC matrix, staff directory, and immutable audit log
class MasterAdminCommandCentreScreen extends StatefulWidget {
  const MasterAdminCommandCentreScreen({
    super.key,
    required this.actorId,
    required this.adminService,
    this.actorUacGroup,
    this.disputeService,
    this.onBack,
    this.onOpenDisputeQueue,
    this.onToggleGlobalDemoMode,
    this.onSaveArtist,
    this.onUpdateArtistSuspension,
    this.onResolveLocationMove,
    this.onSaveVenue,
    this.onSaveCoupon,
    this.onSetCouponActive,
    this.onResolveDispute,
    this.onAuditLog,
    this.appBarActions,
  });

  final String actorId;
  final AdminCommandService adminService;
  final String? actorUacGroup;
  final DisputeResolutionService? disputeService;
  final VoidCallback? onBack;
  final VoidCallback? onOpenDisputeQueue;
  final Future<FirebaseWriteResult> Function(bool enabled)?
      onToggleGlobalDemoMode;
  final Future<FirebaseWriteResult> Function(TechProfile artist)? onSaveArtist;
  final Future<FirebaseWriteResult> Function({
    required String userId,
    required bool isSuspended,
  })? onUpdateArtistSuspension;
  final Future<FirebaseWriteResult> Function(LocationMoveRequest resolved)?
      onResolveLocationMove;
  final Future<FirebaseWriteResult> Function(CommercialVenue venue)?
      onSaveVenue;
  final Future<FirebaseWriteResult> Function(PromoCouponRecord coupon)?
      onSaveCoupon;
  final Future<FirebaseWriteResult> Function({
    required String voucherId,
    required bool isActive,
  })? onSetCouponActive;
  final Future<FirebaseWriteResult> Function({
    required DisputeTicket ticket,
    required String bookingStatus,
  })? onResolveDispute;
  final Future<void> Function(StaffAuditLog log)? onAuditLog;
  final List<Widget>? appBarActions;

  @override
  State<MasterAdminCommandCentreScreen> createState() =>
      _MasterAdminCommandCentreScreenState();
}

class _MasterAdminCommandCentreScreenState
    extends State<MasterAdminCommandCentreScreen> {
  // 0: Overview, 1: Artists, 2: Venues, 3: Vouchers, 4: Disputes, 5: Team & Access
  late int _selectedSection;
  String? _statusBanner;
  bool _isErrorBanner = false;
  String? _exportedCsvPreview;
  String _selectedGroupId = AbeUacGroupId.supportAgent.code;
  String _artistFilter = 'all';
  String _venueFilter = 'all';
  VoucherDiscountType _couponDiscountType = VoucherDiscountType.fixedZar;
  late final DisputeResolutionService _fallbackDisputeService;
  int _lastAuditCount = 0;

  final TextEditingController _customGroupNameController =
      TextEditingController();
  final TextEditingController _inviteNameController = TextEditingController();
  final TextEditingController _inviteEmailController = TextEditingController();
  final TextEditingController _couponCodeController = TextEditingController();
  final TextEditingController _couponValueController =
      TextEditingController(text: '100');
  final TextEditingController _couponMinSpendController =
      TextEditingController(text: '200');
  final TextEditingController _couponMaxRedemptionsController =
      TextEditingController(text: '250');

  @override
  void initState() {
    super.initState();
    _fallbackDisputeService = DisputeResolutionService(
      uacMatrix: widget.adminService.uacMatrix,
      walletService: widget.adminService.walletService,
      adminCommandService: widget.adminService,
    );
    _lastAuditCount = widget.adminService.auditLogs.length;
    _selectedSection = _initialSectionForActor();
  }

  int _initialSectionForActor() {
    if (_can(AbePermissions.ledgerExport) ||
        _can(AbePermissions.uacManageRoles) ||
        _can(AbePermissions.techsApprove)) {
      return 0;
    }
    if (_can(AbePermissions.techsAwardPro)) return 1;
    if (_can(AbePermissions.vouchersManage)) return 3;
    if (_can(AbePermissions.disputesView) ||
        _can(AbePermissions.disputesResolve)) {
      return 4;
    }
    return 0;
  }

  @override
  void dispose() {
    _customGroupNameController.dispose();
    _inviteNameController.dispose();
    _inviteEmailController.dispose();
    _couponCodeController.dispose();
    _couponValueController.dispose();
    _couponMinSpendController.dispose();
    _couponMaxRedemptionsController.dispose();
    super.dispose();
  }

  bool _can(String permissionKey) =>
      widget.adminService.hasActivePermission(widget.actorId, permissionKey);

  bool get _hasAnyConsoleAccess {
    if (!widget.adminService.isStaffMember(widget.actorId)) return false;
    const allowed = <String>[
      AbePermissions.techsApprove,
      AbePermissions.techsAwardPro,
      AbePermissions.disputesView,
      AbePermissions.disputesResolve,
      AbePermissions.vouchersManage,
      AbePermissions.uacManageRoles,
      AbePermissions.ledgerExport,
    ];
    return allowed.any(_can);
  }

  String get _resolvedActorUacGroup {
    if (widget.actorUacGroup != null && widget.actorUacGroup!.isNotEmpty) {
      return widget.actorUacGroup!;
    }
    for (final m in widget.adminService.staffMembers) {
      if (m.userId == widget.actorId) return m.uacGroupId;
    }
    return AbeUacGroupId.superAdmin.code;
  }

  DisputeResolutionService get _disputeService =>
      widget.disputeService ?? _fallbackDisputeService;

  void _setFeedback(String message, {bool isError = false}) {
    if (!mounted) return;
    setState(() {
      _statusBanner = message;
      _isErrorBanner = isError;
    });
  }

  void _notifyLatestAuditLog() {
    final logs = widget.adminService.auditLogs;
    if (logs.length > _lastAuditCount) {
      _lastAuditCount = logs.length;
      widget.onAuditLog?.call(logs.last);
    }
  }

  Future<void> _syncFirestoreWrite({
    required Future<FirebaseWriteResult> Function()? persist,
    required String successMessage,
    VoidCallback? onFailureRollback,
  }) async {
    _notifyLatestAuditLog();
    if (persist == null) {
      _setFeedback(successMessage);
      return;
    }
    final result = await persist();
    if (!mounted) return;
    if (result.success) {
      _setFeedback(successMessage);
    } else {
      if (onFailureRollback != null) {
        setState(onFailureRollback);
      }
      _setFeedback(
        result.errorMessage ?? 'Could not save changes to Cloud Firestore.',
        isError: true,
      );
    }
  }

  Future<void> _handleToggleGlobalDemo(bool next) async {
    final prev = widget.adminService.globalDemoModeEnabled;
    try {
      widget.adminService.setGlobalDemoMode(
        actorId: widget.actorId,
        enabled: next,
      );
      setState(() {});
      await _syncFirestoreWrite(
        persist: widget.onToggleGlobalDemoMode != null
            ? () => widget.onToggleGlobalDemoMode!(next)
            : null,
        successMessage: next
            ? 'Global Demo Mode enabled: demo CPT & JHB data shows when live collections are empty.'
            : 'Global Demo Mode disabled: showing live CPT & JHB Firestore data only.',
        onFailureRollback: () {
          widget.adminService.setGlobalDemoMode(
            actorId: widget.actorId,
            enabled: prev,
          );
        },
      );
    } catch (_) {
      _setFeedback(
        'Access denied: uac.manage_roles or techs.approve permission required.',
        isError: true,
      );
    }
  }

  void _handleExportCsv() {
    try {
      final csv =
          widget.adminService.exportSarsLedgerCsv(actorId: widget.actorId);
      _notifyLatestAuditLog();
      setState(() {
        _exportedCsvPreview = csv;
        _statusBanner = 'SARS / Accountant CSV ledger generated.';
        _isErrorBanner = false;
      });
    } catch (_) {
      _setFeedback(
        'Export blocked: lacks ledger.export permission.',
        isError: true,
      );
    }
  }

  void _handleCreateCustomGroup() {
    final name = InputSanitiser.sanitiseText(
      _customGroupNameController.text,
      maxLength: 80,
    );
    if (name.isEmpty) {
      _setFeedback('Enter a name for the custom UAC group.', isError: true);
      return;
    }
    final groupId = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    try {
      final created = widget.adminService.createCustomUacGroup(
        actorId: widget.actorId,
        groupId: groupId,
        displayName: name,
        permissions: const <String>[AbePermissions.disputesView],
      );
      _notifyLatestAuditLog();
      _customGroupNameController.clear();
      setState(() {
        _selectedGroupId = created.groupId;
      });
      _setFeedback('Created custom UAC group "${created.displayName}".');
    } catch (_) {
      _setFeedback('Could not create custom UAC group.', isError: true);
    }
  }

  void _handleInviteStaff() {
    final name = InputSanitiser.sanitiseText(
      _inviteNameController.text,
      maxLength: 80,
    );
    final email = InputSanitiser.sanitiseText(
      _inviteEmailController.text,
      maxLength: 160,
    );
    if (name.isEmpty || email.isEmpty) {
      _setFeedback('Enter staff name and email address.', isError: true);
      return;
    }
    try {
      final slug = name
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final userId =
          'staff_${slug.isEmpty ? 'member' : slug}_${DateTime.now().millisecondsSinceEpoch}';
      final invited = widget.adminService.inviteStaffMember(
        actorId: widget.actorId,
        userId: userId,
        displayName: name,
        email: email,
        uacGroupId: _selectedGroupId,
        city: 'CPT',
      );
      _notifyLatestAuditLog();
      _inviteNameController.clear();
      _inviteEmailController.clear();
      _setFeedback('Invited ${invited.displayName} into $_selectedGroupId.');
    } catch (_) {
      _setFeedback('Could not invite staff member.', isError: true);
    }
  }

  Future<void> _handleCreateCoupon() async {
    final rawCode = _couponCodeController.text.trim();
    final value = int.tryParse(_couponValueController.text.trim()) ?? 0;
    final minSpend = int.tryParse(_couponMinSpendController.text.trim()) ?? 0;
    final maxRedemptions =
        int.tryParse(_couponMaxRedemptionsController.text.trim()) ?? 0;
    if (rawCode.isEmpty || value <= 0 || maxRedemptions <= 0 || minSpend < 0) {
      _setFeedback(
        'Enter a valid promo code, positive discount, non-negative minimum spend, and max redemptions.',
        isError: true,
      );
      return;
    }
    if (_couponDiscountType == VoucherDiscountType.percentage && value > 100) {
      _setFeedback(
        'Percentage discount cannot exceed 100%.',
        isError: true,
      );
      return;
    }
    try {
      final created = widget.adminService.createSingleUsePromo(
        actorId: widget.actorId,
        id: 'vch_${DateTime.now().millisecondsSinceEpoch}',
        code: rawCode,
        discountType: _couponDiscountType,
        discountValue: value,
        minSpendZar: minSpend,
        maxRedemptions: maxRedemptions,
        issuedForReason: 'admin_campaign',
      );
      _couponCodeController.clear();
      setState(() {});
      final label = created.discountType == VoucherDiscountType.fixedZar
          ? 'R${created.discountValue}'
          : '${created.discountValue}%';
      await _syncFirestoreWrite(
        persist: widget.onSaveCoupon != null
            ? () => widget.onSaveCoupon!(created)
            : null,
        successMessage:
            'Created single-use promo code ${created.code} ($label off, min R${created.minSpendZar}).',
      );
    } catch (e) {
      _setFeedback(
        'Could not create promo code: ${e.toString()}',
        isError: true,
      );
    }
  }

  Future<void> _openArtistDialog({TechProfile? existing}) async {
    final isNew = existing == null;
    final profile = await showDialog<TechProfile>(
      context: context,
      builder: (_) => _ArtistEditorDialog(
        existing: existing,
        venues: widget.adminService.venues,
      ),
    );
    if (profile == null || !mounted) return;
    try {
      final saved = widget.adminService.upsertArtist(
        actorId: widget.actorId,
        artist: profile,
      );
      setState(() {});
      await _syncFirestoreWrite(
        persist: widget.onSaveArtist != null
            ? () => widget.onSaveArtist!(saved)
            : null,
        successMessage:
            '${isNew ? 'Added' : 'Updated'} artist ${saved.displayName}.',
      );
    } catch (e) {
      _setFeedback('Could not save artist: ${e.toString()}', isError: true);
    }
  }

  Future<void> _openTierOverrideDialog(TechProfile artist) async {
    final result = await showDialog<({TechTierBadge tier, String reason})>(
      context: context,
      builder: (_) => _TierOverrideDialog(artist: artist),
    );
    if (result == null || !mounted) return;
    try {
      final updated = widget.adminService.applyTierOverride(
        actorId: widget.actorId,
        techId: artist.userId,
        newTier: result.tier,
        reason: result.reason,
      );
      setState(() {});
      await _syncFirestoreWrite(
        persist: widget.onSaveArtist != null
            ? () => widget.onSaveArtist!(updated)
            : null,
        successMessage:
            'Fast-tracked ${updated.displayName} to ${result.tier.label}.',
      );
    } catch (e) {
      _setFeedback(
        'Could not apply tier override: ${e.toString()}',
        isError: true,
      );
    }
  }

  Future<void> _openVenueDialog({CommercialVenue? existing}) async {
    final isNew = existing == null;
    final venue = await showDialog<CommercialVenue>(
      context: context,
      builder: (_) => _VenueEditorDialog(existing: existing),
    );
    if (venue == null || !mounted) return;
    try {
      final saved = widget.adminService.upsertVenue(
        actorId: widget.actorId,
        venue: venue,
      );
      setState(() {});
      await _syncFirestoreWrite(
        persist: widget.onSaveVenue != null
            ? () => widget.onSaveVenue!(saved)
            : null,
        successMessage:
            '${isNew ? 'Added' : 'Updated'} venue ${saved.name}.',
      );
    } catch (e) {
      _setFeedback('Could not save venue: ${e.toString()}', isError: true);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final hasAccess = _hasAnyConsoleAccess;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.onBack != null
            ? IconButton(
                key: const Key('admin_centre_back_button'),
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Founder Admin Console'),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: !hasAccess
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Container(
                    padding: const EdgeInsets.all(16),
                    decoration: BoxDecoration(
                      color: BrandConfig.errorSoft,
                      borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                      border: Border.all(color: BrandConfig.errorTerracotta),
                    ),
                    child: Text(
                      'Access denied: active administrator privileges are required.',
                      key: const Key('admin_access_denied_text'),
                      style: textTheme.titleMedium?.copyWith(
                        color: BrandConfig.espresso,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              )
            : Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Padding(
                    padding: const EdgeInsets.fromLTRB(20, 10, 20, 8),
                    child: _buildSectionTabs(),
                  ),
                  if (_statusBanner != null)
                    Padding(
                      padding: const EdgeInsets.fromLTRB(20, 4, 20, 8),
                      child: Semantics(
                        liveRegion: true,
                        child: Container(
                          key: const Key('admin_status_banner'),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: _isErrorBanner
                                ? BrandConfig.errorSoft
                                : BrandConfig.sageSoft,
                            borderRadius:
                                BorderRadius.circular(BrandConfig.inputRadius),
                            border: Border.all(
                              color: _isErrorBanner
                                  ? BrandConfig.errorTerracotta
                                  : BrandConfig.sageSuccess,
                            ),
                          ),
                          child: Text(
                            _statusBanner!,
                            style: textTheme.bodySmall?.copyWith(
                              color: BrandConfig.espresso,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
                      children: <Widget>[
                        if (_selectedSection == 0)
                          _buildTelemetrySection(textTheme)
                        else if (_selectedSection == 1)
                          _buildArtistsSection(textTheme)
                        else if (_selectedSection == 2)
                          _buildVenuesSection(textTheme)
                        else if (_selectedSection == 3)
                          _buildVouchersSection(textTheme)
                        else if (_selectedSection == 4)
                          _buildDisputesSection(textTheme)
                        else
                          _buildUacSection(textTheme),
                      ],
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  Widget _buildSectionTabs() {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: <Widget>[
        ChoiceChip(
          key: const Key('admin_tab_telemetry'),
          label: const Text('Overview'),
          selected: _selectedSection == 0,
          onSelected: (_) => setState(() => _selectedSection = 0),
        ),
        ChoiceChip(
          key: const Key('admin_tab_artists'),
          label: const Text('Artists'),
          selected: _selectedSection == 1,
          onSelected: (_) => setState(() => _selectedSection = 1),
        ),
        ChoiceChip(
          key: const Key('admin_tab_venues'),
          label: const Text('Studios & Salons'),
          selected: _selectedSection == 2,
          onSelected: (_) => setState(() => _selectedSection = 2),
        ),
        ChoiceChip(
          key: const Key('admin_tab_vouchers'),
          label: const Text('Vouchers'),
          selected: _selectedSection == 3,
          onSelected: (_) => setState(() => _selectedSection = 3),
        ),
        ChoiceChip(
          key: const Key('admin_tab_disputes'),
          label: const Text('Disputes'),
          selected: _selectedSection == 4,
          onSelected: (_) => setState(() => _selectedSection = 4),
        ),
        ChoiceChip(
          key: const Key('admin_tab_uac'),
          label: const Text('Team & Access'),
          selected: _selectedSection == 5,
          onSelected: (_) => setState(() => _selectedSection = 5),
        ),
      ],
    );
  }

  Widget _buildTelemetrySection(TextTheme textTheme) {
    final telemetry = widget.adminService.buildTelemetrySnapshot();
    final canToggleDemo =
        _can(AbePermissions.uacManageRoles) || _can(AbePermissions.techsApprove);
    final canExport = _can(AbePermissions.ledgerExport);
    final demoEnabled = widget.adminService.globalDemoModeEnabled;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Financial & City Telemetry', style: textTheme.headlineMedium),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _MetricCard(
                label: 'Total Float Held',
                value: 'R${telemetry.totalFloatZar.toStringAsFixed(2)}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                label: 'Total GMV',
                value: 'R${telemetry.totalGmvZar.toStringAsFixed(2)}',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: <Widget>[
            Expanded(
              child: _MetricCard(
                label: '15% Platform Revenue',
                value: 'R${telemetry.platformRevenueZar.toStringAsFixed(2)}',
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _MetricCard(
                label: 'Chair Turnover Rate',
                value: '${telemetry.chairTurnoverRate.toStringAsFixed(1)} / day',
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        _MetricCard(
          label: 'CPT vs. JHB Bookings',
          value:
              'Cape Town: ${telemetry.cptBookingsCount} • Johannesburg: ${telemetry.jhbBookingsCount}',
        ),
        const SizedBox(height: 16),
        Container(
          decoration: BoxDecoration(
            color: BrandConfig.surfaceCard,
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
            border: Border.all(color: BrandConfig.borderWarm),
            boxShadow: BrandConfig.softCardShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Material(
            type: MaterialType.transparency,
            child: SwitchListTile.adaptive(
              key: const Key('admin_global_demo_switch'),
              activeTrackColor: BrandConfig.roseDark,
              title: Text(
                'Global Demo Mode',
                style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                demoEnabled
                    ? 'On: demo CPT & JHB artists, venues, vouchers, and disputes fill empty live collections.'
                    : 'Off: live CPT & JHB Firestore data only (demo seed data hidden).',
                style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
              ),
              value: demoEnabled,
              onChanged: canToggleDemo ? _handleToggleGlobalDemo : null,
            ),
          ),
        ),
        const SizedBox(height: 16),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            key: const Key('admin_export_csv_button'),
            onPressed: canExport ? _handleExportCsv : null,
            icon: const Icon(Icons.download_outlined),
            label: const Text('Export SARS / Accountant CSV Ledger'),
          ),
        ),
        if (_exportedCsvPreview != null) ...<Widget>[
          const SizedBox(height: 12),
          Container(
            key: const Key('admin_csv_preview_box'),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BrandConfig.surfaceCard,
              borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
              border: Border.all(color: BrandConfig.borderWarm),
            ),
            child: Text(
              _exportedCsvPreview!,
              style: textTheme.bodySmall,
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildArtistsSection(TextTheme textTheme) {
    final canApprove = _can(AbePermissions.techsApprove);
    final canAwardPro = _can(AbePermissions.techsAwardPro);
    if (!canApprove && !canAwardPro) {
      return _buildPermissionNotice(
        textTheme,
        'Requires techs.approve or techs.award_pro permission.',
      );
    }

    final venueNames = <String, String>{
      for (final v in widget.adminService.venues) v.id: v.name,
    };
    final allArtists = widget.adminService.artists;
    final filtered = allArtists.where((a) {
      switch (_artistFilter) {
        case 'approved':
          return a.isApproved && !a.isSuspended;
        case 'pending':
          return !a.isApproved && !a.isSuspended;
        case 'suspended':
          return a.isSuspended;
        default:
          return true;
      }
    }).toList();
    final moveRequests = widget.adminService.locationMoveRequests;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: <Widget>[
            Text('Nail Artists (${allArtists.length})',
                style: textTheme.headlineMedium),
            if (canApprove)
              ElevatedButton.icon(
                key: const Key('admin_add_artist_button'),
                onPressed: () => _openArtistDialog(),
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('Add Artist'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final entry in const <(String, String)>[
              ('all', 'All'),
              ('approved', 'Approved'),
              ('pending', 'Pending'),
              ('suspended', 'Suspended'),
            ])
              ChoiceChip(
                key: Key('admin_artist_filter_${entry.$1}'),
                label: Text(entry.$2),
                selected: _artistFilter == entry.$1,
                onSelected: (_) => setState(() => _artistFilter = entry.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _buildEmptyCard(
            textTheme,
            'No nail artists match this filter right now.',
          )
        else
          for (final artist in filtered) ...<Widget>[
            _buildArtistCard(
              textTheme: textTheme,
              artist: artist,
              studioName:
                  venueNames[artist.verifiedStudioId] ?? artist.verifiedStudioId,
              canApprove: canApprove,
              canAwardPro: canAwardPro,
            ),
            const SizedBox(height: 10),
          ],
        const SizedBox(height: 18),
        Text('Location Move Requests (${moveRequests.length})',
            style: textTheme.headlineMedium),
        const SizedBox(height: 10),
        if (moveRequests.isEmpty)
          _buildEmptyCard(
            textTheme,
            'No artist location move requests in the queue.',
          )
        else
          for (final req in moveRequests) ...<Widget>[
            Container(
              key: Key('admin_move_card_${req.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
                boxShadow: BrandConfig.softCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${req.techName} (${req.city})',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _StatusPill(
                        label: req.status.toUpperCase(),
                        background: req.status == 'approved'
                            ? BrandConfig.sageSoft
                            : (req.status == 'declined'
                                ? BrandConfig.errorSoft
                                : BrandConfig.blushSoft),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Move from ${req.fromVenueName} to ${req.toVenueName}',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                    ),
                  ),
                  if (req.reason != null && req.reason!.isNotEmpty) ...<Widget>[
                    const SizedBox(height: 4),
                    Text(req.reason!, style: textTheme.bodySmall),
                  ],
                  if (req.status == 'pending' && canApprove) ...<Widget>[
                    const SizedBox(height: 10),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: OutlinedButton(
                            key: Key('admin_move_decline_${req.id}'),
                            onPressed: () =>
                                _handleResolveMove(req, approved: false),
                            child: const Text('Decline'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: ElevatedButton(
                            key: Key('admin_move_approve_${req.id}'),
                            onPressed: () =>
                                _handleResolveMove(req, approved: true),
                            child: const Text('Approve'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ],
      ],
    );
  }

  Widget _buildArtistCard({
    required TextTheme textTheme,
    required TechProfile artist,
    required String studioName,
    required bool canApprove,
    required bool canAwardPro,
  }) {
    final statusLabel = artist.isSuspended
        ? 'Suspended'
        : (artist.isApproved ? 'Approved' : 'Pending');
    final statusBg = artist.isSuspended
        ? BrandConfig.errorSoft
        : (artist.isApproved ? BrandConfig.sageSoft : BrandConfig.blushSoft);

    return Container(
      key: Key('admin_artist_card_${artist.userId}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(
          color: artist.isSuspended
              ? BrandConfig.errorTerracotta
              : BrandConfig.borderWarm,
        ),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      '${artist.displayName} • ${artist.city}',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${artist.tierBadge.label} • $studioName',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              _StatusPill(label: statusLabel, background: statusBg),
            ],
          ),
          if (artist.bio.isNotEmpty) ...<Widget>[
            const SizedBox(height: 6),
            Text(artist.bio, style: textTheme.bodySmall),
          ],
          if (artist.adminTierOverride != null) ...<Widget>[
            const SizedBox(height: 6),
            Text(
              'Tier override: ${artist.adminTierOverride!.label} (${artist.adminTierOverrideReason ?? 'Admin vetted'})',
              style: textTheme.bodySmall?.copyWith(
                color: BrandConfig.roseDark,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              if (canApprove)
                OutlinedButton(
                  key: Key('admin_edit_artist_${artist.userId}'),
                  onPressed: () => _openArtistDialog(existing: artist),
                  child: const Text('Edit'),
                ),
              if (canApprove && !artist.isApproved && !artist.isSuspended)
                ElevatedButton(
                  key: Key('admin_approve_artist_${artist.userId}'),
                  onPressed: () async {
                    final prev = artist;
                    try {
                      final updated = widget.adminService.setArtistApproved(
                        actorId: widget.actorId,
                        techId: artist.userId,
                        isApproved: true,
                      );
                      setState(() {});
                      await _syncFirestoreWrite(
                        persist: widget.onSaveArtist != null
                            ? () => widget.onSaveArtist!(updated)
                            : null,
                        successMessage: 'Approved ${updated.displayName}.',
                        onFailureRollback: () {
                          widget.adminService.upsertArtist(
                            actorId: widget.actorId,
                            artist: prev,
                          );
                        },
                      );
                    } catch (_) {
                      _setFeedback('Could not approve artist.', isError: true);
                    }
                  },
                  child: const Text('Approve'),
                ),
              if (canApprove)
                OutlinedButton(
                  key: Key('admin_suspend_artist_${artist.userId}'),
                  onPressed: () async {
                    final nextSuspended = !artist.isSuspended;
                    try {
                      final updated = widget.adminService.setArtistSuspended(
                        actorId: widget.actorId,
                        techId: artist.userId,
                        isSuspended: nextSuspended,
                      );
                      setState(() {});
                      await _syncFirestoreWrite(
                        persist: widget.onUpdateArtistSuspension != null
                            ? () => widget.onUpdateArtistSuspension!(
                                  userId: updated.userId,
                                  isSuspended: nextSuspended,
                                )
                            : null,
                        successMessage: nextSuspended
                            ? 'Suspended ${updated.displayName}.'
                            : 'Reactivated ${updated.displayName}.',
                        onFailureRollback: () {
                          widget.adminService.setArtistSuspended(
                            actorId: widget.actorId,
                            techId: artist.userId,
                            isSuspended: !nextSuspended,
                          );
                        },
                      );
                    } catch (_) {
                      _setFeedback(
                        'Could not update artist suspension status.',
                        isError: true,
                      );
                    }
                  },
                  child: Text(artist.isSuspended ? 'Reactivate' : 'Suspend'),
                ),
              if (canAwardPro)
                OutlinedButton(
                  key: Key('admin_tier_override_${artist.userId}'),
                  onPressed: () => _openTierOverrideDialog(artist),
                  child: const Text('Tier Override'),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Future<void> _handleResolveMove(
    LocationMoveRequest req, {
    required bool approved,
  }) async {
    try {
      final resolved = widget.adminService.resolveLocationMoveRequest(
        actorId: widget.actorId,
        requestId: req.id,
        approved: approved,
      );
      setState(() {});
      await _syncFirestoreWrite(
        persist: widget.onResolveLocationMove != null
            ? () => widget.onResolveLocationMove!(resolved)
            : null,
        successMessage:
            '${approved ? 'Approved' : 'Declined'} location move to ${req.toVenueName} for ${req.techName}.',
      );
    } catch (e) {
      _setFeedback(
        'Could not process location move: ${e.toString()}',
        isError: true,
      );
    }
  }

  Widget _buildVenuesSection(TextTheme textTheme) {
    final canApprove = _can(AbePermissions.techsApprove);
    if (!canApprove) {
      return _buildPermissionNotice(
        textTheme,
        'Requires techs.approve permission to manage studios and partner salons.',
      );
    }

    final venues = widget.adminService.venues;
    final filtered = venues.where((v) {
      if (_venueFilter == 'verified') return v.isVerified;
      if (_venueFilter == 'pending') return !v.isVerified;
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: <Widget>[
            Text('Studios & Partner Salons (${venues.length})',
                style: textTheme.headlineMedium),
            ElevatedButton.icon(
              key: const Key('admin_add_venue_button'),
              onPressed: () => _openVenueDialog(),
              icon: const Icon(Icons.add_business_outlined, size: 18),
              label: const Text('Add Venue'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final entry in const <(String, String)>[
              ('all', 'All'),
              ('verified', 'Verified'),
              ('pending', 'Pending Verification'),
            ])
              ChoiceChip(
                key: Key('admin_venue_filter_${entry.$1}'),
                label: Text(entry.$2),
                selected: _venueFilter == entry.$1,
                onSelected: (_) => setState(() => _venueFilter = entry.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          _buildEmptyCard(
            textTheme,
            'No commercial venues match this filter yet.',
          )
        else
          for (final venue in filtered) ...<Widget>[
            Container(
              key: Key('admin_venue_card_${venue.id}'),
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
                boxShadow: BrandConfig.softCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          '${venue.name} (${venue.city})',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                      _StatusPill(
                        label: venue.isVerified ? 'Verified' : 'Pending',
                        background: venue.isVerified
                            ? BrandConfig.sageSoft
                            : BrandConfig.blushSoft,
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${venue.type.label} • ${venue.suburb} • ${venue.address}',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'GPS: ${venue.latitude != null && venue.longitude != null ? '${venue.latitude!.toStringAsFixed(4)}, ${venue.longitude!.toStringAsFixed(4)}' : 'Not set'}'
                    '${venue.operatingHours != null ? ' • ${venue.operatingHours}' : ''}'
                    '${venue.chairCount != null ? ' • Chairs: ${venue.abeChairAllocation ?? 0}/${venue.chairCount} Glossit' : ''}'
                    '${venue.emptyChairFeeZar > 0 ? ' • Chair Fee R${venue.emptyChairFeeZar}' : ''}',
                    style: textTheme.bodySmall,
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: <Widget>[
                      OutlinedButton(
                        key: Key('admin_edit_venue_${venue.id}'),
                        onPressed: () => _openVenueDialog(existing: venue),
                        child: const Text('Edit'),
                      ),
                      ElevatedButton(
                        key: Key('admin_verify_venue_${venue.id}'),
                        onPressed: () async {
                          final nextVerified = !venue.isVerified;
                          try {
                            final updated = widget.adminService.setVenueVerified(
                              actorId: widget.actorId,
                              venueId: venue.id,
                              isVerified: nextVerified,
                            );
                            setState(() {});
                            await _syncFirestoreWrite(
                              persist: widget.onSaveVenue != null
                                  ? () => widget.onSaveVenue!(updated)
                                  : null,
                              successMessage: nextVerified
                                  ? 'Verified ${updated.name}.'
                                  : 'Marked ${updated.name} pending verification.',
                            );
                          } catch (_) {
                            _setFeedback(
                              'Could not update venue verification.',
                              isError: true,
                            );
                          }
                        },
                        child: Text(venue.isVerified ? 'Unverify' : 'Verify'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
      ],
    );
  }

  Widget _buildVouchersSection(TextTheme textTheme) {
    final canManage = _can(AbePermissions.vouchersManage);
    if (!canManage) {
      return _buildPermissionNotice(
        textTheme,
        'Requires vouchers.manage permission.',
      );
    }

    final coupons = widget.adminService.voucherService.allCoupons;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Promo Vouchers', style: textTheme.headlineMedium),
        const SizedBox(height: 6),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: BrandConfig.champagneSoft,
            borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
            border: Border.all(color: BrandConfig.champagne),
          ),
          child: Text(
            'Single-use per account (1 use per client, no stacking at checkout).',
            style: textTheme.bodySmall?.copyWith(
              color: BrandConfig.espresso,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          children: <Widget>[
            ChoiceChip(
              key: const Key('admin_coupon_type_fixed'),
              label: const Text('Fixed ZAR Off'),
              selected: _couponDiscountType == VoucherDiscountType.fixedZar,
              onSelected: (_) => setState(
                () => _couponDiscountType = VoucherDiscountType.fixedZar,
              ),
            ),
            ChoiceChip(
              key: const Key('admin_coupon_type_pct'),
              label: const Text('Percentage %'),
              selected: _couponDiscountType == VoucherDiscountType.percentage,
              onSelected: (_) => setState(
                () => _couponDiscountType = VoucherDiscountType.percentage,
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final codeField = TextField(
              key: const Key('admin_coupon_code_input'),
              controller: _couponCodeController,
              decoration: const InputDecoration(labelText: 'Promo Code'),
            );
            final valueField = TextField(
              key: const Key('admin_coupon_value_input'),
              controller: _couponValueController,
              keyboardType: TextInputType.number,
              decoration: InputDecoration(
                labelText: _couponDiscountType == VoucherDiscountType.fixedZar
                    ? 'ZAR Off'
                    : '% Off',
              ),
            );
            final minSpendField = TextField(
              key: const Key('admin_coupon_min_spend_input'),
              controller: _couponMinSpendController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Min Spend (ZAR)'),
            );
            final maxUsesField = TextField(
              key: const Key('admin_coupon_max_redemptions_input'),
              controller: _couponMaxRedemptionsController,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(labelText: 'Max Uses'),
            );
            final createBtn = ElevatedButton(
              key: const Key('admin_create_coupon_button'),
              onPressed: _handleCreateCoupon,
              child: const Text('Create'),
            );
            if (constraints.maxWidth < 540) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  codeField,
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(child: valueField),
                      const SizedBox(width: 8),
                      Expanded(child: minSpendField),
                      const SizedBox(width: 8),
                      Expanded(child: maxUsesField),
                    ],
                  ),
                  const SizedBox(height: 8),
                  createBtn,
                ],
              );
            }
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(flex: 2, child: codeField),
                    const SizedBox(width: 8),
                    Expanded(child: valueField),
                    const SizedBox(width: 8),
                    Expanded(child: minSpendField),
                    const SizedBox(width: 8),
                    Expanded(child: maxUsesField),
                    const SizedBox(width: 8),
                    createBtn,
                  ],
                ),
              ],
            );
          },
        ),
        const SizedBox(height: 14),
        if (coupons.isEmpty)
          _buildEmptyCard(textTheme, 'No promo vouchers created yet.')
        else
          for (final coupon in coupons)
            Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(coupon.code, style: textTheme.titleSmall),
                        Text(
                          '${coupon.discountType == VoucherDiscountType.fixedZar ? 'R${coupon.discountValue}' : '${coupon.discountValue}%'} off • '
                          'Min R${coupon.minSpendZar} • '
                          '${coupon.perUserLimit} use/account • '
                          'Used ${coupon.currentRedemptions}/${coupon.maxRedemptions}',
                          style: textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                  Semantics(
                    label: 'Toggle promo code ${coupon.code}',
                    toggled: coupon.isActive,
                    child: Switch(
                      key: Key('coupon_active_switch_${coupon.code}'),
                      value: coupon.isActive,
                      onChanged: (next) async {
                        try {
                          final updated = next
                              ? widget.adminService.toggleCouponActive(
                                  actorId: widget.actorId,
                                  code: coupon.code,
                                  isActive: true,
                                )
                              : widget.adminService.revokeCoupon(
                                  actorId: widget.actorId,
                                  code: coupon.code,
                                );
                          setState(() {});
                          await _syncFirestoreWrite(
                            persist: widget.onSetCouponActive != null
                                ? () => widget.onSetCouponActive!(
                                      voucherId: updated.id,
                                      isActive: next,
                                    )
                                : null,
                            successMessage:
                                '${next ? 'Activated' : 'Revoked'} ${updated.code}.',
                            onFailureRollback: () {
                              widget.adminService.toggleCouponActive(
                                actorId: widget.actorId,
                                code: coupon.code,
                                isActive: !next,
                              );
                            },
                          );
                        } catch (_) {
                          _setFeedback('Could not update coupon.', isError: true);
                        }
                      },
                    ),
                  ),
                ],
              ),
            ),
      ],
    );
  }

  Widget _buildDisputesSection(TextTheme textTheme) {
    final canView =
        _can(AbePermissions.disputesView) || _can(AbePermissions.disputesResolve);
    if (!canView) {
      return _buildPermissionNotice(
        textTheme,
        'Requires disputes.view or disputes.resolve permission.',
      );
    }

    late final List<DisputeTicket> tickets;
    try {
      tickets = _disputeService.getTicketsForStaff(
        actorId: widget.actorId,
        actorUacGroup: _resolvedActorUacGroup,
      );
    } catch (_) {
      return _buildPermissionNotice(
        textTheme,
        'Access denied: active dispute support permission is required.',
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: <Widget>[
            Text('3-Photo Disputes (${tickets.length})',
                style: textTheme.headlineMedium),
            if (widget.onOpenDisputeQueue != null)
              OutlinedButton.icon(
                key: const Key('admin_open_dispute_queue_button'),
                onPressed: widget.onOpenDisputeQueue,
                icon: const Icon(Icons.open_in_new_rounded, size: 16),
                label: const Text('Full Queue'),
              ),
          ],
        ),
        const SizedBox(height: 8),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            color: BrandConfig.champagneSoft,
            borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
            border: Border.all(color: BrandConfig.champagne),
          ),
          child: Text(
            'Spark-plan mode: resolving a dispute updates the ticket, booking status, and staff audit log in Firestore.',
            style: textTheme.bodySmall?.copyWith(color: BrandConfig.espresso),
          ),
        ),
        const SizedBox(height: 12),
        if (tickets.isEmpty)
          _buildEmptyCard(textTheme, 'No open or resolved dispute tickets.')
        else
          for (final ticket in tickets) ...<Widget>[
            _buildDisputeCard(textTheme, ticket),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildDisputeCard(TextTheme textTheme, DisputeTicket ticket) {
    final isResolved = ticket.status.startsWith('resolved_');
    final canResolve = _can(AbePermissions.disputesResolve);

    return Container(
      key: Key('dispute_card_${ticket.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Ticket ${ticket.id} • Booking ${ticket.bookingId}',
                  style: textTheme.titleSmall,
                ),
              ),
              const SizedBox(width: 8),
              _StatusPill(
                label: isResolved ? 'Resolved' : 'Needs Review',
                background:
                    isResolved ? BrandConfig.sageSoft : BrandConfig.blushSoft,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(ticket.clientReason, style: textTheme.bodyMedium),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final tiles = <Widget>[
                _DisputePhotoTile(
                  label: '1. Booked Look',
                  url: ticket.portfolioPhotoUrl,
                  accent: BrandConfig.champagne,
                ),
                _DisputePhotoTile(
                  label: '2. Finished Nails',
                  url: ticket.techLiveCompletionPhotoUrl,
                  accent: BrandConfig.sageSuccess,
                ),
                _DisputePhotoTile(
                  label: '3. Client Photo',
                  url: ticket.clientComplaintPhotoUrl,
                  accent: BrandConfig.rosePrimary,
                ),
              ];
              if (constraints.maxWidth < 460) {
                return SizedBox(
                  height: 108,
                  child: ListView.separated(
                    scrollDirection: Axis.horizontal,
                    itemCount: tiles.length,
                    separatorBuilder: (_, _) => const SizedBox(width: 8),
                    itemBuilder: (_, idx) =>
                        SizedBox(width: 154, child: tiles[idx]),
                  ),
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: tiles[0]),
                  const SizedBox(width: 8),
                  Expanded(child: tiles[1]),
                  const SizedBox(width: 8),
                  Expanded(child: tiles[2]),
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          if (!isResolved && canResolve)
            LayoutBuilder(
              builder: (context, constraints) {
                final refundBtn = OutlinedButton(
                  key: Key('dispute_refund_client_${ticket.id}'),
                  onPressed: () => _resolveDisputeRefund(ticket),
                  child: const Text('Credit Client Wallet'),
                );
                final releaseBtn = ElevatedButton(
                  key: Key('dispute_release_tech_${ticket.id}'),
                  onPressed: () => _resolveDisputeRelease(ticket),
                  child: const Text('Release Tech Payout'),
                );
                if (constraints.maxWidth < 400) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: <Widget>[
                      refundBtn,
                      const SizedBox(height: 8),
                      releaseBtn,
                    ],
                  );
                }
                return Row(
                  children: <Widget>[
                    Expanded(child: refundBtn),
                    const SizedBox(width: 10),
                    Expanded(child: releaseBtn),
                  ],
                );
              },
            )
          else if (ticket.resolutionNotes != null)
            Text(
              ticket.resolutionNotes!,
              style: textTheme.bodySmall?.copyWith(
                color: BrandConfig.espresso,
                fontWeight: FontWeight.w600,
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _resolveDisputeRefund(DisputeTicket ticket) async {
    try {
      final resolved = _disputeService.resolveCreditClientWallet(
        ticketId: ticket.id,
        actorId: widget.actorId,
        actorUacGroup: _resolvedActorUacGroup,
        idempotencyKey: 'disp_refund_${ticket.id}',
      );
      setState(() {});
      await _syncFirestoreWrite(
        persist: widget.onResolveDispute != null
            ? () => widget.onResolveDispute!(
                  ticket: resolved,
                  bookingStatus: 'cancelled_by_client',
                )
            : null,
        successMessage:
            'Dispute ${ticket.id} resolved: credited client Glossit Wallet.',
      );
    } catch (_) {
      _setFeedback(
        'Unable to credit client wallet. Dispute resolution access required.',
        isError: true,
      );
    }
  }

  Future<void> _resolveDisputeRelease(DisputeTicket ticket) async {
    try {
      final resolved = _disputeService.resolveReleasePayoutToTech(
        ticketId: ticket.id,
        actorId: widget.actorId,
        actorUacGroup: _resolvedActorUacGroup,
        idempotencyKey: 'disp_payout_${ticket.id}',
        notes: 'Live completion photo matches booked look; payout released to tech.',
      );
      setState(() {});
      await _syncFirestoreWrite(
        persist: widget.onResolveDispute != null
            ? () => widget.onResolveDispute!(
                  ticket: resolved,
                  bookingStatus: 'completed',
                )
            : null,
        successMessage:
            'Dispute ${ticket.id} resolved: released payout to nail artist.',
      );
    } catch (_) {
      _setFeedback(
        'Unable to release tech payout. Dispute resolution access required.',
        isError: true,
      );
    }
  }

  Widget _buildUacSection(TextTheme textTheme) {
    if (!_can(AbePermissions.uacManageRoles)) {
      return _buildPermissionNotice(
        textTheme,
        'Requires uac.manage_roles permission to manage access groups and staff.',
      );
    }

    final groups = widget.adminService.groups;
    final staff = widget.adminService.staffMembers;
    final logs = widget.adminService.auditLogs.reversed.toList();
    final activeGroupPerms =
        widget.adminService.uacMatrix.permissionsForGroup(_selectedGroupId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Dynamic UAC Groups & Matrix', style: textTheme.headlineMedium),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final group in groups)
              ChoiceChip(
                key: Key('uac_group_chip_${group.groupId}'),
                label: Text(group.displayName),
                selected: _selectedGroupId == group.groupId,
                materialTapTargetSize: MaterialTapTargetSize.padded,
                onSelected: (_) =>
                    setState(() => _selectedGroupId = group.groupId),
              ),
          ],
        ),
        const SizedBox(height: 12),
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: BrandConfig.surfaceCard,
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
            border: Border.all(color: BrandConfig.borderWarm),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                'Permissions for $_selectedGroupId',
                style: textTheme.titleMedium,
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  for (final perm in AbePermissions.allKeys)
                    FilterChip(
                      key: Key('perm_toggle_${_selectedGroupId}_$perm'),
                      label: Text(perm),
                      selected: activeGroupPerms.contains(perm),
                      onSelected: (enabled) {
                        try {
                          widget.adminService.toggleGroupPermission(
                            actorId: widget.actorId,
                            groupId: _selectedGroupId,
                            permissionKey: perm,
                            enabled: enabled,
                          );
                          _notifyLatestAuditLog();
                          _setFeedback(
                            '${enabled ? 'Granted' : 'Revoked'} $perm on $_selectedGroupId.',
                          );
                        } catch (_) {
                          _setFeedback(
                            'Access denied: uac.manage_roles required.',
                            isError: true,
                          );
                        }
                      },
                    ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        LayoutBuilder(
          builder: (context, constraints) {
            final groupField = TextField(
              key: const Key('admin_custom_group_input'),
              controller: _customGroupNameController,
              decoration: const InputDecoration(
                labelText: 'New Custom UAC Group Name',
              ),
            );
            final addBtn = ElevatedButton(
              key: const Key('admin_create_uac_group_button'),
              onPressed: _handleCreateCustomGroup,
              child: const Text('Add Group'),
            );
            if (constraints.maxWidth < 460) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  groupField,
                  const SizedBox(height: 8),
                  addBtn,
                ],
              );
            }
            return Row(
              children: <Widget>[
                Expanded(child: groupField),
                const SizedBox(width: 10),
                addBtn,
              ],
            );
          },
        ),
        const SizedBox(height: 18),
        Text('Staff & Partner Access Control', style: textTheme.headlineMedium),
        const SizedBox(height: 10),
        LayoutBuilder(
          builder: (context, constraints) {
            final nameField = TextField(
              key: const Key('admin_invite_name_input'),
              controller: _inviteNameController,
              decoration: const InputDecoration(labelText: 'Staff Name'),
            );
            final emailField = TextField(
              key: const Key('admin_invite_email_input'),
              controller: _inviteEmailController,
              decoration: const InputDecoration(labelText: 'Staff Email'),
            );
            final inviteBtn = ElevatedButton(
              key: const Key('admin_invite_staff_button'),
              onPressed: _handleInviteStaff,
              child: const Text('Invite'),
            );
            if (constraints.maxWidth < 500) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  nameField,
                  const SizedBox(height: 8),
                  emailField,
                  const SizedBox(height: 8),
                  inviteBtn,
                ],
              );
            }
            return Row(
              children: <Widget>[
                Expanded(child: nameField),
                const SizedBox(width: 8),
                Expanded(child: emailField),
                const SizedBox(width: 8),
                inviteBtn,
              ],
            );
          },
        ),
        const SizedBox(height: 12),
        for (final member in staff)
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: BrandConfig.surfaceCard,
              borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
              border: Border.all(
                color: member.isActive
                    ? BrandConfig.borderWarm
                    : BrandConfig.errorTerracotta,
              ),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(member.displayName, style: textTheme.titleSmall),
                      Text(
                        '${member.uacGroupId} • ${member.city} • ${member.isActive ? 'Active' : 'Revoked'}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                if (member.isActive && member.userId != widget.actorId)
                  OutlinedButton(
                    key: Key('revoke_staff_${member.userId}'),
                    onPressed: () {
                      try {
                        widget.adminService.revokeStaffAccess(
                          actorId: widget.actorId,
                          targetUserId: member.userId,
                        );
                        _notifyLatestAuditLog();
                        _setFeedback('Revoked access for ${member.displayName}.');
                      } catch (_) {
                        _setFeedback(
                          'Could not revoke access.',
                          isError: true,
                        );
                      }
                    },
                    child: const Text('Revoke'),
                  ),
              ],
            ),
          ),
        const SizedBox(height: 18),
        Text('Immutable Staff Audit Log', style: textTheme.headlineMedium),
        const SizedBox(height: 8),
        if (logs.isEmpty)
          Text('No administrative actions logged yet.', style: textTheme.bodyMedium)
        else
          for (final log in logs.take(12))
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Text(
                '${log.action} • target: ${log.targetId} • by ${log.actorId}',
                style: textTheme.bodySmall?.copyWith(color: BrandConfig.espresso),
              ),
            ),
      ],
    );
  }

  Widget _buildPermissionNotice(TextTheme textTheme, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.errorSoft,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.errorTerracotta),
      ),
      child: Text(
        message,
        style: textTheme.bodyMedium?.copyWith(color: BrandConfig.espresso),
      ),
    );
  }

  Widget _buildEmptyCard(TextTheme textTheme, String message) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Text(
        message,
        style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
      ),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: BrandConfig.surfaceCard,
          borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          border: Border.all(color: BrandConfig.borderWarm),
          boxShadow: BrandConfig.softCardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: textTheme.bodySmall),
            const SizedBox(height: 6),
            Text(
              value,
              style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  const _StatusPill({required this.label, required this.background});

  final String label;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
      ),
      child: Text(
        label,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: BrandConfig.espresso,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

class _ArtistEditorDialog extends StatefulWidget {
  const _ArtistEditorDialog({
    required this.existing,
    required this.venues,
  });

  final TechProfile? existing;
  final List<CommercialVenue> venues;

  @override
  State<_ArtistEditorDialog> createState() => _ArtistEditorDialogState();
}

class _ArtistEditorDialogState extends State<_ArtistEditorDialog> {
  late final TextEditingController _userIdCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _manualStudioCtrl;
  late String _city;
  late TechTierBadge _tier;
  late bool _isApproved;
  late String _studioId;
  String? _inlineError;

  bool get _isNew => widget.existing == null;

  List<CommercialVenue> _cityVenues(String c) {
    final matching = widget.venues.where((v) => v.city == c).toList();
    return matching.isNotEmpty ? matching : widget.venues;
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _userIdCtrl = TextEditingController(
      text: existing?.userId ?? 'tech_${DateTime.now().millisecondsSinceEpoch}',
    );
    _nameCtrl = TextEditingController(text: existing?.displayName ?? '');
    _bioCtrl = TextEditingController(text: existing?.bio ?? '');
    _city = existing?.city ?? 'CPT';
    _tier = existing?.tierBadge ?? TechTierBadge.rising;
    _isApproved = existing?.isApproved ?? true;

    final available = _cityVenues(_city);
    _studioId = existing?.verifiedStudioId ??
        (available.isNotEmpty ? available.first.id : '');
    if (available.isNotEmpty && !available.any((v) => v.id == _studioId)) {
      _studioId = available.first.id;
    }
    _manualStudioCtrl = TextEditingController(text: _studioId);
  }

  @override
  void dispose() {
    _userIdCtrl.dispose();
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _manualStudioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final availableVenues = _cityVenues(_city);
    final existing = widget.existing;

    return AlertDialog(
      backgroundColor: BrandConfig.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
      ),
      title: Text(_isNew ? 'Add Nail Artist' : 'Edit Nail Artist'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              key: const Key('admin_artist_userid_input'),
              controller: _userIdCtrl,
              enabled: _isNew,
              decoration: const InputDecoration(
                labelText: 'Artist User ID',
                hintText: 'e.g. uid_nadia_01',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('admin_artist_name_input'),
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Display Name',
                hintText: 'e.g. Nadia Jacobs',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final c in const <String>['CPT', 'JHB'])
                  ChoiceChip(
                    label: Text(c),
                    selected: _city == c,
                    onSelected: (_) {
                      setState(() {
                        _city = c;
                        final nextVenues = _cityVenues(c);
                        if (nextVenues.isNotEmpty) {
                          _studioId = nextVenues.first.id;
                          _manualStudioCtrl.text = _studioId;
                        }
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 10),
            if (availableVenues.isNotEmpty)
              DropdownButtonFormField<String>(
                key: const Key('admin_artist_studio_dropdown'),
                initialValue: availableVenues.any((v) => v.id == _studioId)
                    ? _studioId
                    : availableVenues.first.id,
                isExpanded: true,
                decoration: const InputDecoration(
                  labelText: 'Commercial Studio / Partner Salon',
                ),
                items: <DropdownMenuItem<String>>[
                  for (final v in availableVenues)
                    DropdownMenuItem<String>(
                      value: v.id,
                      child: Text(
                        '${v.name} (${v.city})',
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                ],
                onChanged: (val) {
                  if (val != null) {
                    setState(() {
                      _studioId = val;
                      _manualStudioCtrl.text = val;
                    });
                  }
                },
              )
            else
              TextField(
                key: const Key('admin_artist_studio_input'),
                controller: _manualStudioCtrl,
                decoration: const InputDecoration(
                  labelText: 'Verified Studio ID',
                  hintText: 'venue_cpt_seapoint_01',
                ),
              ),
            const SizedBox(height: 10),
            DropdownButtonFormField<TechTierBadge>(
              key: const Key('admin_artist_tier_dropdown'),
              initialValue: _tier,
              decoration: const InputDecoration(labelText: 'Merit Tier'),
              items: <DropdownMenuItem<TechTierBadge>>[
                for (final t in TechTierBadge.values)
                  DropdownMenuItem<TechTierBadge>(
                    value: t,
                    child: Text(t.label),
                  ),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _tier = val);
              },
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('admin_artist_bio_input'),
              controller: _bioCtrl,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Bio',
                hintText: 'Structured BIAB and micro French specialist',
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              contentPadding: EdgeInsets.zero,
              activeTrackColor: BrandConfig.roseDark,
              title: const Text('Approved to accept bookings'),
              value: _isApproved,
              onChanged: (val) => setState(() => _isApproved = val),
            ),
            if (_inlineError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _inlineError!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: BrandConfig.errorTerracotta,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('admin_artist_save_button'),
          onPressed: () {
            final cleanId = _userIdCtrl.text.trim();
            final cleanName = _nameCtrl.text.trim();
            final chosenStudio = availableVenues.isNotEmpty
                ? _studioId
                : _manualStudioCtrl.text.trim();
            if (cleanId.isEmpty || cleanName.isEmpty || chosenStudio.isEmpty) {
              setState(() {
                _inlineError =
                    'User ID, display name, and a commercial studio are required.';
              });
              return;
            }
            try {
              final profile = TechProfile(
                userId: cleanId,
                displayName: cleanName,
                tierBadge: _tier,
                verifiedStudioId: chosenStudio,
                city: _city,
                preferredVenueIds: <String>[chosenStudio],
                bio: _bioCtrl.text.trim(),
                pendingStoreCreditZar: existing?.pendingStoreCreditZar ?? 0,
                rating: existing?.rating ?? 5.0,
                completedBookingsCount: existing?.completedBookingsCount ?? 0,
                cancellationsLast90Days: existing?.cancellationsLast90Days ?? 0,
                adminTierOverride: existing?.adminTierOverride,
                adminTierOverrideReason: existing?.adminTierOverrideReason,
                isApproved: _isApproved,
                isSuspended: existing?.isSuspended ?? false,
              );
              Navigator.of(context).pop(profile);
            } catch (e) {
              setState(() => _inlineError = e.toString());
            }
          },
          child: const Text('Save Artist'),
        ),
      ],
    );
  }
}

class _TierOverrideDialog extends StatefulWidget {
  const _TierOverrideDialog({required this.artist});

  final TechProfile artist;

  @override
  State<_TierOverrideDialog> createState() => _TierOverrideDialogState();
}

class _TierOverrideDialogState extends State<_TierOverrideDialog> {
  late TechTierBadge _selectedTier;
  late final TextEditingController _reasonCtrl;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _selectedTier = widget.artist.tierBadge;
    _reasonCtrl = TextEditingController(
      text: widget.artist.adminTierOverrideReason ?? '',
    );
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: BrandConfig.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
      ),
      title: Text('Tier Fast-Track: ${widget.artist.displayName}'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          DropdownButtonFormField<TechTierBadge>(
            key: const Key('admin_tier_override_dropdown'),
            initialValue: _selectedTier,
            decoration: const InputDecoration(labelText: 'New Tier'),
            items: <DropdownMenuItem<TechTierBadge>>[
              for (final t in TechTierBadge.values)
                DropdownMenuItem<TechTierBadge>(
                  value: t,
                  child: Text(t.label),
                ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _selectedTier = val);
            },
          ),
          const SizedBox(height: 10),
          TextField(
            key: const Key('admin_tier_override_reason_input'),
            controller: _reasonCtrl,
            maxLines: 2,
            decoration: const InputDecoration(
              labelText: 'Override Reason',
              hintText: 'Audition passed with Aqeelah in Cape Town',
            ),
          ),
          if (_inlineError != null) ...<Widget>[
            const SizedBox(height: 8),
            Text(
              _inlineError!,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: BrandConfig.errorTerracotta,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ],
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('admin_tier_override_save_button'),
          onPressed: () {
            final reason = _reasonCtrl.text.trim();
            if (reason.isEmpty) {
              setState(() {
                _inlineError = 'A reason is required for tier override.';
              });
              return;
            }
            Navigator.of(context).pop((tier: _selectedTier, reason: reason));
          },
          child: const Text('Apply Tier'),
        ),
      ],
    );
  }
}

class _VenueEditorDialog extends StatefulWidget {
  const _VenueEditorDialog({required this.existing});

  final CommercialVenue? existing;

  @override
  State<_VenueEditorDialog> createState() => _VenueEditorDialogState();
}

class _VenueEditorDialogState extends State<_VenueEditorDialog> {
  late final TextEditingController _idCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _suburbCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late final TextEditingController _hoursCtrl;
  late final TextEditingController _chairsCtrl;
  late final TextEditingController _abeChairsCtrl;
  late final TextEditingController _feeCtrl;
  late String _city;
  late CommercialVenueType _venueType;
  late bool _isVerified;
  String? _inlineError;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _idCtrl = TextEditingController(
      text: existing?.id ?? 'venue_${DateTime.now().millisecondsSinceEpoch}',
    );
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _city = existing?.city ?? 'CPT';
    _suburbCtrl = TextEditingController(text: existing?.suburb ?? '');
    _addressCtrl = TextEditingController(text: existing?.address ?? '');
    _venueType = existing?.type ?? CommercialVenueType.verifiedStudio;
    _latCtrl = TextEditingController(
      text: existing?.latitude?.toString() ?? '',
    );
    _lngCtrl = TextEditingController(
      text: existing?.longitude?.toString() ?? '',
    );
    _hoursCtrl = TextEditingController(
      text: existing?.operatingHours ?? 'Tue - Sat 09:00 - 18:00',
    );
    _chairsCtrl = TextEditingController(
      text: existing?.chairCount?.toString() ?? '',
    );
    _abeChairsCtrl = TextEditingController(
      text: existing?.abeChairAllocation?.toString() ?? '',
    );
    _feeCtrl = TextEditingController(
      text: (existing?.emptyChairFeeZar ?? 0).toString(),
    );
    _isVerified = existing?.isVerified ?? true;
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _nameCtrl.dispose();
    _suburbCtrl.dispose();
    _addressCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _hoursCtrl.dispose();
    _chairsCtrl.dispose();
    _abeChairsCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: BrandConfig.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
      ),
      title: Text(_isNew ? 'Add Commercial Venue' : 'Edit Venue'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            TextField(
              key: const Key('admin_venue_id_input'),
              controller: _idCtrl,
              enabled: _isNew,
              decoration: const InputDecoration(
                labelText: 'Venue ID',
                hintText: 'e.g. venue_cpt_gardens_01',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('admin_venue_name_input'),
              controller: _nameCtrl,
              decoration: const InputDecoration(
                labelText: 'Studio / Salon Name',
              ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final c in const <String>['CPT', 'JHB'])
                  ChoiceChip(
                    label: Text(c),
                    selected: _city == c,
                    onSelected: (_) => setState(() => _city = c),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('admin_venue_suburb_input'),
              controller: _suburbCtrl,
              decoration: const InputDecoration(labelText: 'Suburb'),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('admin_venue_address_input'),
              controller: _addressCtrl,
              decoration: const InputDecoration(
                labelText: 'Commercial Street Address',
              ),
            ),
            const SizedBox(height: 10),
            DropdownButtonFormField<CommercialVenueType>(
              key: const Key('admin_venue_type_dropdown'),
              initialValue: _venueType,
              decoration: const InputDecoration(labelText: 'Venue Type'),
              items: <DropdownMenuItem<CommercialVenueType>>[
                for (final t in CommercialVenueType.values)
                  DropdownMenuItem<CommercialVenueType>(
                    value: t,
                    child: Text(t.label),
                  ),
              ],
              onChanged: (val) {
                if (val != null) setState(() => _venueType = val);
              },
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const Key('admin_venue_lat_input'),
                    controller: _latCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Latitude',
                      hintText: '-33.9180',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('admin_venue_lng_input'),
                    controller: _lngCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                      signed: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'Longitude',
                      hintText: '18.3880',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('admin_venue_hours_input'),
              controller: _hoursCtrl,
              decoration: const InputDecoration(
                labelText: 'Operating Hours',
              ),
            ),
            const SizedBox(height: 10),
            Row(
              children: <Widget>[
                Expanded(
                  child: TextField(
                    key: const Key('admin_venue_chairs_input'),
                    controller: _chairsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Total Chairs',
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    key: const Key('admin_venue_abe_chairs_input'),
                    controller: _abeChairsCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Glossit Chairs',
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('admin_venue_fee_input'),
              controller: _feeCtrl,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Empty Chair Fee (ZAR)',
              ),
            ),
            const SizedBox(height: 8),
            SwitchListTile.adaptive(
              key: const Key('admin_venue_verified_switch'),
              contentPadding: EdgeInsets.zero,
              activeTrackColor: BrandConfig.sageSuccess,
              title: const Text('Verified Commercial Venue'),
              value: _isVerified,
              onChanged: (val) => setState(() => _isVerified = val),
            ),
            if (_inlineError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _inlineError!,
                key: const Key('admin_venue_error_text'),
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: BrandConfig.errorTerracotta,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('admin_venue_save_button'),
          onPressed: () {
            final latText = _latCtrl.text.trim();
            final lngText = _lngCtrl.text.trim();
            if (latText.isEmpty != lngText.isEmpty) {
              setState(() {
                _inlineError =
                    'Provide both latitude and longitude together, or leave both blank.';
              });
              return;
            }
            double? lat;
            double? lng;
            if (latText.isNotEmpty) {
              lat = double.tryParse(latText);
              lng = double.tryParse(lngText);
              if (lat == null || lng == null) {
                setState(() {
                  _inlineError =
                      'Latitude and longitude must be valid decimal numbers.';
                });
                return;
              }
            }

            int? chairs;
            if (_chairsCtrl.text.trim().isNotEmpty) {
              chairs = int.tryParse(_chairsCtrl.text.trim());
              if (chairs == null) {
                setState(() {
                  _inlineError = 'Total chairs must be a whole number.';
                });
                return;
              }
            }
            int? abeChairs;
            if (_abeChairsCtrl.text.trim().isNotEmpty) {
              abeChairs = int.tryParse(_abeChairsCtrl.text.trim());
              if (abeChairs == null) {
                setState(() {
                  _inlineError = 'Glossit chairs must be a whole number.';
                });
                return;
              }
            }
            final fee = int.tryParse(_feeCtrl.text.trim());
            if (fee == null) {
              setState(() {
                _inlineError =
                    'Empty chair fee must be a whole number in Rands.';
              });
              return;
            }

            try {
              final venue = CommercialVenue(
                id: _idCtrl.text.trim(),
                name: _nameCtrl.text.trim(),
                city: _city,
                suburb: _suburbCtrl.text.trim(),
                address: _addressCtrl.text.trim(),
                type: _venueType,
                isVerified: _isVerified,
                emptyChairFeeZar: fee,
                latitude: lat,
                longitude: lng,
                operatingHours: _hoursCtrl.text.trim(),
                chairCount: chairs,
                abeChairAllocation: abeChairs,
              );
              Navigator.of(context).pop(venue);
            } catch (e) {
              setState(() => _inlineError = e.toString());
            }
          },
          child: const Text('Save Venue'),
        ),
      ],
    );
  }
}

class _DisputePhotoTile extends StatelessWidget {
  const _DisputePhotoTile({
    required this.label,
    required this.url,
    required this.accent,
  });

  final String label;
  final String url;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: BrandConfig.bgCream,
        borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
        border: Border.all(color: accent),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Icon(Icons.photo_library_outlined, size: 22, color: accent),
          const SizedBox(height: 6),
          Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: BrandConfig.espresso,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            url.split('/').last,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall,
          ),
        ],
      ),
    );
  }
}
