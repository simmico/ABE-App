import 'package:material_ui/material_ui.dart';

import '../../../core/config/brand_config.dart';
import '../../../core/services/firebase_backend_service.dart';
import '../../../core/uac/uac_permission_matrix.dart';
import '../../auth/domain/models/tech_profile.dart';
import '../../disputes/domain/models/dispute_and_audit_models.dart';
import '../../disputes/domain/services/dispute_resolution_service.dart';
import '../../venue/domain/models/commercial_venue.dart';
import '../../wallet/domain/models/wallet_ledger_models.dart';
import '../data/admin_firestore_repository.dart';
import '../domain/services/admin_command_service.dart';
import 'views/artists_auditions_view.dart';
import 'views/disputes_safety_view.dart';
import 'views/looks_moderation_view.dart';
import 'views/overview_finance_view.dart';
import 'views/salons_chairs_view.dart';
import 'views/vouchers_uac_view.dart';
import 'widgets/admin_inspector_drawer.dart';
import 'widgets/warm_metric_card.dart';

enum AdminWorkspaceId {
  overview('overview', 'Overview & Finance', Icons.analytics_outlined, Icons.analytics_rounded),
  artists('artists', 'Artists & Auditions', Icons.brush_outlined, Icons.brush_rounded),
  salons('salons', 'Salons & Chairs', Icons.storefront_outlined, Icons.storefront_rounded),
  looks('looks', 'Looks & Moderation', Icons.photo_library_outlined, Icons.photo_library_rounded),
  disputes('disputes', 'Disputes & Safety', Icons.gavel_outlined, Icons.gavel_rounded),
  vouchersUac('vouchers_uac', 'Vouchers & Access', Icons.verified_user_outlined, Icons.verified_user_rounded);

  const AdminWorkspaceId(this.code, this.label, this.icon, this.selectedIcon);
  final String code;
  final String label;
  final IconData icon;
  final IconData selectedIcon;
}

class _InspectorSpec {
  const _InspectorSpec({
    required this.title,
    this.subtitle,
    required this.builder,
  });

  final String title;
  final String? subtitle;
  final WidgetBuilder builder;
}

/// Responsive 6-Workspace Admin Studio Shell for Glossit.
///
/// - Desktop (`>= 1024px`): Left `NavigationRail` (240px / 76px), 64px Top Context Bar,
///   and `55% / 45%` Master-Detail Split with `#FFFFFF` Inspector Side-Panel.
/// - Tablet (`600..1023px`): Compact `NavigationRail` + modal responsive Inspector sheet.
/// - Mobile (`< 600px`): 4-item bottom `NavigationBar` (`Overview`, `Queues`, `Disputes`, `More`)
///   with a 3-segment switcher inside `Queues` (`Artists | Salons | Looks`).
class AdminShellScaffold extends StatefulWidget {
  const AdminShellScaffold({
    super.key,
    required this.actorId,
    required this.adminService,
    this.actorUacGroup,
    this.disputeService,
    this.repository,
    this.onBack,
    this.onToggleGlobalDemoMode,
    this.onSaveArtist,
    this.onUpdateArtistSuspension,
    this.onResolveLocationMove,
    this.onSaveVenue,
    this.onSaveCoupon,
    this.onSetCouponActive,
    this.onResolveDispute,
    this.onAuditLog,
    this.onSignOut,
    this.appBarActions,
  });

  final String actorId;
  final AdminCommandService adminService;
  final String? actorUacGroup;
  final DisputeResolutionService? disputeService;
  final AdminFirestoreRepository? repository;
  final VoidCallback? onBack;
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
  final VoidCallback? onSignOut;
  final List<Widget>? appBarActions;

  @override
  State<AdminShellScaffold> createState() => _AdminShellScaffoldState();
}

