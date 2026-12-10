import 'package:material_ui/material_ui.dart';

import 'core/config/brand_config.dart';
import 'core/services/crash_reporting_service.dart';
import 'core/services/firebase_backend_service.dart';
import 'core/services/push_notification_service.dart';
import 'core/theme/abe_theme.dart';
import 'core/uac/uac_permission_matrix.dart';
import 'features/admin/domain/services/admin_command_service.dart';
import 'features/admin/presentation/screens/master_admin_command_centre_screen.dart';
import 'features/auth/domain/models/tech_profile.dart';
import 'features/auth/presentation/screens/role_city_onboarding_screen.dart';
import 'features/auth/presentation/screens/welcome_auth_screen.dart';
import 'features/booking/domain/models/booking_modifier.dart';
import 'features/booking/domain/models/booking_venue_models.dart';
import 'features/booking/domain/services/appointment_completion_lock_service.dart';
import 'features/booking/domain/services/appointment_start_lock_service.dart';
import 'features/booking/presentation/screens/client_bookings_screen.dart';
import 'features/booking/presentation/screens/tech_complete_appointment_screen.dart';
import 'features/booking/presentation/screens/tech_jobs_screen.dart';
import 'features/booking/presentation/screens/tech_start_appointment_screen.dart';
import 'features/booking/presentation/screens/visual_contract_detail_screen.dart';
import 'features/calendar/domain/models/calendar_models.dart';
import 'features/calendar/presentation/screens/tech_calendar_setup_screen.dart';
import 'features/disputes/domain/models/dispute_and_audit_models.dart';
import 'features/disputes/domain/services/dispute_resolution_service.dart';
import 'features/disputes/presentation/screens/dispute_support_queue_screen.dart';
import 'features/payment/domain/services/checkout_payment_service.dart';
import 'features/payment/presentation/screens/checkout_payment_screen.dart';
import 'features/portfolio/data/repositories/visual_contract_repository.dart';
import 'features/portfolio/domain/models/visual_contract_item.dart';
import 'features/portfolio/presentation/screens/discovery_feed_screen.dart';
import 'features/portfolio/presentation/screens/tech_portfolio_upload_screen.dart';
import 'features/profile/presentation/screens/account_profile_screen.dart';
import 'features/salon_partner/domain/services/salon_partner_portal_service.dart';
import 'features/salon_partner/presentation/screens/salon_partner_portal_screen.dart';
import 'features/store/domain/services/hybrid_inventory_and_store_service.dart';
import 'features/store/presentation/screens/stock_up_store_and_warehouse_screen.dart';
import 'features/tech_dashboard/domain/models/tech_dashboard_models.dart';
import 'features/tech_dashboard/presentation/screens/nail_tech_dashboard_screen.dart';
import 'features/venue/domain/models/commercial_venue.dart';
import 'features/wallet/domain/models/wallet_ledger_models.dart';
import 'features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'features/wallet/presentation/screens/client_wallet_screen.dart';
import 'features/wallet/presentation/screens/tech_earnings_screen.dart';
import 'shared/widgets/glossit_splash_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await FirebaseBackendService.instance.initialise();
  await CrashReportingService.instance.initialise();
  runApp(const AbeApp(showSplash: true));
}

enum _AbeOverlayRoute {
  visualContractDetail,
  checkoutPayment,
  welcomeAuth,
  onboarding,
  techCalendarSetup,
  techPortfolioUpload,
  techStartAppointment,
  techCompleteAppointment,
  stockUpStore,
}

/// Root application widget for Aqeelah's Beauty Empire (ABE).
///
/// Provides role-based navigation shells for Client, Nail Tech, Partner Salon,
/// and Admin portals, plus a focused Founder Preview Mode (`?preview=true`).
class AbeApp extends StatefulWidget {
  const AbeApp({
    super.key,
    this.previewMode,
    this.showSplash = false,
  });

  /// When true, hides Admin, Warehouse, and Partner Salon views so Aqeelah
  /// can test the Client and Nail Tech experience without backend clutter.
  /// Defaults to `Uri.base.queryParameters['preview'] == 'true'`.
  final bool? previewMode;

  /// Plays the animated Glossit manicure splash screen on initial app launch.
  final bool showSplash;

  @override
  State<AbeApp> createState() => _AbeAppState();
}

class _AbeAppState extends State<AbeApp> {
  final VisualContractRepository _repository = VisualContractRepository();
  final UacPermissionMatrix _uacMatrix = UacPermissionMatrix();
  late final WalletAndLedgerService _walletService;
  late final AppointmentStartLockService _startLockService;
  late final AppointmentCompletionLockService _completionLockService;
  late final CheckoutPaymentService _paymentService;
  late final AdminCommandService _adminService;
  late final DisputeResolutionService _disputeService;
  late final HybridInventoryAndStoreService _storeService;
  late final SalonPartnerPortalService _salonPortalService;
  late final SalonWorkspaceState _salonWorkspace;
  late TechAvailabilitySchedule _techSchedule;

  AbeAppRole _activeRole = AbeAppRole.client;
  int _clientTabIndex = 0;
  int _techTabIndex = 0;
  int _salonTabIndex = 0;
  int _adminTabIndex = 0;
  _AbeOverlayRoute? _overlayRoute;

  String _activeCityFilter = 'CPT';
  String _userFullName = 'Aqeelah';
  String _userEmail = 'aqeelah@abe.co.za';
  AbeUacGroupId _pendingOnboardingRole = AbeUacGroupId.client;
  VisualContractItem? _selectedContract;
  BookingPriceQuote? _selectedQuote;
  String? _selectedSlotLabel;
  String? _selectedVenueName;
  late List<ActiveBookingSummary> _bookings;
  late ActiveBookingSummary _focusedBooking;
  late ActiveBookingSummary _demoSeedBooking;
  List<VisualContractItem> _liveLooks = const <VisualContractItem>[];
  List<CommercialVenue> _liveVenues = const <CommercialVenue>[];
  List<CommercialVenue> _liveAllVenues = const <CommercialVenue>[];
  List<TechProfile> _liveArtists = const <TechProfile>[];
  List<LocationMoveRequest> _liveMoveRequests = const <LocationMoveRequest>[];
  List<PromoCouponRecord> _liveCoupons = const <PromoCouponRecord>[];
  List<DisputeTicket> _liveDisputes = const <DisputeTicket>[];
  List<ActiveBookingSummary> _liveBookings = const <ActiveBookingSummary>[];
  bool _useDemoFallback = true;
  bool _userToggledDemoModeLocally = false;
  bool _hasAutoDetectedCity = false;
  bool _bookingRemindersEnabled = true;
  String? _signedInStaffUid;
  String _signedInStaffUacGroup = AbeUacGroupId.superAdmin.code;
  bool _signedInStaffIsActive = true;
  int _catalogVersion = 0;
  int _bookingCounter = 2;
  int _techCancellationsLast90Days = 0;
  late bool _showingSplash;

  bool get _isPreviewMode =>
      widget.previewMode ??
      (Uri.base.queryParameters['preview']?.toLowerCase() == 'true');

  @override
  void initState() {
    super.initState();
    _showingSplash = widget.showSplash;
    _walletService = WalletAndLedgerService();
    _walletService.creditClientWallet(
      clientId: 'client_demo_01',
      amountCents: 12000,
      idempotencyKey: 'seed_client_wallet_01',
      reason: 'Welcome studio credit',
    );
    _walletService.recordCompletedBookingSettlement(
      bookingId: 'bk_seed_01',
      techId: 'tech_cpt_01',
      grossAmountCents: 45000,
      completionPhotoUrl: 'https://assets.abe.co.za/completions/bk_seed_01.jpg',
      idempotencyKey: 'seed_tech_settlement_01',
    );

    _startLockService = AppointmentStartLockService();
    final seededContract = _repository.items.first;
    final seededPin = _startLockService.generatePinForConfirmedBooking(
      bookingId: 'bk_demo_01',
      clientId: 'client_demo_01',
      techId: seededContract.techId,
    );

    _focusedBooking = ActiveBookingSummary(
      bookingId: 'bk_demo_01',
      lookTitle: seededContract.title,
      techId: seededContract.techId,
      techName: seededContract.techDisplayName,
      clientName: 'Zara Naidoo',
      venueName: seededContract.venueName,
      city: seededContract.city,
      totalPriceZar: seededContract.basePriceZar,
      durationMinutes: seededContract.baseDurationMinutes,
      clientStartPin: seededPin.pinCode,
      scheduledLabel: 'Today, 14:30',
    );
    _demoSeedBooking = _focusedBooking;
    _bookings = <ActiveBookingSummary>[_focusedBooking];

    _completionLockService = AppointmentCompletionLockService();
    _paymentService = CheckoutPaymentService(
      walletService: _walletService,
      startLockService: _startLockService,
    );
    _adminService = AdminCommandService(
      uacMatrix: _uacMatrix,
      walletService: _walletService,
    );
    _disputeService = DisputeResolutionService(
      uacMatrix: _uacMatrix,
      walletService: _walletService,
      adminCommandService: _adminService,
    );
    _storeService = HybridInventoryAndStoreService(
      uacMatrix: _uacMatrix,
      walletService: _walletService,
    );
    _salonPortalService = SalonPartnerPortalService();
    _salonWorkspace = SalonWorkspaceState();
    _techSchedule = _buildDefaultTechSchedule();
    _hydrateGlobalRuntimeConfig();
    _hydrateSignedInUser();
  }

  Future<void> _hydrateGlobalRuntimeConfig() async {
    final backend = FirebaseBackendService.instance;
    if (!backend.isReady) return;
    final remoteFlag = await backend.loadGlobalDemoFallback();
    if (!mounted || _userToggledDemoModeLocally) return;
    setState(() {
      _useDemoFallback = remoteFlag;
      _applyHydratedData();
    });
  }

  Future<void> _hydrateSignedInUser() async {
    final backend = FirebaseBackendService.instance;
    final user = backend.currentUser;
    if (user == null) {
      _applyHydratedData();
      return;
    }
    final results = await Future.wait<Object?>(<Future<Object?>>[
      backend.loadUserProfile(user.uid),
      backend.loadPublishedLooks(),
      backend.loadVerifiedVenues(),
      backend.loadGlobalDemoFallback(),
    ]);
    if (!mounted) return;
    final profile = results[0] as Map<String, dynamic>?;
    final liveLooks = results[1] as List<VisualContractItem>;
    final liveVerifiedVenues = results[2] as List<CommercialVenue>;
    final remoteDemoFallback = results[3] as bool;

    var resolvedName = _userFullName;
    var resolvedEmail = user.email?.trim().isNotEmpty == true
        ? user.email!.trim()
        : _userEmail;
    var resolvedCity = _activeCityFilter;
    String? roleCode;
    bool isUserActive = true;
    if (profile != null) {
      final name = ((profile['name'] ?? profile['fullName']) as String?)?.trim();
      if (name != null && name.isNotEmpty) resolvedName = name;
      final email = (profile['email'] as String?)?.trim();
      if (email != null && email.isNotEmpty) resolvedEmail = email;
      final city = (profile['city'] as String?)?.trim();
      if (city == 'CPT' || city == 'JHB') resolvedCity = city!;
      roleCode =
          ((profile['uacGroupId'] ?? profile['roleCode']) as String?)?.trim();
      final activeFlag = profile['isActive'];
      if (activeFlag is bool) isUserActive = activeFlag;
    }

    final isStaffAdmin = roleCode == AbeUacGroupId.superAdmin.code ||
        roleCode == AbeUacGroupId.opsAdmin.code ||
        roleCode == AbeUacGroupId.supportAgent.code;

    if (isStaffAdmin && !_isPreviewMode) {
      _adminService.ensureStaffMember(
        userId: user.uid,
        displayName: resolvedName,
        email: resolvedEmail,
        uacGroupId: roleCode!,
        city: resolvedCity,
        isActive: isUserActive,
      );
    }

    List<TechProfile> liveArtists = const <TechProfile>[];
    List<CommercialVenue> liveAllVenues = const <CommercialVenue>[];
    List<LocationMoveRequest> liveMoveRequests = const <LocationMoveRequest>[];
    List<PromoCouponRecord> liveCoupons = const <PromoCouponRecord>[];
    List<DisputeTicket> liveDisputes = const <DisputeTicket>[];

    if (isStaffAdmin && !_isPreviewMode && isUserActive) {
      final canApprove =
          _adminService.hasActivePermission(user.uid, AbePermissions.techsApprove);
      final canVouchers =
          _adminService.hasActivePermission(user.uid, AbePermissions.vouchersManage);
      final canDisputes = _adminService.hasActivePermission(
            user.uid,
            AbePermissions.disputesView,
          ) ||
          _adminService.hasActivePermission(
            user.uid,
            AbePermissions.disputesResolve,
          );
      final adminResults = await Future.wait<Object?>(<Future<Object?>>[
        backend.loadTechProfiles(),
        backend.loadAllCommercialVenues(),
        canApprove
            ? backend.loadLocationMoveRequests()
            : Future<List<LocationMoveRequest>>.value(
                const <LocationMoveRequest>[],
              ),
        canVouchers
            ? backend.loadVouchers()
            : Future<List<PromoCouponRecord>>.value(const <PromoCouponRecord>[]),
        canDisputes
            ? backend.loadDisputeTickets()
            : Future<List<DisputeTicket>>.value(const <DisputeTicket>[]),
      ]);
      if (!mounted) return;
      liveArtists = adminResults[0] as List<TechProfile>;
      liveAllVenues = adminResults[1] as List<CommercialVenue>;
      liveMoveRequests = adminResults[2] as List<LocationMoveRequest>;
      liveCoupons = adminResults[3] as List<PromoCouponRecord>;
      liveDisputes = adminResults[4] as List<DisputeTicket>;
    }

    final effectiveVerifiedVenues = liveAllVenues.isNotEmpty
        ? liveAllVenues.where((v) => v.isVerified).toList()
        : liveVerifiedVenues;

    final liveBookings = await backend.loadUserBookings(
      uid: user.uid,
      knownLooks: liveLooks,
      knownVenues: effectiveVerifiedVenues,
      defaultClientName: resolvedName,
    );
    if (!mounted) return;

    setState(() {
      if (profile != null) {
        final reminders = profile['bookingRemindersEnabled'];
        _userFullName = resolvedName;
        _userEmail = resolvedEmail;
        _activeCityFilter = resolvedCity;
        if (reminders is bool) _bookingRemindersEnabled = reminders;

        if (isStaffAdmin && !_isPreviewMode) {
          _activeRole = AbeAppRole.admin;
          _signedInStaffUid = user.uid;
          _signedInStaffUacGroup = roleCode!;
          _signedInStaffIsActive = isUserActive;
        } else {
          _signedInStaffUid = null;
          _signedInStaffUacGroup = AbeUacGroupId.superAdmin.code;
          _signedInStaffIsActive = true;
          if (roleCode == 'tech') {
            _activeRole = AbeAppRole.tech;
          } else if ((roleCode == 'salon_partner' ||
                  roleCode == 'salonPartner') &&
              !_isPreviewMode) {
            _activeRole = AbeAppRole.salonPartner;
          } else if (roleCode == 'client') {
            _activeRole = AbeAppRole.client;
          }
        }
      }
      if (!_userToggledDemoModeLocally) {
        _useDemoFallback = remoteDemoFallback;
      }
      _liveLooks = liveLooks;
      _liveVenues = effectiveVerifiedVenues;
      _liveAllVenues = liveAllVenues;
      _liveArtists = liveArtists;
      _liveMoveRequests = liveMoveRequests;
      _liveCoupons = liveCoupons;
      _liveDisputes = liveDisputes;
      _liveBookings = liveBookings;
      _applyHydratedData();
    });

    CrashReportingService.instance.setUserIdentifier(user.uid);
    PushNotificationService.instance.syncTokenForUser(
      uid: user.uid,
      bookingRemindersEnabled: _bookingRemindersEnabled,
    );
  }