class _AdminShellScaffoldState extends State<AdminShellScaffold> {
  late AdminWorkspaceId _selectedWorkspace;
  AdminWorkspaceId _mobileQueueSegment = AdminWorkspaceId.artists;
  bool _railExpanded = true;
  String _cityFilter = 'ALL';
  String _searchQuery = '';
  String? _statusBanner;
  bool _isErrorBanner = false;
  String? _exportedCsvPreview;
  int _lastAuditCount = 0;
  _InspectorSpec? _desktopInspector;
  late final DisputeResolutionService _fallbackDisputeService;
  late final AdminFirestoreRepository _defaultRepository;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _fallbackDisputeService = DisputeResolutionService(
      uacMatrix: widget.adminService.uacMatrix,
      walletService: widget.adminService.walletService,
      adminCommandService: widget.adminService,
    );
    _defaultRepository = AdminFirestoreRepository();
    _lastAuditCount = widget.adminService.auditLogs.length;
    final allowed = _allowedWorkspaces();
    _selectedWorkspace =
        allowed.isNotEmpty ? allowed.first : AdminWorkspaceId.overview;
    if (allowed.contains(AdminWorkspaceId.artists)) {
      _mobileQueueSegment = AdminWorkspaceId.artists;
    } else if (allowed.contains(AdminWorkspaceId.salons)) {
      _mobileQueueSegment = AdminWorkspaceId.salons;
    } else if (allowed.contains(AdminWorkspaceId.looks)) {
      _mobileQueueSegment = AdminWorkspaceId.looks;
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  AdminFirestoreRepository get _repo => widget.repository ?? _defaultRepository;

  DisputeResolutionService get _disputeService =>
      widget.disputeService ?? _fallbackDisputeService;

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

  List<AdminWorkspaceId> _allowedWorkspaces() {
    final list = <AdminWorkspaceId>[];
    if (_can(AbePermissions.ledgerExport) ||
        _can(AbePermissions.uacManageRoles) ||
        _can(AbePermissions.techsApprove)) {
      list.add(AdminWorkspaceId.overview);
    }
    if (_can(AbePermissions.techsApprove) || _can(AbePermissions.techsAwardPro)) {
      list.add(AdminWorkspaceId.artists);
    }
    if (_can(AbePermissions.techsApprove)) {
      list.add(AdminWorkspaceId.salons);
    }
    if (_can(AbePermissions.techsApprove) || _can(AbePermissions.techsAwardPro)) {
      list.add(AdminWorkspaceId.looks);
    }
    if (_can(AbePermissions.disputesView) || _can(AbePermissions.disputesResolve)) {
      list.add(AdminWorkspaceId.disputes);
    }
    if (_can(AbePermissions.vouchersManage) || _can(AbePermissions.uacManageRoles)) {
      list.add(AdminWorkspaceId.vouchersUac);
    }
    return list;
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

  StaffDirectoryMember? get _currentStaffMember {
    for (final m in widget.adminService.staffMembers) {
      if (m.userId == widget.actorId) return m;
    }
    return null;
  }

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
            ? 'Global Demo Mode enabled: demo CPT & JHB data fills empty live collections.'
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

  void _openInspector({
    required double viewportWidth,
    required String title,
    String? subtitle,
    required WidgetBuilder builder,
  }) {
    if (viewportWidth >= 1024) {
      setState(() {
        _desktopInspector = _InspectorSpec(
          title: title,
          subtitle: subtitle,
          builder: builder,
        );
      });
      return;
    }
    AdminInspectorDrawer.showResponsiveSheet<void>(
      context: context,
      title: title,
      subtitle: subtitle,
      builder: builder,
    );
  }

  void _closeInspector(double viewportWidth) {
    if (viewportWidth >= 1024) {
      if (_desktopInspector != null) {
        setState(() => _desktopInspector = null);
      }
    } else if (Navigator.of(context).canPop()) {
      Navigator.of(context).pop();
    }
  }

  int _countOpenDisputes() {
    try {
      return _disputeService
          .getTicketsForStaff(
            actorId: widget.actorId,
            actorUacGroup: _resolvedActorUacGroup,
          )
          .where((t) {
            if (t.isResolved) return false;
            if (_cityFilter == 'ALL') return true;
            return widget.adminService.resolveCityForTech(t.techId) ==
                _cityFilter;
          })
          .length;
    } catch (_) {
      return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (!_hasAnyConsoleAccess) {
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
          title: const Text('Glossit Admin Studio'),
          actions: widget.appBarActions,
        ),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: AdminSurfaceCard(
              borderColor: BrandConfig.errorTerracotta,
              child: Text(
                'Access denied: active administrator privileges are required.',
                key: const Key('admin_access_denied_text'),
                style:
                    textTheme.titleMedium?.copyWith(color: BrandConfig.espresso),
                textAlign: TextAlign.center,
              ),
            ),
          ),
        ),
      );
    }