  void _applyHydratedData() {
    _repository.hydrateFromBackend(
      liveItems: _liveLooks,
      liveVenues: _liveVenues,
      fallbackToDemoSeed: _useDemoFallback,
    );
    _adminService.hydrateFounderConsoleData(
      liveArtists: _liveArtists,
      liveVenues: _liveAllVenues,
      liveMoveRequests: _liveMoveRequests,
      liveCoupons: _liveCoupons,
      fallbackToDemoSeed: _useDemoFallback,
      disputeService: _disputeService,
      liveDisputes: _liveDisputes,
    );
    _catalogVersion++;
    if (_liveBookings.isNotEmpty) {
      _bookings = List<ActiveBookingSummary>.of(_liveBookings);
      _focusedBooking = _bookings.first;
    } else if (_useDemoFallback) {
      _bookings = <ActiveBookingSummary>[_demoSeedBooking];
      _focusedBooking = _demoSeedBooking;
    } else {
      _bookings = <ActiveBookingSummary>[];
    }
  }

  TechAvailabilitySchedule _buildDefaultTechSchedule() {
    final hours = <int, DayWorkingHours>{};
    for (int day = DateTime.monday; day <= DateTime.saturday; day++) {
      hours[day] = DayWorkingHours(
        weekday: day,
        isWorkingDay: true,
        workingWindow: TimeRange(startMinutes: 9 * 60, endMinutes: 17 * 60),
      );
    }
    hours[DateTime.sunday] = DayWorkingHours(
      weekday: DateTime.sunday,
      isWorkingDay: false,
    );
    return TechAvailabilitySchedule(
      techId: 'tech_cpt_01',
      weeklyHours: hours,
    );
  }

  BookingVenueSelection _venueSelectionFor(VisualContractItem item) {
    final bool isPartner = item.venueType == CommercialVenueType.partnerSalon;
    CommercialVenue? matchedVenue;
    for (final v in _repository.verifiedVenues) {
      if (v.id == item.venueId) {
        matchedVenue = v;
        break;
      }
    }
    final venue = matchedVenue ??
        CommercialVenue(
          id: item.venueId,
          name: item.venueName,
          city: item.city,
          suburb: item.city == 'CPT' ? 'Sea Point' : 'Rosebank',
          address: item.city == 'CPT'
              ? '120 Main Road, Sea Point, Cape Town'
              : '24 Cradock Avenue, Rosebank, Johannesburg',
          type: item.venueType,
          isVerified: true,
        );
    return BookingVenueSelection(
      venueType: isPartner
          ? BookingVenueType.partnerSalonChair
          : BookingVenueType.verifiedStudio,
      verifiedStudioId: isPartner ? null : item.venueId,
      partnerSalonChairSlotId: isPartner ? 'chair_slot_${item.venueId}' : null,
      venue: venue,
    );
  }

  void _openOverlay(_AbeOverlayRoute route) {
    setState(() {
      _overlayRoute = route;
    });
  }

  void _closeOverlay() {
    setState(() {
      _overlayRoute = null;
    });
  }

  void _switchRole(AbeAppRole role) {
    if (_isPreviewMode &&
        (role == AbeAppRole.salonPartner || role == AbeAppRole.admin)) {
      return;
    }
    setState(() {
      _activeRole = role;
      _overlayRoute = null;
      _clientTabIndex = 0;
      _techTabIndex = 0;
      _salonTabIndex = 0;
      _adminTabIndex = 0;
    });
  }

  void _updateBooking(ActiveBookingSummary updated) {
    _bookings = _bookings
        .map((b) => b.bookingId == updated.bookingId ? updated : b)
        .toList();
    if (_focusedBooking.bookingId == updated.bookingId) {
      _focusedBooking = updated;
    }
  }

  void _handleClientLateCancel(ActiveBookingSummary booking) {
    if (booking.stage != BookingLifecycleStage.confirmed) {
      return;
    }
    final outcome = _walletService.processCancellationSplit(
      bookingId: booking.bookingId,
      clientId: 'client_demo_01',
      techId: booking.techId,
      paidAmountCents: booking.totalPriceZar * 100,
      cancelledByTech: false,
      isUnder24HoursNotice: booking.isWithin24Hours,
      idempotencyKey: 'client_late_cancel_${booking.bookingId}',
    );
    FirebaseBackendService.instance.updateBookingStatus(
      bookingId: booking.bookingId,
      status: 'cancelled_by_client',
    );
    setState(() {
      _updateBooking(
        booking.copyWith(
          stage: BookingLifecycleStage.cancelledByClient,
          statusNote: outcome.message,
        ),
      );
    });
  }

  void _handleTechCancel(ActiveBookingSummary booking) {
    if (booking.stage != BookingLifecycleStage.confirmed) {
      return;
    }
    _walletService.processCancellationSplit(
      bookingId: booking.bookingId,
      clientId: 'client_demo_01',
      techId: booking.techId,
      paidAmountCents: booking.totalPriceZar * 100,
      cancelledByTech: true,
      idempotencyKey: 'tech_cancel_${booking.bookingId}',
    );
    FirebaseBackendService.instance.updateBookingStatus(
      bookingId: booking.bookingId,
      status: 'cancelled_by_tech',
    );
    setState(() {
      _techCancellationsLast90Days++;
      _updateBooking(
        booking.copyWith(
          stage: BookingLifecycleStage.cancelledByTech,
          statusNote: 'Cancelled by artist.',
        ),
      );
    });
  }

  void _handleClientDispute(ActiveBookingSummary booking, String reason) {
    setState(() {
      _updateBooking(
        booking.copyWith(
          statusNote: 'Dispute submitted for review: $reason',
        ),
      );
    });
  }

  List<Widget> _devSwitchActions(BuildContext context) {
    return <Widget>[
      IconButton(
        key: const Key('dev_switch_view_button'),
        tooltip: 'Switch View (Testing)',
        icon: const Icon(
          Icons.swap_horiz_rounded,
          color: BrandConfig.roseDark,
        ),
        onPressed: () {
          showModalBottomSheet<void>(
            context: context,
            isScrollControlled: true,
            backgroundColor: BrandConfig.bgCream,
            shape: const RoundedRectangleBorder(
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            builder: (sheetContext) {
              return SizedBox(
                height: MediaQuery.sizeOf(sheetContext).height * 0.72,
                child: DevRoleSwitcherScreen(
                  activeRole: _activeRole,
                  previewMode: _isPreviewMode,
                  useDemoFallback: _useDemoFallback,
                  onDemoFallbackChanged: (enabled) {
                    Navigator.of(sheetContext).pop();
                    setState(() {
                      _userToggledDemoModeLocally = true;
                      _useDemoFallback = enabled;
                      _applyHydratedData();
                    });
                    if (_signedInStaffUid != null &&
                        (_adminService.hasActivePermission(
                              _signedInStaffUid!,
                              AbePermissions.uacManageRoles,
                            ) ||
                            _adminService.hasActivePermission(
                              _signedInStaffUid!,
                              AbePermissions.techsApprove,
                            ))) {
                      FirebaseBackendService.instance.saveGlobalDemoFallback(
                        useDemoSeedFallback: enabled,
                        updatedBy: _signedInStaffUid,
                      );
                    }
                  },
                  onRoleSelected: (role) {
                    Navigator.of(sheetContext).pop();
                    _switchRole(role);
                  },
                ),
              );
            },
          );
        },
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final Widget activeContent = _overlayRoute != null
        ? _buildOverlayScreen(_overlayRoute!)
        : _buildRoleShell();

    return MaterialApp(
      title: BrandConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AbeTheme.lightTheme,
      home: AnimatedSwitcher(
        duration: const Duration(milliseconds: 420),
        child: _showingSplash
            ? GlossitSplashScreen(
                key: const ValueKey<String>('glossit_launch_splash'),
                onFinished: () {
                  if (!mounted) return;
                  setState(() => _showingSplash = false);
                },
              )
            : KeyedSubtree(
                key: const ValueKey<String>('glossit_app_shell'),
                child: activeContent,
              ),
      ),
    );
  }

  Widget _buildRoleShell() {
    switch (_activeRole) {
      case AbeAppRole.client:
        return _buildClientShell();
      case AbeAppRole.tech:
        return _buildTechShell();
      case AbeAppRole.salonPartner:
        return _buildSalonPartnerShell();
      case AbeAppRole.admin:
        return _buildAdminShell();
    }
  }

  Widget _buildClientShell() {
    return Builder(
      builder: (shellContext) {
        final devActions = _devSwitchActions(shellContext);
        final List<Widget> pages = <Widget>[
          DiscoveryFeedScreen(
            key: ValueKey<String>('feed_${_activeCityFilter}_$_catalogVersion'),
            initialCityFilter: _activeCityFilter,
            seedItems: _repository.items,
            verifiedVenues: _repository.verifiedVenues,
            appBarActions: devActions,
            onCityAutoDetected: (detectedCity) {
              if (!_hasAutoDetectedCity && _activeCityFilter != detectedCity) {
                setState(() {
                  _hasAutoDetectedCity = true;
                  _activeCityFilter = detectedCity;
                });
              } else {
                _hasAutoDetectedCity = true;
              }
            },
            onOpenAuthOrSwitchRole: () =>
                _openOverlay(_AbeOverlayRoute.welcomeAuth),
            onSelectContract: (contract) {
              setState(() {
                _selectedContract = contract;
                _selectedSlotLabel = null;
                _selectedVenueName = null;
                _overlayRoute = _AbeOverlayRoute.visualContractDetail;
              });
            },
          ),
          ClientBookingsScreen(
            bookings: _bookings,
            onBrowseLooks: () => setState(() => _clientTabIndex = 0),
            onOpenWallet: () => setState(() => _clientTabIndex = 2),
            onClientLateCancel: _handleClientLateCancel,
            onSubmitDispute: _handleClientDispute,
            appBarActions: devActions,
          ),
          ClientWalletScreen(
            clientId: 'client_demo_01',
            walletService: _walletService,
            onBrowseLooks: () => setState(() => _clientTabIndex = 0),
            appBarActions: devActions,
          ),
          _buildProfileScreen(appBarActions: devActions),
        ];

        return Scaffold(
          backgroundColor: BrandConfig.bgCream,
          body: pages[_clientTabIndex],
          bottomNavigationBar: _AbeBottomNavBar(
            key: const Key('client_bottom_nav'),
            selectedIndex: _clientTabIndex,
            onDestinationSelected: (index) =>
                setState(() => _clientTabIndex = index),
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.grid_view_outlined),
                selectedIcon: Icon(Icons.grid_view_rounded),
                label: 'Explore',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_today_outlined),
                selectedIcon: Icon(Icons.calendar_today_rounded),
                label: 'Bookings',
              ),
              NavigationDestination(
                icon: Icon(Icons.account_balance_wallet_outlined),
                selectedIcon: Icon(Icons.account_balance_wallet_rounded),
                label: 'Wallet',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildTechShell() {
    return Builder(
      builder: (shellContext) {
        final devActions = _devSwitchActions(shellContext);
        final List<Widget> pages = <Widget>[
          NailTechDashboardScreen(
            snapshot: TechDashboardSnapshot.demo(),
            onOpenCalendarSetup: () => setState(() => _techTabIndex = 1),
            onOpenPortfolioUpload: () => setState(() => _techTabIndex = 2),
            appBarActions: devActions,
          ),
          TechJobsScreen(
            bookings: _bookings,
            cancellationsLast90Days: _techCancellationsLast90Days,
            appBarActions: devActions,
            onStartAppointment: (booking) {
              setState(() {
                _focusedBooking = booking;
                _overlayRoute = _AbeOverlayRoute.techStartAppointment;
              });
            },
            onCompleteAppointment: (booking) {
              setState(() {
                _focusedBooking = booking;
                _overlayRoute = _AbeOverlayRoute.techCompleteAppointment;
              });
            },
            onTechCancelBooking: _handleTechCancel,
          ),
          TechPortfolioUploadScreen(
            repository: _repository,
            techId:
                FirebaseBackendService.instance.currentUser?.uid ?? 'tech_cpt_01',
            techDisplayName: _userFullName,
            techTierBadge: FirebaseBackendService.instance.currentUser != null
                ? TechTierBadge.rising
                : TechTierBadge.certifiedPro,
            initialCity: _activeCityFilter == 'JHB' ? 'JHB' : 'CPT',
            appBarActions: devActions,
            onContractPublished: (createdContract) {
              FirebaseBackendService.instance.savePublishedLook(createdContract);
              setState(() {
                _liveLooks = <VisualContractItem>[createdContract, ..._liveLooks];
                _catalogVersion++;
                _selectedContract = createdContract;
                _techTabIndex = 0;
              });
            },
          ),
          TechEarningsScreen(
            techId: 'tech_cpt_01',
            walletService: _walletService,
            appBarActions: devActions,
          ),
          _buildProfileScreen(appBarActions: devActions),
        ];

        return Scaffold(
          backgroundColor: BrandConfig.bgCream,
          body: pages[_techTabIndex],
          bottomNavigationBar: _AbeBottomNavBar(
            key: const Key('tech_bottom_nav'),
            selectedIndex: _techTabIndex,
            onDestinationSelected: (index) =>
                setState(() => _techTabIndex = index),
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.home_outlined),
                selectedIcon: Icon(Icons.home_rounded),
                label: 'Home',
              ),
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Calendar',
              ),
              NavigationDestination(
                icon: Icon(Icons.add_a_photo_outlined),
                selectedIcon: Icon(Icons.add_a_photo_rounded),
                label: 'My Looks',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Earnings',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildSalonPartnerShell() {
    return Builder(
      builder: (shellContext) {
        final devActions = _devSwitchActions(shellContext);
        final List<Widget> pages = <Widget>[
          SalonPartnerPortalScreen(
            portalService: _salonPortalService,
            workspace: _salonWorkspace,
            initialCity: _activeCityFilter,
            appBarActions: devActions,
          ),
          SalonEarningsScreen(
            workspace: _salonWorkspace,
            appBarActions: devActions,
          ),
          SalonSettingsScreen(
            workspace: _salonWorkspace,
            onWorkspaceChanged: () => setState(() {}),
            onOpenAuth: () => _openOverlay(_AbeOverlayRoute.welcomeAuth),
            appBarActions: devActions,
          ),
        ];

        return Scaffold(
          backgroundColor: BrandConfig.bgCream,
          body: pages[_salonTabIndex],
          bottomNavigationBar: _AbeBottomNavBar(
            key: const Key('salon_bottom_nav'),
            selectedIndex: _salonTabIndex,
            onDestinationSelected: (index) =>
                setState(() => _salonTabIndex = index),
            destinations: const <NavigationDestination>[
              NavigationDestination(
                icon: Icon(Icons.calendar_month_outlined),
                selectedIcon: Icon(Icons.calendar_month_rounded),
                label: 'Calendar',
              ),
              NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long_rounded),
                label: 'Earnings',
              ),
              NavigationDestination(
                icon: Icon(Icons.person_outline_rounded),
                selectedIcon: Icon(Icons.person_rounded),
                label: 'Profile',
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildAdminShell() {
    final adminActorId = _signedInStaffUid ?? 'admin_rio';
    final adminActorGroup = _signedInStaffUid != null
        ? _signedInStaffUacGroup
        : AbeUacGroupId.superAdmin.code;
    final disputeActorId = _signedInStaffUid ?? 'staff_support_01';
    final disputeActorGroup = _signedInStaffUid != null
        ? _signedInStaffUacGroup
        : AbeUacGroupId.supportAgent.code;

    return Builder(
      builder: (shellContext) {
        final devActions = _devSwitchActions(shellContext);
        final List<Widget> pages = <Widget>[
          MasterAdminCommandCentreScreen(
            actorId: adminActorId,
            actorUacGroup: adminActorGroup,
            adminService: _adminService,
            disputeService: _disputeService,
            onOpenDisputeQueue: () => setState(() => _adminTabIndex = 1),
            onToggleGlobalDemoMode: (enabled) async {
              final prevFallback = _useDemoFallback;
              setState(() {
                _userToggledDemoModeLocally = true;
                _useDemoFallback = enabled;
                _applyHydratedData();
              });
              final res =
                  await FirebaseBackendService.instance.saveGlobalDemoFallback(
                useDemoSeedFallback: enabled,
                updatedBy: _signedInStaffUid,
              );
              if (!res.success && mounted) {
                setState(() {
                  _useDemoFallback = prevFallback;
                  _applyHydratedData();
                });
              }
              return res;
            },
            onSaveArtist: (artist) async {
              _liveArtists = _upsertByKey(
                _liveArtists,
                artist,
                (a) => a.userId == artist.userId,
              );
              return FirebaseBackendService.instance.saveTechProfile(artist);
            },
            onUpdateArtistSuspension: ({
              required String userId,
              required bool isSuspended,
            }) async {
              _liveArtists = _liveArtists
                  .map(
                    (a) => a.userId == userId
                        ? a.copyWith(isSuspended: isSuspended)
                        : a,
                  )
                  .toList();
              return FirebaseBackendService.instance.updateTechSuspension(
                userId: userId,
                isSuspended: isSuspended,
                updateUserIsActive: _adminService.hasActivePermission(
                  adminActorId,
                  AbePermissions.uacManageRoles,
                ),
              );
            },
            onResolveLocationMove: (resolved) async {
              _liveMoveRequests = _upsertByKey(
                _liveMoveRequests,
                resolved,
                (r) => r.id == resolved.id,
              );
              if (resolved.status == 'approved') {
                _liveArtists = _liveArtists
                    .map(
                      (a) => a.userId == resolved.techId
                          ? a.copyWith(
                              verifiedStudioId: resolved.toVenueId,
                              city: resolved.city,
                            )
                          : a,
                    )
                    .toList();
              }
              return FirebaseBackendService.instance.resolveLocationMoveRequest(
                requestId: resolved.id,
                approved: resolved.status == 'approved',
                reviewerId: adminActorId,
                techId: resolved.techId,
                toVenueId: resolved.toVenueId,
                city: resolved.city,
              );
            },
            onSaveVenue: (venue) async {
              _liveAllVenues = _upsertByKey(
                _liveAllVenues,
                venue,
                (v) => v.id == venue.id,
              );
              final verified =
                  _adminService.venues.where((v) => v.isVerified).toList();
              setState(() {
                _liveVenues = verified;
                _repository.hydrateFromBackend(
                  liveItems: _liveLooks,
                  liveVenues: verified,
                  fallbackToDemoSeed: _useDemoFallback,
                );
                _catalogVersion++;
              });
              return FirebaseBackendService.instance.saveCommercialVenue(venue);
            },
            onSaveCoupon: (coupon) async {
              _liveCoupons = _upsertByKey(
                _liveCoupons,
                coupon,
                (c) => c.id == coupon.id,
              );
              return FirebaseBackendService.instance.saveVoucher(coupon);
            },
            onSetCouponActive: ({
              required String voucherId,
              required bool isActive,
            }) async {
              _liveCoupons = _liveCoupons
                  .map(
                    (c) => c.id == voucherId ? c.copyWith(isActive: isActive) : c,
                  )
                  .toList();
              return FirebaseBackendService.instance.setVoucherActive(
                voucherId: voucherId,
                isActive: isActive,
              );
            },
            onResolveDispute: ({
              required DisputeTicket ticket,
              required String bookingStatus,
            }) async {
              _liveDisputes = _upsertByKey(
                _liveDisputes,
                ticket,
                (d) => d.id == ticket.id,
              );
              return FirebaseBackendService.instance.resolveDisputeTicket(
                ticketId: ticket.id,
                status: ticket.status,
                resolutionNotes: ticket.resolutionNotes ?? '',
                bookingId: ticket.bookingId,
                bookingStatus: bookingStatus,
              );
            },
            onAuditLog: (log) =>
                FirebaseBackendService.instance.appendStaffAuditLog(log),
            appBarActions: devActions,
          ),
          DisputeSupportQueueScreen(
            actorId: disputeActorId,
            actorUacGroup: disputeActorGroup,
            actorIsActive: _signedInStaffIsActive,
            disputeService: _disputeService,
            appBarActions: devActions,
          ),
          _buildProfileScreen(appBarActions: devActions),
        ];

        return LayoutBuilder(
          builder: (context, constraints) {
            final bool useRail = constraints.maxWidth >= 840;
            if (useRail) {
              return Scaffold(
                backgroundColor: BrandConfig.bgCream,
                body: Row(
                  children: <Widget>[
                    NavigationRail(
                      key: const Key('admin_nav_rail'),
                      backgroundColor: BrandConfig.surfaceCard,
                      indicatorColor: BrandConfig.blushSoft,
                      selectedIndex: _adminTabIndex,
                      labelType: NavigationRailLabelType.all,
                      onDestinationSelected: (index) =>
                          setState(() => _adminTabIndex = index),
                      destinations: const <NavigationRailDestination>[
                        NavigationRailDestination(
                          icon: Icon(Icons.admin_panel_settings_outlined),
                          selectedIcon: Icon(Icons.admin_panel_settings_rounded),
                          label: Text('Overview'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.support_agent_outlined),
                          selectedIcon: Icon(Icons.support_agent_rounded),
                          label: Text('Disputes'),
                        ),
                        NavigationRailDestination(
                          icon: Icon(Icons.person_outline_rounded),
                          selectedIcon: Icon(Icons.person_rounded),
                          label: Text('Profile'),
                        ),
                      ],
                    ),
                    const VerticalDivider(
                      width: 1,
                      thickness: 1,
                      color: BrandConfig.borderWarm,
                    ),
                    Expanded(child: pages[_adminTabIndex]),
                  ],
                ),
              );
            }

            return Scaffold(
              backgroundColor: BrandConfig.bgCream,
              body: pages[_adminTabIndex],
              bottomNavigationBar: _AbeBottomNavBar(
                key: const Key('admin_bottom_nav'),
                selectedIndex: _adminTabIndex,
                onDestinationSelected: (index) =>
                    setState(() => _adminTabIndex = index),
                destinations: const <NavigationDestination>[
                  NavigationDestination(
                    icon: Icon(Icons.admin_panel_settings_outlined),
                    selectedIcon: Icon(Icons.admin_panel_settings_rounded),
                    label: 'Overview',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.support_agent_outlined),
                    selectedIcon: Icon(Icons.support_agent_rounded),
                    label: 'Disputes',
                  ),
                  NavigationDestination(
                    icon: Icon(Icons.person_outline_rounded),
                    selectedIcon: Icon(Icons.person_rounded),
                    label: 'Profile',
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  static List<T> _upsertByKey<T>(
    List<T> source,
    T item,
    bool Function(T existing) matches,
  ) {
    final next = List<T>.of(source);
    final idx = next.indexWhere(matches);
    if (idx >= 0) {
      next[idx] = item;
    } else {
      next.add(item);
    }
    return next;
  }

  Widget _buildProfileScreen({List<Widget>? appBarActions}) {
    return AccountProfileScreen(
      userFullName: _userFullName,
      userEmail: _userEmail,
      activeCityFilter: _activeCityFilter,
      activeRole: _activeRole,
      previewMode: _isPreviewMode,
      verifiedVenues: _repository.verifiedVenues,
      onSubmitLocationMoveRequest: ({
        required String toVenueId,
        required String toVenueName,
        required String city,
        String? reason,
      }) async {
        final techId =
            FirebaseBackendService.instance.currentUser?.uid ?? 'tech_cpt_01';
        String fromVenueName = 'Verified Studio';
        for (final artist in _adminService.artists) {
          if (artist.userId == techId) {
            for (final v in _adminService.venues) {
              if (v.id == artist.verifiedStudioId) {
                fromVenueName = v.name;
                break;
              }
            }
            break;
          }
        }
        final request = LocationMoveRequest(
          id: 'loc_req_${DateTime.now().millisecondsSinceEpoch}',
          techId: techId,
          techName: _userFullName,
          fromVenueName: fromVenueName,
          toVenueId: toVenueId,
          toVenueName: toVenueName,
          city: city,
          reason: reason,
          createdAtIso: DateTime.now().toUtc().toIso8601String(),
        );
        _adminService.submitLocationMoveRequest(request);
        _liveMoveRequests = _upsertByKey(
          _liveMoveRequests,
          request,
          (r) => r.id == request.id,
        );
        final res =
            await FirebaseBackendService.instance.submitLocationMoveRequest(
          request: request,
        );
        return res.success;
      },
      onCityChanged: (city) => setState(() => _activeCityFilter = city),
      onRoleSelected: _switchRole,
      initialBookingRemindersEnabled: _bookingRemindersEnabled,
      onBookingRemindersChanged: (enabled) {
        setState(() => _bookingRemindersEnabled = enabled);
        final uid = FirebaseBackendService.instance.currentUser?.uid;
        if (uid != null) {
          PushNotificationService.instance.syncTokenForUser(
            uid: uid,
            bookingRemindersEnabled: enabled,
          );
        }
      },
      onOpenAuth: () {
        final uid = FirebaseBackendService.instance.currentUser?.uid;
        CrashReportingService.instance.setUserIdentifier('');
        PushNotificationService.instance
            .clearTokenForUser(uid)
            .whenComplete(() => FirebaseBackendService.instance.signOut());
        setState(() {
          _signedInStaffUid = null;
          _signedInStaffUacGroup = AbeUacGroupId.superAdmin.code;
          _signedInStaffIsActive = true;
          _liveArtists = const <TechProfile>[];
          _liveAllVenues = const <CommercialVenue>[];
          _liveMoveRequests = const <LocationMoveRequest>[];
          _liveCoupons = const <PromoCouponRecord>[];
          _liveDisputes = const <DisputeTicket>[];
          _liveBookings = const <ActiveBookingSummary>[];
          _applyHydratedData();
        });
        _openOverlay(_AbeOverlayRoute.welcomeAuth);
      },
      onAccountDeleted: () {
        setState(() {
          _userFullName = 'Aqeelah';
          _userEmail = 'aqeelah@abe.co.za';
          _activeRole = AbeAppRole.client;
          _clientTabIndex = 0;
          _signedInStaffUid = null;
          _signedInStaffUacGroup = AbeUacGroupId.superAdmin.code;
          _signedInStaffIsActive = true;
          _liveArtists = const <TechProfile>[];
          _liveAllVenues = const <CommercialVenue>[];
          _liveMoveRequests = const <LocationMoveRequest>[];
          _liveCoupons = const <PromoCouponRecord>[];
          _liveDisputes = const <DisputeTicket>[];
          _liveBookings = const <ActiveBookingSummary>[];
          _applyHydratedData();
          _overlayRoute = _AbeOverlayRoute.welcomeAuth;
        });
      },
      appBarActions: appBarActions,
      onUpdateProfile: (fullName, email) {
        setState(() {
          _userFullName = fullName;
          _userEmail = email;
        });
        final uid = FirebaseBackendService.instance.currentUser?.uid;
        if (uid != null && _activeRole != AbeAppRole.admin) {
          FirebaseBackendService.instance.saveUserProfile(
            uid: uid,
            fullName: fullName,
            email: email,
            roleCode: _activeRole.name,
            city: _activeCityFilter,
          );
        }
      },
    );
  }

  Widget _buildOverlayScreen(_AbeOverlayRoute route) {
    final activeContract = _selectedContract ??
        (_repository.items.isNotEmpty
            ? _repository.items.first
            : DiscoveryFeedScreen.buildDefaultSeedCatalog().first);

    switch (route) {
      case _AbeOverlayRoute.welcomeAuth:
        return WelcomeAuthScreen(
          onAuthenticated: ({
            required String fullName,
            required String email,
            required bool isNewRegistration,
            required AbeUacGroupId selectedRole,
          }) {
            setState(() {
              _userFullName = fullName;
              _userEmail = email;
              _pendingOnboardingRole = selectedRole;
              _overlayRoute =
                  isNewRegistration ? _AbeOverlayRoute.onboarding : null;
            });
            if (!isNewRegistration) {
              _hydrateSignedInUser();
            }
          },
          onBrowseFeedDirectly: _closeOverlay,
        );
      case _AbeOverlayRoute.onboarding:
        return RoleCityOnboardingScreen(
          userFullName: _userFullName,
          userEmail: _userEmail,
          initialRole: _pendingOnboardingRole,
          onCompleted: ({
            required String selectedCity,
            required AbeUacGroupId selectedRole,
            String? commercialVenueName,
            List<String> selectedPartnerVenues = const <String>[],
          }) {
            final uid = FirebaseBackendService.instance.currentUser?.uid;
            if (uid != null) {
              FirebaseBackendService.instance
                  .saveUserProfile(
                    uid: uid,
                    fullName: _userFullName,
                    email: _userEmail,
                    roleCode: selectedRole.name,
                    city: selectedCity,
                  )
                  .then((_) => _hydrateSignedInUser());
            }
            setState(() {
              _activeCityFilter = selectedCity;
              _overlayRoute = null;
              if (selectedRole == AbeUacGroupId.tech) {
                _activeRole = AbeAppRole.tech;
                _techTabIndex = 0;
              } else if (selectedRole == AbeUacGroupId.salonPartner &&
                  !_isPreviewMode) {
                _activeRole = AbeAppRole.salonPartner;
                _salonTabIndex = 0;
              } else {
                _activeRole = AbeAppRole.client;
                _clientTabIndex = 0;
              }
            });
          },
        );
      case _AbeOverlayRoute.visualContractDetail:
        final approvedVenues = activeContract.venueType ==
                CommercialVenueType.partnerSalon
            ? <String>[
                activeContract.venueName,
                activeContract.city == 'JHB'
                    ? 'Rosebank Nail Atelier'
                    : 'Studio Glow (Green Point)',
              ]
            : <String>[activeContract.venueName];
        return VisualContractDetailScreen(
          key: ValueKey<String>('detail_${activeContract.id}'),
          contract: activeContract,
          techSchedule: _techSchedule,
          approvedVenues: approvedVenues,
          onBack: _closeOverlay,
          onConfirmBooking: (quote) {
            setState(() {
              _selectedQuote = quote;
              _overlayRoute = _AbeOverlayRoute.checkoutPayment;
            });
          },
          onConfirmBookingWithSlot: (quote, slot, venueName) {
            setState(() {
              _selectedQuote = quote;
              _selectedSlotLabel =
                  '${TechAvailabilitySchedule.dateKey(slot.startTime)} • ${slot.formattedRange}';
              _selectedVenueName = venueName;
              _overlayRoute = _AbeOverlayRoute.checkoutPayment;
            });
          },
        );
      case _AbeOverlayRoute.checkoutPayment:
        final quote = _selectedQuote ??
            BookingPriceQuote(
              basePriceZar: activeContract.basePriceZar,
              baseDurationMinutes: activeContract.baseDurationMinutes,
              modifiersPriceZar: 0,
              modifiersDurationMinutes: 0,
              subtotalPriceZar: activeContract.basePriceZar,
              voucherDiscountZar: 0,
              totalPayableZar: activeContract.basePriceZar,
              totalDurationMinutes: activeContract.baseDurationMinutes,
              platformFeeZar: (activeContract.basePriceZar * 0.15).round(),
              techNetPayoutZar: activeContract.basePriceZar -
                  (activeContract.basePriceZar * 0.15).round(),
              selectedLineItems: const [],
            );
        final nextBookingId =
            'bk_demo_${_bookingCounter.toString().padLeft(2, '0')}';
        return CheckoutPaymentScreen(
          bookingId: nextBookingId,
          clientId: 'client_demo_01',
          clientEmail: _userEmail,
          contract: activeContract,
          quote: quote,
          venueSelection: _venueSelectionFor(activeContract),
          paymentService: _paymentService,
          onBack: () => _openOverlay(_AbeOverlayRoute.visualContractDetail),
          onCheckoutConfirmed: (receipt) {
            final pinRecord = _startLockService.getPinForClient(
              bookingId: receipt.bookingId,
              requesterId: 'client_demo_01',
            );
            final isPartner =
                activeContract.venueType == CommercialVenueType.partnerSalon;
            final newSummary = ActiveBookingSummary(
              bookingId: receipt.bookingId,
              lookTitle: activeContract.title,
              techId: activeContract.techId,
              techName: activeContract.techDisplayName,
              clientName: _userFullName,
              venueName: _selectedVenueName ?? activeContract.venueName,
              city: activeContract.city,
              totalPriceZar: quote.totalPayableZar,
              durationMinutes: quote.totalDurationMinutes,
              clientStartPin: pinRecord.pinCode,
              scheduledLabel: _selectedSlotLabel ?? 'Upcoming Studio Slot',
              isPartnerChair: isPartner,
              chairFeeZar: isPartner ? 70 : 0,
              salonHouseNote: isPartner
                  ? 'Check in at reception; free parking behind the building.'
                  : null,
            );
            final venueSelection = _venueSelectionFor(activeContract);
            final firestoreClientId =
                FirebaseBackendService.instance.currentUser?.uid ??
                    'client_demo_01';
            final bookingPayload = ValidatedBookingPayload(
              id: receipt.bookingId,
              clientId: firestoreClientId,
              techId: activeContract.techId,
              visualContractItemId: activeContract.id,
              venueType: venueSelection.venueType,
              venueId: venueSelection.venue.id,
              verifiedStudioId: venueSelection.verifiedStudioId,
              partnerSalonChairSlotId: venueSelection.partnerSalonChairSlotId,
              city: activeContract.city,
              status: 'confirmed',
              totalPriceZar: quote.totalPayableZar,
              totalDurationMinutes: quote.totalDurationMinutes,
              scheduledAtIso: DateTime.now().toUtc().toIso8601String(),
              selectedModifierIds: quote.selectedLineItems
                  .map((item) => item.modifier.id)
                  .toList(growable: false),
            );
            FirebaseBackendService.instance.saveBookingPayload(
              bookingPayload,
              venueName: _selectedVenueName ?? activeContract.venueName,
              venueAddress: venueSelection.venue.address,
            );
            setState(() {
              _bookingCounter++;
              _liveBookings = <ActiveBookingSummary>[newSummary, ..._liveBookings];
              _bookings = <ActiveBookingSummary>[newSummary, ..._bookings];
              _focusedBooking = newSummary;
              _activeRole = AbeAppRole.client;
              _clientTabIndex = 1;
              _overlayRoute = null;
            });
          },
        );
      case _AbeOverlayRoute.techPortfolioUpload:
        return TechPortfolioUploadScreen(
          repository: _repository,
          techId:
              FirebaseBackendService.instance.currentUser?.uid ?? 'tech_cpt_01',
          techDisplayName: _userFullName,
          techTierBadge: FirebaseBackendService.instance.currentUser != null
              ? TechTierBadge.rising
              : TechTierBadge.certifiedPro,
          initialCity: _activeCityFilter == 'JHB' ? 'JHB' : 'CPT',
          onBack: _closeOverlay,
          onContractPublished: (createdContract) {
            FirebaseBackendService.instance.savePublishedLook(createdContract);
            setState(() {
              _liveLooks = <VisualContractItem>[createdContract, ..._liveLooks];
              _catalogVersion++;
              _selectedContract = createdContract;
              _overlayRoute = null;
            });
          },
        );
      case _AbeOverlayRoute.techCalendarSetup:
        return TechCalendarSetupScreen(
          initialSchedule: _techSchedule,
          initialCity: _activeCityFilter == 'JHB' ? 'JHB' : 'CPT',
          onCityChanged: (city) => setState(() => _activeCityFilter = city),
          onSave: (updated) {
            setState(() {
              _techSchedule = updated;
              _overlayRoute = null;
            });
          },
          onBack: _closeOverlay,
        );
      case _AbeOverlayRoute.techStartAppointment:
        return TechStartAppointmentScreen(
          bookingId: _focusedBooking.bookingId,
          techId: _focusedBooking.techId,
          clientName: _focusedBooking.clientName,
          lookTitle: _focusedBooking.lookTitle,
          venueName: _focusedBooking.venueName,
          priceZar: _focusedBooking.totalPriceZar,
          durationMinutes: _focusedBooking.durationMinutes,
          lockService: _startLockService,
          requireBiometric: false,
          onBack: _closeOverlay,
          onAppointmentStarted: (_) {
            _completionLockService.setBookingStatus(
              _focusedBooking.bookingId,
              'in_progress',
              techId: _focusedBooking.techId,
            );
            setState(() {
              _updateBooking(
                _focusedBooking.copyWith(
                  stage: BookingLifecycleStage.inProgress,
                ),
              );
              _overlayRoute = _AbeOverlayRoute.techCompleteAppointment;
            });
          },
        );
      case _AbeOverlayRoute.techCompleteAppointment:
        return TechCompleteAppointmentScreen(
          bookingId: _focusedBooking.bookingId,
          techId: _focusedBooking.techId,
          clientName: _focusedBooking.clientName,
          lookTitle: _focusedBooking.lookTitle,
          netEarningsZar: _focusedBooking.totalPriceZar -
              (_focusedBooking.totalPriceZar * 0.15).round(),
          completionService: _completionLockService,
          onBack: _closeOverlay,
          onAppointmentCompleted: (record) {
            final photoUrl = record.completionPhotoUrl;
            if (photoUrl != null &&
                photoUrl.isNotEmpty &&
                !_walletService.isBookingSettled(_focusedBooking.bookingId)) {
              _walletService.recordCompletedBookingSettlement(
                bookingId: _focusedBooking.bookingId,
                techId: _focusedBooking.techId,
                grossAmountCents: _focusedBooking.totalPriceZar * 100,
                completionPhotoUrl: photoUrl,
                idempotencyKey: 'settle_${_focusedBooking.bookingId}',
              );
            }
            setState(() {
              _updateBooking(
                _focusedBooking.copyWith(
                  stage: BookingLifecycleStage.completed,
                  statusNote:
                      'Live completion photo verified. 85% net earnings credited to pending payout ledger.',
                ),
              );
              _overlayRoute = null;
              _techTabIndex = 3;
            });
          },
        );
      case _AbeOverlayRoute.stockUpStore:
        return StockUpStoreAndWarehouseScreen(
          actorId: 'tech_cpt_01',
          actorUacGroup: AbeUacGroupId.tech.code,
          storeService: _storeService,
          onBack: _closeOverlay,
        );
    }
  }
}

class _AbeBottomNavBar extends StatelessWidget {
  const _AbeBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onDestinationSelected,
    required this.destinations,
  });

  final int selectedIndex;
  final ValueChanged<int> onDestinationSelected;
  final List<NavigationDestination> destinations;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: BrandConfig.surfaceCard,
        border: Border(
          top: BorderSide(color: BrandConfig.borderWarm, width: 1),
        ),
      ),
      child: NavigationBar(
        selectedIndex: selectedIndex,
        onDestinationSelected: onDestinationSelected,
        backgroundColor: BrandConfig.surfaceCard,
        indicatorColor: BrandConfig.blushSoft,
        surfaceTintColor: Colors.transparent,
        height: 68,
        destinations: destinations,
      ),
    );
  }
}