    final allowed = _allowedWorkspaces();
    if (!allowed.contains(_selectedWorkspace) && allowed.isNotEmpty) {
      _selectedWorkspace = allowed.first;
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;
        final isDesktop = width >= 1024;
        final isTablet = width >= 600 && width < 1024;

        if (isDesktop || isTablet) {
          final extended = isDesktop && _railExpanded;
          return Scaffold(
            backgroundColor: BrandConfig.bgCream,
            body: SafeArea(
              child: Row(
                children: <Widget>[
                  _buildLeftRail(
                    textTheme: textTheme,
                    allowed: allowed,
                    extended: extended,
                    allowCollapseToggle: isDesktop,
                  ),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildTopContextBar(textTheme, width),
                        if (widget.adminService.globalDemoModeEnabled)
                          _buildDemoWarningBanner(textTheme),
                        if (_statusBanner != null) _buildStatusBanner(textTheme),
                        Expanded(
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: <Widget>[
                              Expanded(
                                flex: 55,
                                child: SingleChildScrollView(
                                  padding: const EdgeInsets.all(20),
                                  child: _buildWorkspaceBody(
                                    _selectedWorkspace,
                                    width,
                                  ),
                                ),
                              ),
                              if (isDesktop && _desktopInspector != null)
                                Expanded(
                                  flex: 45,
                                  child: AdminInspectorDrawer(
                                    title: _desktopInspector!.title,
                                    subtitle: _desktopInspector!.subtitle,
                                    onClose: () => _closeInspector(width),
                                    child: _desktopInspector!.builder(context),
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Mobile (< 600px): 4-item bottom NavigationBar (`Overview`, `Queues`, `Disputes`, `More`)
        final mobileIndex = _mobileTabIndexForWorkspace(_selectedWorkspace);
        final activeWorkspace = mobileIndex == 1
            ? _mobileQueueSegment
            : _workspaceForMobileTab(mobileIndex, allowed);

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
            title: Text(
              activeWorkspace.label,
              overflow: TextOverflow.ellipsis,
            ),
            actions: <Widget>[
              if (widget.appBarActions != null) ...widget.appBarActions!,
              if (widget.onSignOut != null)
                IconButton(
                  key: const Key('admin_sign_out_button'),
                  tooltip: 'Sign Out',
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: BrandConfig.espresso,
                  ),
                  onPressed: widget.onSignOut,
                ),
            ],
          ),
          body: SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                _buildMobileContextStrip(textTheme),
                if (widget.adminService.globalDemoModeEnabled)
                  _buildDemoWarningBanner(textTheme),
                if (_statusBanner != null) _buildStatusBanner(textTheme),
                if (mobileIndex == 1) _buildMobileQueuesSwitcher(allowed),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 24),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildWorkspaceBody(activeWorkspace, width),
                        if (mobileIndex == 3) ...<Widget>[
                          const SizedBox(height: 16),
                          _buildAdminProfileCard(textTheme),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          bottomNavigationBar: NavigationBar(
            key: const Key('admin_mobile_bottom_nav'),
            backgroundColor: BrandConfig.surfaceCard,
            indicatorColor: BrandConfig.blushSoft,
            selectedIndex: mobileIndex,
            onDestinationSelected: (idx) {
              setState(() {
                if (idx == 0) {
                  _selectedWorkspace = allowed.contains(AdminWorkspaceId.overview)
                      ? AdminWorkspaceId.overview
                      : allowed.first;
                } else if (idx == 1) {
                  _selectedWorkspace = _mobileQueueSegment;
                } else if (idx == 2) {
                  _selectedWorkspace = allowed.contains(AdminWorkspaceId.disputes)
                      ? AdminWorkspaceId.disputes
                      : allowed.first;
                } else {
                  _selectedWorkspace =
                      allowed.contains(AdminWorkspaceId.vouchersUac)
                          ? AdminWorkspaceId.vouchersUac
                          : allowed.first;
                }
              });
            },
            destinations: const <NavigationDestination>[
              NavigationDestination(
                key: Key('admin_mobile_nav_overview'),
                icon: Icon(Icons.analytics_outlined),
                selectedIcon: Icon(Icons.analytics_rounded),
                label: 'Overview',
              ),
              NavigationDestination(
                key: Key('admin_mobile_nav_queues'),
                icon: Icon(Icons.layers_outlined),
                selectedIcon: Icon(Icons.layers_rounded),
                label: 'Queues',
              ),
              NavigationDestination(
                key: Key('admin_mobile_nav_disputes'),
                icon: Icon(Icons.gavel_outlined),
                selectedIcon: Icon(Icons.gavel_rounded),
                label: 'Disputes',
              ),
              NavigationDestination(
                key: Key('admin_mobile_nav_more'),
                icon: Icon(Icons.tune_outlined),
                selectedIcon: Icon(Icons.tune_rounded),
                label: 'More',
              ),
            ],
          ),
        );
      },
    );
  }

  int _mobileTabIndexForWorkspace(AdminWorkspaceId ws) {
    return switch (ws) {
      AdminWorkspaceId.overview => 0,
      AdminWorkspaceId.artists ||
      AdminWorkspaceId.salons ||
      AdminWorkspaceId.looks =>
        1,
      AdminWorkspaceId.disputes => 2,
      AdminWorkspaceId.vouchersUac => 3,
    };
  }

  AdminWorkspaceId _workspaceForMobileTab(
    int idx,
    List<AdminWorkspaceId> allowed,
  ) {
    if (idx == 0 && allowed.contains(AdminWorkspaceId.overview)) {
      return AdminWorkspaceId.overview;
    }
    if (idx == 2 && allowed.contains(AdminWorkspaceId.disputes)) {
      return AdminWorkspaceId.disputes;
    }
    if (idx == 3 && allowed.contains(AdminWorkspaceId.vouchersUac)) {
      return AdminWorkspaceId.vouchersUac;
    }
    return allowed.first;
  }

  Widget _buildLeftRail({
    required TextTheme textTheme,
    required List<AdminWorkspaceId> allowed,
    required bool extended,
    required bool allowCollapseToggle,
  }) {
    final railWidth = extended ? 240.0 : 76.0;
    return Container(
      key: const Key('admin_navigation_rail'),
      width: railWidth,
      decoration: const BoxDecoration(
        color: BrandConfig.surfaceCard,
        border: Border(
          right: BorderSide(color: BrandConfig.borderWarm),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: EdgeInsets.fromLTRB(extended ? 18 : 10, 18, 10, 12),
            child: Column(
              crossAxisAlignment: extended
                  ? CrossAxisAlignment.start
                  : CrossAxisAlignment.center,
              children: <Widget>[
                Row(
                  mainAxisAlignment: extended
                      ? MainAxisAlignment.spaceBetween
                      : MainAxisAlignment.center,
                  children: <Widget>[
                    Flexible(
                      child: Text(
                        extended ? 'Glossit' : 'G',
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontFamily: BrandConfig.signatureFontFamily,
                          fontSize: 30,
                          color: BrandConfig.espresso,
                          height: 1.0,
                        ),
                      ),
                    ),
                    if (allowCollapseToggle)
                      IconButton(
                        key: const Key('admin_rail_collapse_button'),
                        iconSize: 18,
                        tooltip: extended ? 'Collapse rail' : 'Expand rail',
                        onPressed: () =>
                            setState(() => _railExpanded = !_railExpanded),
                        icon: Icon(
                          extended
                              ? Icons.chevron_left_rounded
                              : Icons.chevron_right_rounded,
                        ),
                      ),
                  ],
                ),
                if (extended)
                  Text(
                    'ADMIN STUDIO',
                    style: textTheme.labelMedium?.copyWith(
                      color: BrandConfig.champagne,
                      letterSpacing: 1.4,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: BrandConfig.borderWarm),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
              children: <Widget>[
                for (final ws in allowed)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 4),
                    child: _RailWorkspaceItem(
                      key: Key('admin_ws_${ws.code}'),
                      workspace: ws,
                      selected: _selectedWorkspace == ws,
                      extended: extended,
                      onTap: () => setState(() {
                        _selectedWorkspace = ws;
                        _desktopInspector = null;
                      }),
                    ),
                  ),
              ],
            ),
          ),
          const Divider(height: 1, color: BrandConfig.borderWarm),
          if (extended)
            Padding(
              padding: const EdgeInsets.all(12),
              child: _buildAdminProfileCard(textTheme),
            )
          else
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 14),
              child: Icon(
                Icons.admin_panel_settings_outlined,
                color: BrandConfig.espresso,
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildTopContextBar(TextTheme textTheme, double width) {
    final compact = width < 960;
    final searchField = TextField(
      key: const Key('admin_global_search_input'),
      controller: _searchController,
      onChanged: (val) => setState(() => _searchQuery = val),
      decoration: const InputDecoration(
        hintText: 'Search artist, salon, ID...',
        prefixIcon: Icon(Icons.search_rounded, size: 18),
        isDense: true,
        contentPadding: EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
    );

    return Container(
      key: const Key('admin_top_context_bar'),
      constraints: const BoxConstraints(minHeight: 64),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      decoration: const BoxDecoration(
        color: BrandConfig.surfaceCard,
        border: Border(
          bottom: BorderSide(color: BrandConfig.borderWarm),
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              if (widget.onBack != null) ...<Widget>[
                IconButton(
                  key: const Key('admin_centre_back_button'),
                  tooltip: 'Back',
                  icon: const Icon(Icons.arrow_back_rounded),
                  onPressed: widget.onBack,
                ),
                const SizedBox(width: 4),
              ],
              Expanded(
                flex: 3,
                child: Text(
                  _selectedWorkspace.label,
                  style: textTheme.displaySmall?.copyWith(fontSize: 24),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 10),
              Flexible(
                flex: 2,
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  alignment: WrapAlignment.end,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: <Widget>[
                    for (final code in const <String>['ALL', 'CPT', 'JHB'])
                      ChoiceChip(
                        key: Key('admin_city_filter_$code'),
                        label: Text(code == 'ALL' ? 'All' : code),
                        selected: _cityFilter == code,
                        onSelected: (_) => setState(() => _cityFilter = code),
                      ),
                  ],
                ),
              ),
              if (!compact) ...<Widget>[
                const SizedBox(width: 12),
                SizedBox(width: 210, child: searchField),
              ],
              if (widget.adminService.globalDemoModeEnabled) ...<Widget>[
                const SizedBox(width: 10),
                const AdminStatusPill(
                  key: Key('admin_demo_pill'),
                  label: 'DEMO',
                  background: BrandConfig.champagneSoft,
                  borderColor: BrandConfig.champagne,
                ),
              ],
              if (widget.appBarActions != null) ...widget.appBarActions!,
              if (widget.onSignOut != null) ...<Widget>[
                const SizedBox(width: 6),
                IconButton(
                  key: const Key('admin_sign_out_button'),
                  tooltip: 'Sign Out',
                  icon: const Icon(
                    Icons.logout_rounded,
                    color: BrandConfig.espresso,
                  ),
                  onPressed: widget.onSignOut,
                ),
              ],
            ],
          ),
          if (compact) ...<Widget>[
            const SizedBox(height: 8),
            searchField,
          ],
        ],
      ),
    );
  }

  Widget _buildMobileContextStrip(TextTheme textTheme) {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      decoration: const BoxDecoration(
        color: BrandConfig.surfaceCard,
        border: Border(
          bottom: BorderSide(color: BrandConfig.borderWarm),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Wrap(
                  spacing: 6,
                  children: <Widget>[
                    for (final code in const <String>['ALL', 'CPT', 'JHB'])
                      ChoiceChip(
                        key: Key('admin_city_filter_$code'),
                        label: Text(code == 'ALL' ? 'All' : code),
                        selected: _cityFilter == code,
                        onSelected: (_) => setState(() => _cityFilter = code),
                      ),
                  ],
                ),
              ),
              if (widget.adminService.globalDemoModeEnabled)
                const AdminStatusPill(
                  key: Key('admin_demo_pill'),
                  label: 'DEMO',
                  background: BrandConfig.champagneSoft,
                  borderColor: BrandConfig.champagne,
                ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('admin_global_search_input'),
            controller: _searchController,
            onChanged: (val) => setState(() => _searchQuery = val),
            decoration: const InputDecoration(
              hintText: 'Search artist, salon, booking ID...',
              prefixIcon: Icon(Icons.search_rounded, size: 18),
              isDense: true,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMobileQueuesSwitcher(List<AdminWorkspaceId> allowed) {
    final queueOptions = <AdminWorkspaceId>[
      if (allowed.contains(AdminWorkspaceId.artists)) AdminWorkspaceId.artists,
      if (allowed.contains(AdminWorkspaceId.salons)) AdminWorkspaceId.salons,
      if (allowed.contains(AdminWorkspaceId.looks)) AdminWorkspaceId.looks,
    ];
    if (queueOptions.isEmpty) return const SizedBox.shrink();
    if (!queueOptions.contains(_mobileQueueSegment)) {
      _mobileQueueSegment = queueOptions.first;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      color: BrandConfig.bgCream,
      child: Wrap(
        spacing: 8,
        runSpacing: 6,
        children: <Widget>[
          for (final ws in queueOptions)
            ChoiceChip(
              key: Key('admin_mobile_queue_${ws.code}'),
              label: Text(
                ws == AdminWorkspaceId.artists
                    ? 'Artists'
                    : (ws == AdminWorkspaceId.salons ? 'Salons' : 'Looks'),
              ),
              selected: _mobileQueueSegment == ws,
              onSelected: (_) => setState(() {
                _mobileQueueSegment = ws;
                _selectedWorkspace = ws;
              }),
            ),
        ],
      ),
    );
  }

  Widget _buildDemoWarningBanner(TextTheme textTheme) {
    return Container(
      key: const Key('admin_demo_warning_banner'),
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
      decoration: const BoxDecoration(
        color: BrandConfig.champagneSoft,
        border: Border(
          bottom: BorderSide(color: BrandConfig.champagne),
        ),
      ),
      child: Row(
        children: <Widget>[
          const Icon(
            Icons.info_outline_rounded,
            size: 16,
            color: BrandConfig.champagne,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'DEMO SEED DATA ACTIVE • Empty live collections display staging seed data.',
              style: textTheme.bodySmall?.copyWith(
                color: BrandConfig.espresso,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusBanner(TextTheme textTheme) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 10, 20, 0),
      child: Semantics(
        liveRegion: true,
        child: Container(
          key: const Key('admin_status_banner'),
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: _isErrorBanner
                ? BrandConfig.errorSoft
                : BrandConfig.sageSoft,
            borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
            border: Border.all(
              color: _isErrorBanner
                  ? BrandConfig.errorTerracotta
                  : BrandConfig.sageSuccess,
            ),
          ),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  _statusBanner!,
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.espresso,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              IconButton(
                iconSize: 16,
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
                onPressed: () => setState(() => _statusBanner = null),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAdminProfileCard(TextTheme textTheme) {
    final staff = _currentStaffMember;
    final name = staff?.displayName ?? widget.actorId;
    final group = staff?.uacGroupId ?? _resolvedActorUacGroup;
    final city = staff?.city ?? 'CPT';

    return AdminSurfaceCard(
      key: const Key('admin_profile_card'),
      padding: const EdgeInsets.all(12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Text(
            name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 2),
          Text(
            '$group • $city',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
          ),
        ],
      ),
    );
  }

  Widget _buildWorkspaceBody(AdminWorkspaceId workspace, double width) {
    switch (workspace) {
      case AdminWorkspaceId.overview:
        return OverviewFinanceView(
          actorId: widget.actorId,
          adminService: widget.adminService,
          cityFilter: _cityFilter,
          searchQuery: _searchQuery,
          openDisputesCount: _countOpenDisputes(),
          repository: _repo,
          onToggleGlobalDemoMode: _handleToggleGlobalDemo,
          onExportCsv: _handleExportCsv,
          exportedCsvPreview: _exportedCsvPreview,
          onNotifyFeedback: _setFeedback,
        );
      case AdminWorkspaceId.artists:
        return ArtistsAuditionsView(
          actorId: widget.actorId,
          adminService: widget.adminService,
          cityFilter: _cityFilter,
          searchQuery: _searchQuery,
          openInspector: ({
            required String title,
            String? subtitle,
            required WidgetBuilder builder,
          }) =>
              _openInspector(
            viewportWidth: width,
            title: title,
            subtitle: subtitle,
            builder: builder,
          ),
          closeInspector: () => _closeInspector(width),
          repository: _repo,
          onSaveArtist: widget.onSaveArtist,
          onUpdateArtistSuspension: widget.onUpdateArtistSuspension,
          onResolveLocationMove: widget.onResolveLocationMove,
          onSyncWrite: _syncFirestoreWrite,
          onNotifyFeedback: _setFeedback,
        );
      case AdminWorkspaceId.salons:
        return SalonsChairsView(
          actorId: widget.actorId,
          adminService: widget.adminService,
          cityFilter: _cityFilter,
          searchQuery: _searchQuery,
          openInspector: ({
            required String title,
            String? subtitle,
            required WidgetBuilder builder,
          }) =>
              _openInspector(
            viewportWidth: width,
            title: title,
            subtitle: subtitle,
            builder: builder,
          ),
          closeInspector: () => _closeInspector(width),
          repository: _repo,
          onSaveVenue: widget.onSaveVenue,
          onSyncWrite: _syncFirestoreWrite,
          onNotifyFeedback: _setFeedback,
        );
      case AdminWorkspaceId.looks:
        return LooksModerationView(
          actorId: widget.actorId,
          adminService: widget.adminService,
          cityFilter: _cityFilter,
          searchQuery: _searchQuery,
          openInspector: ({
            required String title,
            String? subtitle,
            required WidgetBuilder builder,
          }) =>
              _openInspector(
            viewportWidth: width,
            title: title,
            subtitle: subtitle,
            builder: builder,
          ),
          closeInspector: () => _closeInspector(width),
          repository: _repo,
          onNotifyFeedback: _setFeedback,
        );
      case AdminWorkspaceId.disputes:
        return DisputesSafetyView(
          actorId: widget.actorId,
          actorUacGroup: _resolvedActorUacGroup,
          disputeService: _disputeService,
          adminService: widget.adminService,
          repository: _repo,
          cityFilter: _cityFilter,
          searchQuery: _searchQuery,
          onResolveDispute: widget.onResolveDispute,
          onSyncWrite: _syncFirestoreWrite,
          onNotifyFeedback: _setFeedback,
        );
      case AdminWorkspaceId.vouchersUac:
        return VouchersUacView(
          actorId: widget.actorId,
          adminService: widget.adminService,
          cityFilter: _cityFilter,
          searchQuery: _searchQuery,
          repository: _repo,
          onSaveCoupon: widget.onSaveCoupon,
          onSetCouponActive: widget.onSetCouponActive,
          onSyncWrite: _syncFirestoreWrite,
          onAuditTriggered: _notifyLatestAuditLog,
          onNotifyFeedback: _setFeedback,
        );
    }
  }
}

class _RailWorkspaceItem extends StatelessWidget {
  const _RailWorkspaceItem({
    super.key,
    required this.workspace,
    required this.selected,
    required this.extended,
    required this.onTap,
  });

  final AdminWorkspaceId workspace;
  final bool selected;
  final bool extended;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Material(
      color: selected ? BrandConfig.blushSoft : Colors.transparent,
      borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: extended ? 12 : 0,
            vertical: 11,
          ),
          child: extended
              ? Row(
                  children: <Widget>[
                    Icon(
                      selected ? workspace.selectedIcon : workspace.icon,
                      size: 20,
                      color: selected
                          ? BrandConfig.roseDark
                          : BrandConfig.textMuted,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        workspace.label,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: textTheme.bodySmall?.copyWith(
                          color: selected
                              ? BrandConfig.espresso
                              : BrandConfig.textMuted,
                          fontWeight:
                              selected ? FontWeight.w700 : FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                )
              : Tooltip(
                  message: workspace.label,
                  child: Center(
                    child: Icon(
                      selected ? workspace.selectedIcon : workspace.icon,
                      size: 22,
                      color: selected
                          ? BrandConfig.roseDark
                          : BrandConfig.textMuted,
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}
