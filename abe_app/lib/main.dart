import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_app_check/firebase_app_check.dart';
import 'package:material_ui/material_ui.dart';

import 'core/config/app_check_and_remote_config_service.dart';
import 'core/config/app_environment.dart';
import 'core/config/brand_config.dart';
import 'core/services/crash_reporting_service.dart';
import 'core/services/firebase_backend_service.dart';
import 'core/services/push_notification_service.dart';
import 'core/theme/abe_theme.dart';
import 'core/uac/uac_permission_matrix.dart';
import 'features/admin/data/admin_firestore_repository.dart';
import 'features/admin/domain/models/cancellation_abuse_model.dart';
import 'features/admin/domain/models/salon_addendum_model.dart';
import 'features/admin/domain/services/admin_command_service.dart';
import 'features/admin/presentation/screens/master_admin_command_centre_screen.dart';
import 'features/auth/domain/models/tech_profile.dart';
import 'features/auth/presentation/screens/role_city_onboarding_screen.dart';
import 'features/auth/presentation/screens/welcome_auth_screen.dart';
import 'features/booking/data/hardware_security_adapters.dart';
import 'features/booking/domain/models/appointment_lock_models.dart';
import 'features/booking/domain/models/booking_modifier.dart';
import 'features/booking/domain/models/booking_venue_models.dart';
import 'features/booking/domain/services/appointment_completion_lock_service.dart';
import 'features/booking/domain/services/appointment_start_lock_service.dart';
import 'features/booking/domain/services/booking_calculator_service.dart';
import 'features/booking/presentation/screens/client_bookings_screen.dart';
import 'features/booking/presentation/screens/tech_complete_appointment_screen.dart';
import 'features/booking/presentation/screens/tech_jobs_screen.dart';
import 'features/booking/presentation/screens/tech_start_appointment_screen.dart';
import 'features/booking/presentation/screens/visual_contract_detail_screen.dart';
import 'features/calendar/domain/models/calendar_models.dart';
import 'features/disputes/domain/models/dispute_and_audit_models.dart';
import 'features/disputes/domain/services/dispute_resolution_service.dart';
import 'features/payment/domain/services/checkout_payment_service.dart';
import 'features/payment/domain/services/payment_gateway_adapter.dart';
import 'features/payment/presentation/screens/checkout_payment_screen.dart';
import 'features/portfolio/data/repositories/visual_contract_repository.dart';
import 'features/portfolio/domain/models/visual_contract_item.dart';
import 'features/portfolio/presentation/screens/discovery_feed_screen.dart';
import 'features/portfolio/presentation/screens/tech_portfolio_upload_screen.dart';
import 'features/profile/domain/services/tier_progression_service.dart';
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
  final envConfig = AbeEnvironmentConfig.fromDartDefines();
  await FirebaseBackendService.instance.initialise(environment: envConfig);
  await CrashReportingService.instance.initialise();
  final appCheckStatus =
      AppCheckAndRemoteConfigService(environment: envConfig).bootstrap();
  if (FirebaseBackendService.instance.isReady &&
      !envConfig.useFirebaseEmulators) {
    try {
      final androidProvider = switch (envConfig.appCheckAndroidProvider) {
        AbeAppCheckAndroidProvider.debug => const AndroidDebugProvider(),
        AbeAppCheckAndroidProvider.playIntegrity =>
          const AndroidPlayIntegrityProvider(),
      };
      final appleProvider = switch (envConfig.appCheckAppleProvider) {
        AbeAppCheckAppleProvider.debug => const AppleDebugProvider(),
        AbeAppCheckAppleProvider.appAttestWithDeviceCheckFallback =>
          const AppleAppAttestWithDeviceCheckFallbackProvider(),
      };
      final WebProvider webProvider = switch (envConfig.appCheckWebProvider) {
        AbeAppCheckWebProvider.debug => WebDebugProvider(),
        AbeAppCheckWebProvider.reCaptchaV3 =>
          envConfig.reCaptchaV3SiteKey.isNotEmpty
              ? ReCaptchaV3Provider(envConfig.reCaptchaV3SiteKey)
              : WebDebugProvider(),
      };
      await FirebaseAppCheck.instance.activate(
        providerAndroid: androidProvider,
        providerApple: appleProvider,
        providerWeb: webProvider,
      );
      await FirebaseAppCheck.instance.setTokenAutoRefreshEnabled(
        appCheckStatus.tokenAutoRefreshEnabled,
      );
    } catch (_) {
      // Missing debug token or offline preview must never crash startup.
    }
  }
  runApp(const AbeApp(showSplash: true));
}

enum _AbeOverlayRoute {
  visualContractDetail,
  checkoutPayment,
  welcomeAuth,
  onboarding,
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
    this.allowDevSwitcher,
    this.envConfigOverride,
    this.bypassAuthForTesting = false,
  });

  /// When true, hides Admin, Warehouse, and Partner Salon views so Aqeelah
  /// can test the Client and Nail Tech experience without backend clutter.
  /// Defaults to `Uri.base.queryParameters['preview'] == 'true'`.
  final bool? previewMode;

  /// Plays the animated Glossit manicure splash screen on initial app launch.
  final bool showSplash;

  /// Enables the temporary role-switcher action; defaults to `ALLOW_DEV_SWITCHER`.
  final bool? allowDevSwitcher;

  /// Optional environment configuration override for deterministic testing.
  final AbeEnvironmentConfig? envConfigOverride;

  /// Allows offline widget tests to enter role shells without Firebase Auth.
  /// Strictly ignored when Firebase is initialised or in production builds.
  final bool bypassAuthForTesting;

  @override
  State<AbeApp> createState() => _AbeAppState();
}

class _AbeAppState extends State<AbeApp> {
  final VisualContractRepository _repository = VisualContractRepository();
  final UacPermissionMatrix _uacMatrix = UacPermissionMatrix();
  final GlobalKey<ScaffoldMessengerState> _scaffoldMessengerKey =
      GlobalKey<ScaffoldMessengerState>();
  late final AbeEnvironmentConfig _defaultEnvConfig;
  AbeEnvironmentConfig get _envConfig =>
      widget.envConfigOverride ?? _defaultEnvConfig;
  late final CloudFunctionsService _cloudFunctions;
  late final AdminFirestoreRepository _adminRepository;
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
  _AbeOverlayRoute? _overlayRoute;

  String _activeCityFilter = 'CPT';
  String _userFullName = '';
  String _userEmail = '';
  String _userPhone = '';
  String _userBio = '';
  bool? _userBankDetailsVerified;
  List<String> _techPreferredVenueIds = const <String>[];
  List<String> _pendingOnboardingPartnerVenueIds = const <String>[];
  List<TechExtraOption> _techDefaultExtras = const <TechExtraOption>[];
  CommercialVenue? _ownedSalonVenue;
  AbeUacGroupId _pendingOnboardingRole = AbeUacGroupId.client;
  VisualContractItem? _selectedContract;
  List<VisualContractItem>? _selectedArtistLooks;
  List<VisualContractItem>? _selectedAllArtistLooks;
  String? _selectedFilterLabel;
  BookingPriceQuote? _selectedQuote;
  String? _selectedSlotLabel;
  String? _selectedVenueName;
  DateTime? _selectedScheduledAtUtc;
  int _selectedChairFeeCents = 0;
  String? _selectedSalonVenueId;
  final Map<String, String> _bookingSalonVenueIds = <String, String>{};
  List<ActiveBookingSummary> _bookings = <ActiveBookingSummary>[];
  ActiveBookingSummary? _focusedBooking;
  ActiveBookingSummary? _demoSeedBooking;
  List<VisualContractItem> _liveLooks = const <VisualContractItem>[];
  List<CommercialVenue> _liveVenues = const <CommercialVenue>[];
  List<CommercialVenue> _liveAllVenues = const <CommercialVenue>[];
  List<TechProfile> _liveArtists = const <TechProfile>[];
  List<LocationMoveRequest> _liveMoveRequests = const <LocationMoveRequest>[];
  List<PromoCouponRecord> _liveCoupons = const <PromoCouponRecord>[];
  List<DisputeTicket> _liveDisputes = const <DisputeTicket>[];
  List<TechOnboardingApplicationRecord> _liveTechApplications =
      const <TechOnboardingApplicationRecord>[];
  List<SalonPartnerApplicationRecord> _liveSalonApplications =
      const <SalonPartnerApplicationRecord>[];
  List<PayoutBatchSummary> _livePayoutBatches = const <PayoutBatchSummary>[];
  List<SupportSecurityAlert> _liveSecurityAlerts =
      const <SupportSecurityAlert>[];
  List<ActiveBookingSummary> _liveBookings = const <ActiveBookingSummary>[];
  bool _isHydrating = false;
  bool _useDemoFallback = false;
  bool _userToggledDemoModeLocally = false;
  bool _isSessionAuthenticated = false;
  bool _hasAutoDetectedCity = false;
  bool _bookingRemindersEnabled = true;
  String? _signedInStaffUid;
  String _signedInStaffUacGroup = AbeUacGroupId.superAdmin.code;
  int _catalogVersion = 0;
  int _bookingCounter = 2;
  int _techCancellationsLast90Days = 0;
  late bool _showingSplash;

  bool get _isPreviewMode =>
      widget.previewMode ??
      (Uri.base.queryParameters['preview']?.toLowerCase() == 'true');

  bool get _allowDevSwitcher =>
      !_envConfig.isProduction &&
      (widget.allowDevSwitcher ?? _envConfig.allowDevSwitcher);

  bool get _bypassAuth =>
      !_envConfig.isProduction &&
      !FirebaseBackendService.instance.isReady &&
      widget.bypassAuthForTesting;

  bool get _requireAuth => !_bypassAuth;

  bool get _isAuthenticated =>
      _bypassAuth ||
      FirebaseBackendService.instance.currentUser != null ||
      _isSessionAuthenticated;

  String get _effectiveClientId =>
      FirebaseBackendService.instance.currentUser?.uid ??
      (_bypassAuth && _useDemoFallback ? 'client_demo_01' : '');

  String get _effectiveTechId =>
      FirebaseBackendService.instance.currentUser?.uid ??
      (_bypassAuth && _useDemoFallback ? 'tech_cpt_01' : '');

  String get _safeClientId =>
      _effectiveClientId.isNotEmpty ? _effectiveClientId : 'guest_client';

  String get _safeTechId =>
      _effectiveTechId.isNotEmpty ? _effectiveTechId : 'guest_tech';

  @override
  void initState() {
    super.initState();
    _showingSplash = widget.showSplash;
    _defaultEnvConfig = AbeEnvironmentConfig.fromDartDefines();
    _cloudFunctions = CloudFunctionsService(
      allowEmulatorUrls: _envConfig.useFirebaseEmulators,
    );
    final backendReady = FirebaseBackendService.instance.isReady;
    _adminRepository = AdminFirestoreRepository(
      callFunction: backendReady ? _cloudFunctions.call : null,
    );
    final hasLiveUser = FirebaseBackendService.instance.currentUser != null;
    _isSessionAuthenticated = hasLiveUser;
    _useDemoFallback = _bypassAuth;
    if (_bypassAuth) {
      _userFullName = 'Aqeelah';
      _userEmail = 'aqeelah@glossit.co.za';
    }
    if (!_isAuthenticated) {
      _overlayRoute = _AbeOverlayRoute.welcomeAuth;
    }

    _walletService = WalletAndLedgerService();
    if (_bypassAuth && !hasLiveUser && _useDemoFallback) {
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
        completionPhotoUrl:
            'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/demo%2Fbk_seed_01.jpg?alt=media',
        idempotencyKey: 'seed_tech_settlement_01',
      );
    }

    _startLockService = AppointmentStartLockService(
      biometricAdapter: LocalAuthBiometricAdapter(),
      remoteVerifyHandler: backendReady
          ? _cloudFunctions.verifyAppointmentStartLock
          : null,
    );
    if (_bypassAuth && _useDemoFallback) {
      final seededContract = _repository.items.first;
      CommercialVenue? seededVenue;
      for (final v in _repository.verifiedVenues) {
        if (v.id == seededContract.venueId) {
          seededVenue = v;
          break;
        }
      }
      final seededPin = _startLockService.generatePinForConfirmedBooking(
        bookingId: 'bk_demo_01',
        clientId: 'client_demo_01',
        techId: seededContract.techId,
      );
      final demoNow = DateTime.now();
      final demoScheduledLocal = DateTime(
        demoNow.year,
        demoNow.month,
        demoNow.day,
        14,
        30,
      );

      _focusedBooking = ActiveBookingSummary(
        bookingId: 'bk_demo_01',
        lookTitle: seededContract.title,
        techId: seededContract.techId,
        techName: seededContract.techDisplayName,
        clientName: 'Zara Naidoo',
        venueName: seededVenue?.name ?? seededContract.venueName,
        city: seededContract.city,
        totalPriceZar: seededContract.basePriceZar,
        durationMinutes: seededContract.baseDurationMinutes,
        clientStartPin: seededPin.pinCode,
        scheduledLabel: 'Today, 14:30',
        scheduledAtUtc: demoScheduledLocal.toUtc(),
        venueId: seededVenue?.id ?? seededContract.venueId,
        venueAddress: seededVenue?.address,
      );
      _demoSeedBooking = _focusedBooking;
      _bookings = <ActiveBookingSummary>[_focusedBooking!];
    } else {
      _bookings = <ActiveBookingSummary>[];
    }

    _completionLockService = AppointmentCompletionLockService(
      cameraAdapter: ImagePickerCameraAdapter(),
      uploadGateway: backendReady
          ? FirebaseStorageCompletionPhotoUploadGateway(
              allowEmulatorUrls: _envConfig.useFirebaseEmulators,
            )
          : SimulatedCompletionPhotoUploadGateway(),
      remoteSettleHandler: backendReady
          ? _cloudFunctions.completeAppointmentAndSettle
          : null,
    );
    _paymentService = CheckoutPaymentService(
      walletService: _walletService,
      startLockService: _startLockService,
      peachAdapter: PeachPaymentsGatewayAdapter(
        entityId: _envConfig.peachEntityId,
        createSessionTransport:
            backendReady ? _cloudFunctions.createCheckoutSession : null,
      ),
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
    _salonWorkspace = _bypassAuth
        ? SalonWorkspaceState()
        : SalonWorkspaceState(
            venueId: '',
            salonName: '',
            city: _activeCityFilter,
            address: '',
            phone: '',
            email: '',
            initialBookings: const <SalonCalendarBooking>[],
          );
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
    if (mounted) {
      setState(() => _isHydrating = true);
    }
    try {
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
      var resolvedPhone = _userPhone;
      var resolvedBio = _userBio;
      String? roleCode;
      bool isUserActive = true;
      bool? resolvedBankVerified;
      if (profile != null) {
        final name =
            ((profile['name'] ?? profile['fullName']) as String?)?.trim();
        if (name != null && name.isNotEmpty) resolvedName = name;
        final email = (profile['email'] as String?)?.trim();
        if (email != null && email.isNotEmpty) resolvedEmail = email;
        final city = (profile['city'] as String?)?.trim();
        if (city == 'CPT' || city == 'JHB') resolvedCity = city!;
        final phone = (profile['phone'] as String?)?.trim();
        if (phone != null) resolvedPhone = phone;
        final bio = (profile['bio'] as String?)?.trim();
        if (bio != null) resolvedBio = bio;
        roleCode =
            ((profile['uacGroupId'] ?? profile['roleCode']) as String?)?.trim();
        final activeFlag = profile['isActive'];
        if (activeFlag is bool) isUserActive = activeFlag;
        final bankFlag = profile['bankDetailsVerified'];
        if (bankFlag is bool) resolvedBankVerified = bankFlag;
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
      List<LocationMoveRequest> liveMoveRequests =
          const <LocationMoveRequest>[];
      List<PromoCouponRecord> liveCoupons = const <PromoCouponRecord>[];
      List<DisputeTicket> liveDisputes = const <DisputeTicket>[];
      List<TechOnboardingApplicationRecord> liveTechApplications =
          const <TechOnboardingApplicationRecord>[];
      List<SalonPartnerApplicationRecord> liveSalonApplications =
          const <SalonPartnerApplicationRecord>[];
      List<PayoutBatchSummary> livePayoutBatches = const <PayoutBatchSummary>[];
      List<SupportSecurityAlert> liveSecurityAlerts =
          const <SupportSecurityAlert>[];

      if (isStaffAdmin && !_isPreviewMode && isUserActive) {
        final canApprove = _adminService.hasActivePermission(
          user.uid,
          AbePermissions.techsApprove,
        );
        final canVouchers = _adminService.hasActivePermission(
          user.uid,
          AbePermissions.vouchersManage,
        );
        final canDisputes = _adminService.hasActivePermission(
              user.uid,
              AbePermissions.disputesView,
            ) ||
            _adminService.hasActivePermission(
              user.uid,
              AbePermissions.disputesResolve,
            );
        final canLedger = _adminService.hasActivePermission(
          user.uid,
          AbePermissions.ledgerExport,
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
              : Future<List<PromoCouponRecord>>.value(
                  const <PromoCouponRecord>[],
                ),
          canDisputes
              ? backend.loadDisputeTickets()
              : Future<List<DisputeTicket>>.value(const <DisputeTicket>[]),
          canApprove
              ? _adminRepository.loadTechOnboardingApplications()
              : Future<List<TechOnboardingApplicationRecord>>.value(
                  const <TechOnboardingApplicationRecord>[],
                ),
          canApprove
              ? _adminRepository.loadSalonPartnerApplications()
              : Future<List<SalonPartnerApplicationRecord>>.value(
                  const <SalonPartnerApplicationRecord>[],
                ),
          canLedger
              ? _adminRepository.loadPayoutBatches()
              : Future<List<PayoutBatchSummary>>.value(
                  const <PayoutBatchSummary>[],
                ),
          canDisputes
              ? _adminRepository.loadSupportSecurityAlerts()
              : Future<List<SupportSecurityAlert>>.value(
                  const <SupportSecurityAlert>[],
                ),
        ]);
        if (!mounted) return;
        liveArtists = adminResults[0] as List<TechProfile>;
        liveAllVenues = adminResults[1] as List<CommercialVenue>;
        liveMoveRequests = adminResults[2] as List<LocationMoveRequest>;
        liveCoupons = adminResults[3] as List<PromoCouponRecord>;
        liveDisputes = adminResults[4] as List<DisputeTicket>;
        liveTechApplications =
            adminResults[5] as List<TechOnboardingApplicationRecord>;
        liveSalonApplications =
            adminResults[6] as List<SalonPartnerApplicationRecord>;
        livePayoutBatches = adminResults[7] as List<PayoutBatchSummary>;
        liveSecurityAlerts = adminResults[8] as List<SupportSecurityAlert>;
      } else if (roleCode == 'tech') {
        liveArtists = await backend.loadTechProfiles();
        if (!mounted) return;
      }

      CommercialVenue? ownedSalonVenue;
      if ((roleCode == 'salon_partner' || roleCode == 'salonPartner') &&
          !_isPreviewMode &&
          isUserActive) {
        liveAllVenues = await backend.loadAllCommercialVenues();
        if (!mounted) return;
        if (backend.isReady) {
          try {
            final ownedSnap = await FirebaseFirestore.instance
                .collection('commercial_venues')
                .where('ownerId', isEqualTo: user.uid)
                .limit(1)
                .get();
            if (ownedSnap.docs.isNotEmpty) {
              final doc = ownedSnap.docs.first;
              ownedSalonVenue = CommercialVenue.fromJson(
                FirebaseBackendService.normaliseCommercialVenueData(
                  doc.data(),
                  docId: doc.id,
                ),
              );
              liveAllVenues = _upsertByKey(
                liveAllVenues,
                ownedSalonVenue,
                (v) => v.id == ownedSalonVenue!.id,
              );
            }
          } catch (_) {
            // Non-fatal if owned venue query fails; fallback resolves from loaded venues.
          }
        }
      }

      TechProfile? matchedTech;
      for (final artist in liveArtists) {
        if (artist.userId == user.uid) {
          matchedTech = artist;
          break;
        }
      }
      final resolvedPreferredVenues =
          matchedTech?.preferredVenueIds ?? _techPreferredVenueIds;
      final resolvedDefaultExtras =
          matchedTech?.defaultExtras ?? _techDefaultExtras;
      if (matchedTech != null && matchedTech.bio.isNotEmpty) {
        resolvedBio = matchedTech.bio;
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
          _userPhone = resolvedPhone;
          _userBio = resolvedBio;
          if (reminders is bool) _bookingRemindersEnabled = reminders;

          if (isStaffAdmin && !_isPreviewMode) {
            _activeRole = AbeAppRole.admin;
            _signedInStaffUid = user.uid;
            _signedInStaffUacGroup = roleCode!;
          } else {
            _signedInStaffUid = null;
            _signedInStaffUacGroup = AbeUacGroupId.superAdmin.code;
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
        _techPreferredVenueIds = resolvedPreferredVenues;
        _techDefaultExtras = resolvedDefaultExtras;
        _userBankDetailsVerified = resolvedBankVerified;
        _ownedSalonVenue = ownedSalonVenue;
        if (matchedTech != null) {
          _techCancellationsLast90Days = matchedTech.cancellationsLast90Days;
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
        _liveTechApplications = liveTechApplications;
        _liveSalonApplications = liveSalonApplications;
        _livePayoutBatches = livePayoutBatches;
        _liveSecurityAlerts = liveSecurityAlerts;
        _liveBookings = liveBookings;
        _techSchedule = _buildDefaultTechSchedule(
          blockedWindowsByDate: matchedTech?.blockedWindowsByDate ??
              const <String, List<TimeRange>>{},
        );
        if (ownedSalonVenue != null) {
          _salonWorkspace.syncFromVenue(ownedSalonVenue);
          _salonWorkspace.bookings
            ..clear()
            ..addAll(
              liveBookings
                  .where((b) => b.venueId == ownedSalonVenue!.id)
                  .map((b) {
                final localDt = (b.scheduledAtUtc ?? DateTime.now()).toLocal();
                return SalonCalendarBooking(
                  id: b.bookingId,
                  dateKey: SalonWorkspaceState.dateKey(localDt),
                  chairNumber: 1,
                  startMinutes: localDt.hour * 60 + localDt.minute,
                  durationMinutes: b.durationMinutes,
                  clientName: b.clientName,
                  artistName: b.techName,
                  isAbeBooking: true,
                  chairFeeZar: b.chairFeeZar,
                );
              }),
            );
        }
        _applyHydratedData();
      });

      CrashReportingService.instance.setUserIdentifier(user.uid);
      PushNotificationService.instance.syncTokenForUser(
        uid: user.uid,
        bookingRemindersEnabled: _bookingRemindersEnabled,
      );
    } finally {
      if (mounted) {
        setState(() => _isHydrating = false);
      }
    }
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
      liveTechApplications: _liveTechApplications,
      liveSalonApplications: _liveSalonApplications,
      liveLooks: _liveLooks
          .map((item) => LookModerationRecord(item: item))
          .toList(growable: false),
      livePayoutBatches: _livePayoutBatches,
      liveSecurityAlerts: _liveSecurityAlerts,
    );
    _catalogVersion++;
    if (_liveBookings.isNotEmpty) {
      _bookings = List<ActiveBookingSummary>.of(_liveBookings);
      _focusedBooking = _bookings.first;
    } else if (_bypassAuth &&
        FirebaseBackendService.instance.currentUser == null &&
        _useDemoFallback &&
        _demoSeedBooking != null) {
      _bookings = <ActiveBookingSummary>[_demoSeedBooking!];
      _focusedBooking = _demoSeedBooking;
    } else {
      _bookings = <ActiveBookingSummary>[];
      _focusedBooking = null;
    }
  }

  TechAvailabilitySchedule _buildDefaultTechSchedule({
    Map<String, List<TimeRange>> blockedWindowsByDate =
        const <String, List<TimeRange>>{},
  }) {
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
      techId: _safeTechId,
      weeklyHours: hours,
      blockedWindowsByDate: blockedWindowsByDate,
    );
  }

  BookingVenueSelection _venueSelectionFor(
    VisualContractItem item, {
    String? preferredVenueName,
  }) {
    CommercialVenue? matchedVenue;
    final cleanPreferred = preferredVenueName?.trim();
    if (cleanPreferred != null && cleanPreferred.isNotEmpty) {
      for (final v in _repository.verifiedVenues) {
        if (v.name == cleanPreferred) {
          matchedVenue = v;
          break;
        }
      }
    }
    if (matchedVenue == null) {
      for (final v in _repository.verifiedVenues) {
        if (v.id == item.venueId) {
          matchedVenue = v;
          break;
        }
      }
    }
    if (matchedVenue == null) {
      for (final v in _repository.verifiedVenues) {
        if (v.name == item.venueName) {
          matchedVenue = v;
          break;
        }
      }
    }
    final resolvedType = matchedVenue?.type ?? item.venueType;
    final bool isPartner = resolvedType == CommercialVenueType.partnerSalon;
    final venue = matchedVenue ??
        CommercialVenue(
          id: item.venueId,
          name: item.venueName,
          city: item.city,
          suburb: item.city == 'CPT' ? 'Sea Point' : 'Rosebank',
          address: item.city == 'CPT'
              ? '120 Main Road, Sea Point, Cape Town'
              : '24 Cradock Avenue, Rosebank, Johannesburg',
          type: resolvedType,
          isVerified: true,
        );
    return BookingVenueSelection(
      venueType: isPartner
          ? BookingVenueType.partnerSalonChair
          : BookingVenueType.verifiedStudio,
      verifiedStudioId: isPartner ? null : venue.id,
      partnerSalonChairSlotId: isPartner ? 'chair_slot_${venue.id}' : null,
      venue: venue,
    );
  }

  CommercialVenue? _resolveActivePartnerVenue() {
    if (_ownedSalonVenue != null) return _ownedSalonVenue;
    final allSources = <CommercialVenue>[
      ..._liveAllVenues,
      ..._liveVenues,
      if (_useDemoFallback || _bypassAuth) ..._repository.verifiedVenues,
    ];
    for (final v in allSources) {
      if (v.id == _salonWorkspace.venueId &&
          v.type == CommercialVenueType.partnerSalon) {
        return v;
      }
    }
    for (final v in allSources) {
      if (v.type == CommercialVenueType.partnerSalon &&
          v.city == _activeCityFilter) {
        return v;
      }
    }
    for (final v in allSources) {
      if (v.type == CommercialVenueType.partnerSalon) {
        return v;
      }
    }
    return null;
  }

  void _openOverlay(_AbeOverlayRoute route) {
    setState(() {
      _overlayRoute = route;
    });
  }

  void _closeOverlay() {
    setState(() {
      _overlayRoute =
          (_requireAuth && !_isAuthenticated) ? _AbeOverlayRoute.welcomeAuth : null;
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
    });
  }

  void _updateBooking(ActiveBookingSummary updated) {
    _bookings = _bookings
        .map((b) => b.bookingId == updated.bookingId ? updated : b)
        .toList();
    if (_focusedBooking?.bookingId == updated.bookingId) {
      _focusedBooking = updated;
    }
  }

  void _showShellSnackBar(String message, {bool isError = false}) {
    final messenger = _scaffoldMessengerKey.currentState;
    if (messenger == null) return;
    messenger.hideCurrentSnackBar();
    messenger.showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor: isError ? BrandConfig.errorTerracotta : null,
      ),
    );
  }

  int _resolveArtistCompletedBookingsCount(String techId) {
    for (final artist in _liveArtists) {
      if (artist.userId == techId) {
        return artist.completedBookingsCount;
      }
    }
    return 3;
  }

  int _computePartnerChairFeeCents(
    BookingVenueSelection venueSelection,
    int durationMinutes,
  ) {
    if (venueSelection.venueType != BookingVenueType.partnerSalonChair) {
      return 0;
    }
    final billedHalfHourBlocks = (durationMinutes + 29) ~/ 30;
    return ((billedHalfHourBlocks *
                venueSelection.venue.hourlyChairRateCents) /
            2)
        .round();
  }

  String _resolveVenueIdByName(String venueName, {required String fallback}) {
    final cleanTarget = venueName.trim();
    for (final v in _liveAllVenues) {
      if (v.name == cleanTarget) return v.id;
    }
    for (final v in _repository.verifiedVenues) {
      if (v.name == cleanTarget) return v.id;
    }
    return fallback;
  }

  String? _resolveSalonVenueIdForBooking(ActiveBookingSummary booking) {
    final mapped = _bookingSalonVenueIds[booking.bookingId];
    if (mapped != null && mapped.isNotEmpty) return mapped;
    for (final v in _liveAllVenues) {
      if (v.name == booking.venueName &&
          v.type == CommercialVenueType.partnerSalon) {
        return v.id;
      }
    }
    for (final v in _repository.verifiedVenues) {
      if (v.name == booking.venueName &&
          v.type == CommercialVenueType.partnerSalon) {
        return v.id;
      }
    }
    for (final item in _repository.items) {
      if (item.techId == booking.techId &&
          item.title == booking.lookTitle &&
          item.venueType == CommercialVenueType.partnerSalon) {
        return item.venueId;
      }
    }
    return null;
  }

  Future<void> _handleClientLateCancel(ActiveBookingSummary booking) async {
    if (booking.stage != BookingLifecycleStage.confirmed ||
        _effectiveClientId.isEmpty) {
      return;
    }
    if (FirebaseBackendService.instance.isReady) {
      try {
        final result = await _cloudFunctions.call(
          'cancelBooking',
          <String, dynamic>{'bookingId': booking.bookingId},
        );
        if (!mounted) return;
        final statusNote = (result['message'] as String?)?.trim();
        setState(() {
          _updateBooking(
            booking.copyWith(
              stage: BookingLifecycleStage.cancelledByClient,
              statusNote: statusNote?.isNotEmpty == true
                  ? statusNote
                  : 'Cancelled. 100% credited to your Glossit Wallet.',
            ),
          );
        });
      } catch (error) {
        if (!mounted) return;
        _showShellSnackBar(
          'Could not cancel booking: $error',
          isError: true,
        );
      }
      return;
    }
    final outcome = _walletService.processCancellationSplit(
      bookingId: booking.bookingId,
      clientId: _effectiveClientId,
      techId: booking.techId,
      paidAmountCents: booking.totalPriceZar * 100,
      cancelledByTech: false,
      isUnder24HoursNotice: booking.isWithin24Hours,
      idempotencyKey: 'client_late_cancel_${booking.bookingId}',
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

  Future<void> _handleTechCancel(ActiveBookingSummary booking) async {
    if (booking.stage != BookingLifecycleStage.confirmed ||
        _effectiveClientId.isEmpty) {
      return;
    }
    if (FirebaseBackendService.instance.isReady) {
      try {
        final result = await _cloudFunctions.call(
          'cancelBooking',
          <String, dynamic>{'bookingId': booking.bookingId},
        );
        if (!mounted) return;
        final statusNote = (result['message'] as String?)?.trim();
        setState(() {
          _techCancellationsLast90Days++;
          _updateBooking(
            booking.copyWith(
              stage: BookingLifecycleStage.cancelledByTech,
              statusNote: statusNote?.isNotEmpty == true
                  ? statusNote
                  : 'Cancelled by artist.',
            ),
          );
        });
      } catch (error) {
        if (!mounted) return;
        _showShellSnackBar(
          'Could not cancel booking: $error',
          isError: true,
        );
      }
      return;
    }
    _walletService.processCancellationSplit(
      bookingId: booking.bookingId,
      clientId: _effectiveClientId,
      techId: booking.techId,
      paidAmountCents: booking.totalPriceZar * 100,
      cancelledByTech: true,
      idempotencyKey: 'tech_cancel_${booking.bookingId}',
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
    if (!_allowDevSwitcher) {
      return const <Widget>[];
    }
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
      scaffoldMessengerKey: _scaffoldMessengerKey,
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
            isLoading: _isHydrating,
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
                _selectedArtistLooks = null;
                _selectedAllArtistLooks = null;
                _selectedFilterLabel = null;
                _selectedSlotLabel = null;
                _selectedVenueName = null;
                _selectedScheduledAtUtc = null;
                _selectedChairFeeCents = 0;
                _selectedSalonVenueId = null;
                _overlayRoute = _AbeOverlayRoute.visualContractDetail;
              });
            },
            onSelectArtistLook: ({
              required VisualContractItem selectedLook,
              required List<VisualContractItem> artistLooks,
              required List<VisualContractItem> allArtistLooks,
              String? activeFilterLabel,
            }) {
              setState(() {
                _selectedContract = selectedLook;
                _selectedArtistLooks = artistLooks;
                _selectedAllArtistLooks = allArtistLooks;
                _selectedFilterLabel = activeFilterLabel;
                _selectedSlotLabel = null;
                _selectedVenueName = null;
                _selectedScheduledAtUtc = null;
                _selectedChairFeeCents = 0;
                _selectedSalonVenueId = null;
                _overlayRoute = _AbeOverlayRoute.visualContractDetail;
              });
            },
          ),
          ClientBookingsScreen(
            bookings: _bookings,
            venueById: <String, CommercialVenue>{
              for (final v in (_liveAllVenues.isNotEmpty
                  ? _liveAllVenues
                  : _repository.verifiedVenues))
                v.id: v,
            },
            onBrowseLooks: () => setState(() => _clientTabIndex = 0),
            onOpenWallet: () => setState(() => _clientTabIndex = 2),
            onClientLateCancel: _handleClientLateCancel,
            onSubmitDispute: _handleClientDispute,
            appBarActions: devActions,
          ),
          ClientWalletScreen(
            clientId: _safeClientId,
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

  TechDashboardSnapshot _buildTechDashboardSnapshot() {
    final user = FirebaseBackendService.instance.currentUser;
    if (_bypassAuth && user == null && _useDemoFallback) {
      return TechDashboardSnapshot.demo();
    }
    final techId = _safeTechId;
    TechProfile? matchedProfile;
    for (final artist in _liveArtists) {
      if (artist.userId == techId) {
        matchedProfile = artist;
        break;
      }
    }
    final availableVenues =
        _liveVenues.isNotEmpty ? _liveVenues : _repository.verifiedVenues;
    final defaultVenueId = _techPreferredVenueIds.isNotEmpty
        ? _techPreferredVenueIds.first
        : (availableVenues.isNotEmpty ? availableVenues.first.id : '');
    final profile = matchedProfile ??
        TechProfile(
          userId: techId,
          displayName:
              _userFullName.isNotEmpty ? _userFullName : 'Glossit Artist',
          tierBadge: TechTierBadge.rising,
          verifiedStudioId: defaultVenueId,
          city: _activeCityFilter == 'JHB' ? 'JHB' : 'CPT',
          preferredVenueIds: _techPreferredVenueIds.isNotEmpty
              ? _techPreferredVenueIds
              : (defaultVenueId.isNotEmpty
                  ? <String>[defaultVenueId]
                  : const <String>[]),
          defaultExtras: _techDefaultExtras,
          bio: _userBio,
          isApproved: user != null,
        );
    String venueName =
        availableVenues.isEmpty ? 'No verified studio linked yet' : 'Verified Studio';
    for (final v in availableVenues) {
      if (v.id == profile.verifiedStudioId) {
        venueName = v.name;
        break;
      }
    }
    final acct = _walletService.getTechAccount(techId);
    final activeTechBookings = _bookings
        .where(
          (b) =>
              b.techId == techId &&
              b.stage != BookingLifecycleStage.cancelledByClient &&
              b.stage != BookingLifecycleStage.cancelledByTech,
        )
        .toList();
    final todayAppointments = activeTechBookings
        .map(
          (b) => TechAppointmentSummary(
            bookingId: b.bookingId,
            clientName: b.clientName,
            lookTitle: b.lookTitle,
            venueName: b.venueName,
            venueTypeLabel:
                b.isPartnerChair ? 'Partner Salon Chair' : 'Verified Studio',
            startTimeLabel: b.scheduledLabel,
            durationMinutes: b.durationMinutes,
            priceZar: b.totalPriceZar,
            status: b.stage.label.toLowerCase().replaceAll(' ', '_'),
          ),
        )
        .toList(growable: false);
    final evaluation = const TierProgressionService().evaluate(
      TierEvaluationInput(
        isIdentityAndVenueVerified: profile.isApproved,
        completedBookingsCount: profile.completedBookingsCount,
        averageRating: profile.rating,
        liveCompletionPhotoCount: profile.completedBookingsCount,
        hasAqeelahAuditionApproval:
            profile.tierBadge == TechTierBadge.certifiedPro,
        adminTierOverride: profile.adminTierOverride,
        cancellationsLast90Days: profile.cancellationsLast90Days,
      ),
    );
    final nowUtc = DateTime.now().toUtc();
    final weekCutoff = nowUtc.subtract(const Duration(days: 7));
    final monthCutoff = nowUtc.subtract(const Duration(days: 30));
    int weekEarnedCents = 0;
    int monthEarnedCents = 0;
    for (final entry in _walletService.ledgerEntries) {
      if (entry.userId == techId &&
          entry.entryType == LedgerEntryType.techPendingEarning &&
          entry.direction == 'credit') {
        if (!entry.createdAtUtc.isBefore(weekCutoff)) {
          weekEarnedCents += entry.amountZarCents;
        }
        if (!entry.createdAtUtc.isBefore(monthCutoff)) {
          monthEarnedCents += entry.amountZarCents;
        }
      }
    }
    final earnedThisWeekZar = (weekEarnedCents / 100).round();
    final earnedThisMonthZar = (monthEarnedCents / 100).round();
    return TechDashboardSnapshot(
      techProfile: profile,
      venueName: venueName,
      todayAppointments: todayAppointments,
      chairTurnoverCountToday: todayAppointments.length,
      chairUtilisationPercent: todayAppointments.isEmpty
          ? 0
          : (todayAppointments.length * 25).clamp(0, 100),
      pendingPayoutZar: acct.unpaidNetEarningsZar.round(),
      stockUpStoreCreditZar: acct.availableStoreCreditZar.round(),
      tierEvaluation: evaluation,
      earnedThisWeekZar: earnedThisWeekZar,
      earnedThisMonthZar: earnedThisMonthZar,
      foundingCompletedCount: profile.completedBookingsCount,
      foundingLimit: BrandConfig.foundingArtistFreeBookingsLimit,
    );
  }

  Widget _buildTechShell() {
    final hydratedTechBadge = _liveArtists
        .where((a) => a.userId == _effectiveTechId)
        .map((a) => a.tierBadge)
        .firstOrNull;
    final preferredVenues = _techPreferredVenueIds.isEmpty
        ? null
        : _repository.verifiedVenues
            .where((v) => _techPreferredVenueIds.contains(v.id))
            .toList(growable: false);
    return Builder(
      builder: (shellContext) {
        final devActions = _devSwitchActions(shellContext);
        final List<Widget> pages = <Widget>[
          NailTechDashboardScreen(
            snapshot: _buildTechDashboardSnapshot(),
            onAppointmentTap: (appt) {
              final matched = _bookings
                  .where((b) => b.bookingId == appt.bookingId)
                  .firstOrNull;
              if (matched == null) {
                setState(() => _techTabIndex = 1);
                return;
              }
              setState(() {
                _focusedBooking = matched;
                if (matched.stage == BookingLifecycleStage.confirmed) {
                  _overlayRoute = _AbeOverlayRoute.techStartAppointment;
                } else if (matched.stage == BookingLifecycleStage.inProgress) {
                  _overlayRoute = _AbeOverlayRoute.techCompleteAppointment;
                } else {
                  _techTabIndex = 1;
                }
              });
            },
            appBarActions: devActions,
          ),
          TechJobsScreen(
            bookings: _bookings,
            cancellationsLast90Days: _techCancellationsLast90Days,
            artistCompletedBookingsCount:
                _resolveArtistCompletedBookingsCount(_safeTechId),
            schedule: _techSchedule,
            onScheduleChanged: (updatedSchedule) async {
              final prevSchedule = _techSchedule;
              setState(() {
                _techSchedule = updatedSchedule;
              });
              final uid = FirebaseBackendService.instance.currentUser?.uid;
              if (uid != null) {
                final fallbackVenueId = _techPreferredVenueIds.isNotEmpty
                    ? _techPreferredVenueIds.first
                    : (_repository.verifiedVenues.isNotEmpty
                        ? _repository.verifiedVenues.first.id
                        : null);
                final res = await FirebaseBackendService.instance
                    .saveTechProfileSettings(
                  userId: uid,
                  displayName: _userFullName,
                  verifiedStudioId: fallbackVenueId,
                  city: _activeCityFilter,
                  blockedWindowsByDate: updatedSchedule.blockedWindowsByDate,
                );
                if (!mounted) return;
                if (!res.success) {
                  setState(() {
                    _techSchedule = prevSchedule;
                  });
                  _showShellSnackBar(
                    res.errorMessage ?? 'Could not save calendar blockouts.',
                    isError: true,
                  );
                }
              }
            },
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
            availableVenues:
                preferredVenues != null && preferredVenues.isNotEmpty
                    ? preferredVenues
                    : null,
            allowDemoVenueFallback: _useDemoFallback,
            defaultExtras: _techDefaultExtras,
            techId: _safeTechId,
            techDisplayName: _userFullName,
            techTierBadge: hydratedTechBadge ??
                (FirebaseBackendService.instance.currentUser != null
                    ? TechTierBadge.rising
                    : TechTierBadge.certifiedPro),
            initialCity: _activeCityFilter == 'JHB' ? 'JHB' : 'CPT',
            appBarActions: devActions,
            onContractPublished: (createdContract) async {
              final res = await FirebaseBackendService.instance
                  .savePublishedLook(createdContract);
              if (!mounted) return;
              if (!res.success) {
                _showShellSnackBar(
                  res.errorMessage ??
                      'Could not publish nail look to Firestore.',
                  isError: true,
                );
                return;
              }
              setState(() {
                _liveLooks = <VisualContractItem>[createdContract, ..._liveLooks];
                _catalogVersion++;
                _selectedContract = createdContract;
                _techTabIndex = 0;
              });
            },
            onContractUpdated: (updatedContract) async {
              setState(() {
                _liveLooks = _upsertByKey(
                  _liveLooks,
                  updatedContract,
                  (item) => item.id == updatedContract.id,
                );
                _catalogVersion++;
                if (_selectedContract?.id == updatedContract.id) {
                  _selectedContract = updatedContract;
                }
              });
              final res = await FirebaseBackendService.instance
                  .updatePublishedLook(updatedContract);
              if (!mounted) return;
              if (!res.success) {
                _showShellSnackBar(
                  res.errorMessage ??
                      'Could not update nail look in Firestore.',
                  isError: true,
                );
              }
            },
            onContractDeleted: (deletedLookId) async {
              setState(() {
                _liveLooks = _liveLooks
                    .where((item) => item.id != deletedLookId)
                    .toList(growable: false);
                _catalogVersion++;
                if (_selectedContract?.id == deletedLookId) {
                  _selectedContract = null;
                }
              });
              final res = await FirebaseBackendService.instance
                  .deletePublishedLook(deletedLookId);
              if (!mounted) return;
              if (!res.success) {
                _showShellSnackBar(
                  res.errorMessage ??
                      'Could not delete nail look from Firestore.',
                  isError: true,
                );
              }
            },
          ),
          TechEarningsScreen(
            techId: _safeTechId,
            walletService: _walletService,
            artistCompletedBookingsCount:
                _resolveArtistCompletedBookingsCount(_safeTechId),
            bankDetailsVerified: _userBankDetailsVerified,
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
    final activePartnerVenue = _resolveActivePartnerVenue();
    return Builder(
      builder: (shellContext) {
        final devActions = _devSwitchActions(shellContext);
        final List<Widget> pages = <Widget>[
          SalonPartnerPortalScreen(
            portalService: _salonPortalService,
            workspace: _salonWorkspace,
            liveVenue: activePartnerVenue,
            initialCity: _activeCityFilter,
            appBarActions: devActions,
          ),
          SalonEarningsScreen(
            workspace: _salonWorkspace,
            walletService: _walletService,
            salonVenueId: activePartnerVenue?.id ?? _salonWorkspace.venueId,
            liveVenue: activePartnerVenue,
            appBarActions: devActions,
          ),
          SalonSettingsScreen(
            workspace: _salonWorkspace,
            portalService: _salonPortalService,
            liveVenue: activePartnerVenue,
            onPersistVenue: (updatedVenue) async {
              final backend = FirebaseBackendService.instance;
              final isVerifiedVenue =
                  activePartnerVenue?.isVerified ?? updatedVenue.isVerified;
              final res = await backend.updatePartnerVenueOperatingFields(
                venueId: updatedVenue.id,
                isVerified: isVerifiedVenue,
                operatingHours: updatedVenue.operatingHours,
                chairCount: updatedVenue.chairCount,
                abeChairAllocation: updatedVenue.abeChairAllocation,
                name: isVerifiedVenue ? null : updatedVenue.name,
                city: isVerifiedVenue ? null : updatedVenue.city,
                suburb: isVerifiedVenue ? null : updatedVenue.suburb,
                address: isVerifiedVenue ? null : updatedVenue.address,
                hourlyChairRateCents:
                    isVerifiedVenue ? null : updatedVenue.hourlyChairRateCents,
                addendumAccepted:
                    isVerifiedVenue ? null : updatedVenue.addendumAccepted,
                addendumAcceptedAtIso:
                    isVerifiedVenue ? null : updatedVenue.addendumAcceptedAtIso,
                addendumVersion:
                    isVerifiedVenue ? null : updatedVenue.addendumVersion,
              );
              if (!mounted || !res.success) return res;
              setState(() {
                _ownedSalonVenue = updatedVenue;
                _liveAllVenues = _upsertByKey(
                  _liveAllVenues,
                  updatedVenue,
                  (v) => v.id == updatedVenue.id,
                );
                if (updatedVenue.isVerified) {
                  _liveVenues = _upsertByKey(
                    _liveVenues,
                    updatedVenue,
                    (v) => v.id == updatedVenue.id,
                  );
                }
                _repository.hydrateFromBackend(
                  liveItems: _liveLooks,
                  liveVenues: _liveVenues,
                  fallbackToDemoSeed: _useDemoFallback,
                );
                _catalogVersion++;
              });
              return res;
            },
            onWorkspaceChanged: () => setState(() {}),
            onOpenAuth: _handleSignOut,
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

    return Builder(
      builder: (shellContext) {
        final devActions = _devSwitchActions(shellContext);
        return MasterAdminCommandCentreScreen(
          actorId: adminActorId,
          actorUacGroup: adminActorGroup,
          adminService: _adminService,
          disputeService: _disputeService,
          repository: _adminRepository,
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
          onSignOut: _handleSignOut,
          appBarActions: devActions,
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

  void _handleSignOut() {
    final uid = FirebaseBackendService.instance.currentUser?.uid;
    CrashReportingService.instance.setUserIdentifier('');
    PushNotificationService.instance
        .clearTokenForUser(uid)
        .whenComplete(() => FirebaseBackendService.instance.signOut());
    setState(() {
      _isSessionAuthenticated = false;
      _userFullName = _bypassAuth ? 'Aqeelah' : '';
      _userEmail = _bypassAuth ? 'aqeelah@glossit.co.za' : '';
      _signedInStaffUid = null;
      _signedInStaffUacGroup = AbeUacGroupId.superAdmin.code;
      _userPhone = '';
      _userBio = '';
      _userBankDetailsVerified = null;
      _ownedSalonVenue = null;
      _activeRole = AbeAppRole.client;
      _clientTabIndex = 0;
      _techTabIndex = 0;
      _salonTabIndex = 0;
      _techPreferredVenueIds = const <String>[];
      _techDefaultExtras = const <TechExtraOption>[];
      _liveArtists = const <TechProfile>[];
      _liveAllVenues = const <CommercialVenue>[];
      _liveMoveRequests = const <LocationMoveRequest>[];
      _liveCoupons = const <PromoCouponRecord>[];
      _liveDisputes = const <DisputeTicket>[];
      _liveTechApplications = const <TechOnboardingApplicationRecord>[];
      _liveSalonApplications = const <SalonPartnerApplicationRecord>[];
      _livePayoutBatches = const <PayoutBatchSummary>[];
      _liveSecurityAlerts = const <SupportSecurityAlert>[];
      _liveBookings = const <ActiveBookingSummary>[];
      _focusedBooking = null;
      _salonWorkspace.bookings.clear();
      _techSchedule = _buildDefaultTechSchedule();
      _applyHydratedData();
      _overlayRoute = _AbeOverlayRoute.welcomeAuth;
    });
  }

  Widget _buildProfileScreen({List<Widget>? appBarActions}) {
    return AccountProfileScreen(
      userFullName: _userFullName,
      userEmail: _userEmail,
      activeCityFilter: _activeCityFilter,
      activeRole: _activeRole,
      previewMode: _isPreviewMode,
      verifiedVenues: _repository.verifiedVenues,
      salonVenue: _resolveActivePartnerVenue(),
      initialPhone: _userPhone.isNotEmpty ? _userPhone : null,
      initialBio: _userBio,
      initialPreferredVenueIds:
          _techPreferredVenueIds.isNotEmpty ? _techPreferredVenueIds : null,
      initialDefaultExtras:
          _techDefaultExtras.isNotEmpty ? _techDefaultExtras : null,
      onSubmitLocationMoveRequest: ({
        required String toVenueId,
        required String toVenueName,
        required String city,
        String? reason,
      }) async {
        final techId = _safeTechId;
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
      onOpenAuth: _handleSignOut,
      onAccountDeleted: _handleSignOut,
      appBarActions: appBarActions,
      onUpdateProfileDetails: ({
        required String fullName,
        required String email,
        required String phone,
        required String bio,
      }) async {
        final prevName = _userFullName;
        final prevEmail = _userEmail;
        final prevPhone = _userPhone;
        final prevBio = _userBio;
        setState(() {
          _userFullName = fullName;
          _userEmail = email;
          _userPhone = phone;
          _userBio = bio;
        });
        final uid = FirebaseBackendService.instance.currentUser?.uid;
        if (uid != null && _activeRole != AbeAppRole.admin) {
          final res = await FirebaseBackendService.instance.updateUserProfile(
            uid: uid,
            fullName: fullName,
            email: email,
            city: _activeCityFilter,
            phone: phone,
            bio: bio,
          );
          if (!mounted) return;
          if (!res.success) {
            setState(() {
              _userFullName = prevName;
              _userEmail = prevEmail;
              _userPhone = prevPhone;
              _userBio = prevBio;
            });
            _showShellSnackBar(
              res.errorMessage ?? 'Could not update your profile.',
              isError: true,
            );
          }
        }
      },
      onUpdateTechSettings: ({
        required List<String> preferredVenueIds,
        required List<TechExtraOption> defaultExtras,
        required String bio,
      }) async {
        final prevVenues = _techPreferredVenueIds;
        final prevExtras = _techDefaultExtras;
        final prevBio = _userBio;
        setState(() {
          _techPreferredVenueIds = preferredVenueIds;
          _techDefaultExtras = defaultExtras;
          _userBio = bio;
        });
        final uid = FirebaseBackendService.instance.currentUser?.uid;
        if (uid != null) {
          final res =
              await FirebaseBackendService.instance.saveTechProfileSettings(
            userId: uid,
            displayName: _userFullName,
            verifiedStudioId:
                preferredVenueIds.isNotEmpty ? preferredVenueIds.first : null,
            city: _activeCityFilter,
            preferredVenueIds: preferredVenueIds,
            defaultExtras: defaultExtras,
            bio: bio,
          );
          if (!mounted) return;
          if (!res.success) {
            setState(() {
              _techPreferredVenueIds = prevVenues;
              _techDefaultExtras = prevExtras;
              _userBio = prevBio;
            });
            _showShellSnackBar(
              res.errorMessage ?? 'Could not save your artist settings.',
              isError: true,
            );
          }
        }
      },
    );
  }

  Widget _buildOverlayScreen(_AbeOverlayRoute route) {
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
              _isSessionAuthenticated = true;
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
          onBrowseFeedDirectly: _bypassAuth ? _closeOverlay : null,
        );
      case _AbeOverlayRoute.onboarding:
        final onboardingVenues = _repository.verifiedVenues;
        return RoleCityOnboardingScreen(
          userFullName: _userFullName,
          userEmail: _userEmail,
          initialRole: _pendingOnboardingRole,
          availableVenues: onboardingVenues,
          onPartnerVenueIdsSelected: (ids) {
            _pendingOnboardingPartnerVenueIds = ids;
          },
          onCompleted: ({
            required String selectedCity,
            required AbeUacGroupId selectedRole,
            String? commercialVenueName,
            List<String> selectedPartnerVenues = const <String>[],
          }) async {
            final resolvedTechVenueIds = _pendingOnboardingPartnerVenueIds
                    .isNotEmpty
                ? _pendingOnboardingPartnerVenueIds
                : RoleCityOnboardingScreen.resolveVenueIds(
                    selectedPartnerVenues,
                    onboardingVenues,
                  );
            _pendingOnboardingPartnerVenueIds = const <String>[];

            setState(() {
              _activeCityFilter = selectedCity;
              _overlayRoute = null;
              if (selectedRole == AbeUacGroupId.tech) {
                _activeRole = AbeAppRole.tech;
                _techTabIndex = 0;
                if (resolvedTechVenueIds.isNotEmpty) {
                  _techPreferredVenueIds = resolvedTechVenueIds;
                }
              } else if (selectedRole == AbeUacGroupId.salonPartner &&
                  !_isPreviewMode) {
                _activeRole = AbeAppRole.salonPartner;
                _salonTabIndex = 0;
                _salonWorkspace.city = selectedCity;
                if (commercialVenueName != null &&
                    commercialVenueName.isNotEmpty) {
                  _salonWorkspace.salonName = commercialVenueName;
                }
              } else {
                _activeRole = AbeAppRole.client;
                _clientTabIndex = 0;
              }
            });
            final uid = FirebaseBackendService.instance.currentUser?.uid;
            if (uid != null) {
              final backend = FirebaseBackendService.instance;
              final existing = await backend.loadUserProfile(uid);
              final FirebaseWriteResult res = existing == null
                  ? await backend.createUserProfile(
                      uid: uid,
                      fullName: _userFullName,
                      email: _userEmail,
                      roleCode: selectedRole.code,
                      city: selectedCity,
                    )
                  : await backend.updateUserProfile(
                      uid: uid,
                      fullName: _userFullName,
                      email: _userEmail,
                      city: selectedCity,
                    );
              if (!mounted) return;
              if (!res.success) {
                _showShellSnackBar(
                  res.errorMessage ?? 'Could not save your profile settings.',
                  isError: true,
                );
                return;
              }
              if (selectedRole == AbeUacGroupId.tech) {
                final studioId = resolvedTechVenueIds.isNotEmpty
                    ? resolvedTechVenueIds.first
                    : (onboardingVenues
                            .where((v) => v.city == selectedCity)
                            .map((v) => v.id)
                            .firstOrNull ??
                        'studio_$uid');
                final techRes = await backend.upsertTechOnboardingProfile(
                  userId: uid,
                  displayName: _userFullName,
                  verifiedStudioId: studioId,
                  city: selectedCity,
                  preferredVenueIds: resolvedTechVenueIds.isNotEmpty
                      ? resolvedTechVenueIds
                      : <String>[studioId],
                  defaultExtras: _techDefaultExtras,
                  bio: _userBio,
                  blockedWindowsByDate:
                      _techSchedule.blockedWindowsByDate.isNotEmpty
                          ? _techSchedule.blockedWindowsByDate
                          : null,
                );
                if (!mounted) return;
                if (!techRes.success) {
                  _showShellSnackBar(
                    techRes.errorMessage ??
                        'Could not save your nail artist profile.',
                    isError: true,
                  );
                }
              }
              await _hydrateSignedInUser();
            }
          },
        );
      case _AbeOverlayRoute.visualContractDetail:
        final activeContract = _selectedContract ??
            (_repository.items.isNotEmpty
                ? _repository.items.first
                : DiscoveryFeedScreen.buildDefaultSeedCatalog().first);
        final partnerVenueNames = _repository.verifiedVenues
            .where(
              (v) =>
                  v.city == activeContract.city &&
                  v.type == CommercialVenueType.partnerSalon,
            )
            .map((v) => v.name)
            .toList(growable: false);
        final approvedVenues = activeContract.venueType ==
                CommercialVenueType.partnerSalon
            ? <String>{
                activeContract.venueName,
                ...partnerVenueNames,
              }.toList(growable: false)
            : <String>[activeContract.venueName];
        final detailVenueSelection = _venueSelectionFor(activeContract);
        final detailChairFeeCents = _computePartnerChairFeeCents(
          detailVenueSelection,
          activeContract.baseDurationMinutes,
        );
        final detailPartnerSlot = detailVenueSelection.venueType ==
                BookingVenueType.partnerSalonChair
            ? PartnerSalonChairSlot(
                slotId: detailVenueSelection.partnerSalonChairSlotId ??
                    'chair_slot_${detailVenueSelection.venue.id}',
                venueId: detailVenueSelection.venue.id,
                venueName: detailVenueSelection.venue.name,
                city: detailVenueSelection.venue.city,
                suburb: detailVenueSelection.venue.suburb.isNotEmpty
                    ? detailVenueSelection.venue.suburb
                    : detailVenueSelection.venue.city,
                address: detailVenueSelection.venue.address,
                hourlyChairRateCents:
                    detailVenueSelection.venue.hourlyChairRateCents,
                windowLabel: 'Off-Peak Chair Slot',
              )
            : null;
        final artistCompletedCount =
            _resolveArtistCompletedBookingsCount(activeContract.techId);
        return VisualContractDetailScreen(
          key: ValueKey<String>(
            'detail_${activeContract.techId}_${_selectedFilterLabel ?? 'all'}',
          ),
          contract: activeContract,
          artistLooks: _selectedArtistLooks,
          allArtistLooks: _selectedAllArtistLooks,
          activeFilterLabel: _selectedFilterLabel,
          onActiveContractChanged: (updatedLook) {
            setState(() {
              _selectedContract = updatedLook;
            });
          },
          techSchedule: _techSchedule,
          approvedVenues: approvedVenues,
          chairFeeCents: detailChairFeeCents,
          partnerChairSlot: detailPartnerSlot,
          artistCompletedBookingsCount: artistCompletedCount,
          onBack: _closeOverlay,
          onConfirmBooking: (quote) {
            setState(() {
              _selectedQuote = quote;
              _selectedScheduledAtUtc =
                  DateTime.now().toUtc().add(const Duration(days: 1));
              _selectedChairFeeCents = quote.chairFeeCents;
              _selectedSalonVenueId =
                  activeContract.venueType == CommercialVenueType.partnerSalon
                      ? activeContract.venueId
                      : null;
              _overlayRoute = _AbeOverlayRoute.checkoutPayment;
            });
          },
          onConfirmBookingWithSlot: (quote, slot, venueName) {
            setState(() {
              _selectedQuote = quote;
              _selectedSlotLabel =
                  '${TechAvailabilitySchedule.dateKey(slot.startTime)} • ${slot.formattedRange}';
              _selectedVenueName = venueName;
              _selectedScheduledAtUtc = slot.startTime.toUtc();
              _selectedChairFeeCents = quote.chairFeeCents;
              _selectedSalonVenueId =
                  activeContract.venueType == CommercialVenueType.partnerSalon
                      ? _resolveVenueIdByName(
                          venueName,
                          fallback: activeContract.venueId,
                        )
                      : null;
              _overlayRoute = _AbeOverlayRoute.checkoutPayment;
            });
          },
        );
      case _AbeOverlayRoute.checkoutPayment:
        final activeContract = _selectedContract ??
            (_repository.items.isNotEmpty
                ? _repository.items.first
                : DiscoveryFeedScreen.buildDefaultSeedCatalog().first);
        final checkoutVenueSelection = _venueSelectionFor(
          activeContract,
          preferredVenueName: _selectedVenueName,
        );
        final checkoutArtistCompletedCount =
            _resolveArtistCompletedBookingsCount(activeContract.techId);
        final fallbackChairFeeCents = _computePartnerChairFeeCents(
          checkoutVenueSelection,
          activeContract.baseDurationMinutes,
        );
        final quote = _selectedQuote ??
            const BookingCalculatorService().calculateQuote(
              contract: activeContract,
              chairFeeCents: fallbackChairFeeCents,
              artistCompletedBookingsCount: checkoutArtistCompletedCount,
            );
        final nextBookingId = _bypassAuth
            ? 'bk_demo_${_bookingCounter.toString().padLeft(2, '0')}'
            : 'bk_${DateTime.now().millisecondsSinceEpoch}';
        return CheckoutPaymentScreen(
          bookingId: nextBookingId,
          clientId: _safeClientId,
          clientEmail: _userEmail,
          contract: activeContract,
          quote: quote,
          venueSelection: checkoutVenueSelection,
          paymentService: _paymentService,
          scheduledAt: _selectedScheduledAtUtc,
          onBack: () => _openOverlay(_AbeOverlayRoute.visualContractDetail),
          onCheckoutConfirmed: (receipt) {
            final effectiveClient = _safeClientId;
            final pinRecord = _startLockService.getPinForClient(
              bookingId: receipt.bookingId,
              requesterId: effectiveClient,
            );
            final isPartner = checkoutVenueSelection.venueType ==
                BookingVenueType.partnerSalonChair;
            final chairFeeCents = isPartner
                ? (quote.chairFeeCents > 0
                    ? quote.chairFeeCents
                    : (_selectedChairFeeCents > 0
                        ? _selectedChairFeeCents
                        : _computePartnerChairFeeCents(
                            checkoutVenueSelection,
                            quote.totalDurationMinutes,
                          )))
                : 0;
            if (isPartner &&
                !BookingCalculatorService.isChairFeeCompliant(
                  quote.subtotalPriceZar * 100,
                  chairFeeCents,
                )) {
              throw StateError(
                'Partner salon chair fee exceeds ${BrandConfig.maxChairFeePercent}% of look price.',
              );
            }
            if (isPartner) {
              _bookingSalonVenueIds[receipt.bookingId] =
                  _selectedSalonVenueId ?? checkoutVenueSelection.venue.id;
            }
            final resolvedScheduledAtUtc = (_selectedScheduledAtUtc ??
                    DateTime.now().toUtc().add(const Duration(days: 1)))
                .toUtc();
            final newSummary = ActiveBookingSummary(
              bookingId: receipt.bookingId,
              lookTitle: activeContract.title,
              techId: activeContract.techId,
              techName: activeContract.techDisplayName,
              clientName: _userFullName,
              venueName: checkoutVenueSelection.venue.name,
              city: activeContract.city,
              totalPriceZar: quote.totalPayableZar,
              durationMinutes: quote.totalDurationMinutes,
              clientStartPin: pinRecord.pinCode,
              scheduledLabel: _selectedSlotLabel ?? 'Upcoming Studio Slot',
              isPartnerChair: isPartner,
              chairFeeZar: (chairFeeCents / 100).round(),
              salonHouseNote: isPartner
                  ? 'Check in at reception; free parking behind the building.'
                  : null,
              scheduledAtUtc: resolvedScheduledAtUtc,
              venueId: checkoutVenueSelection.venue.id,
              venueAddress: checkoutVenueSelection.venue.address,
            );
            if (!FirebaseBackendService.instance.isReady) {
              final bookingPayload = ValidatedBookingPayload(
                id: receipt.bookingId,
                clientId: effectiveClient,
                techId: activeContract.techId,
                visualContractItemId: activeContract.id,
                venueType: checkoutVenueSelection.venueType,
                venueId: checkoutVenueSelection.venue.id,
                verifiedStudioId: checkoutVenueSelection.verifiedStudioId,
                partnerSalonChairSlotId:
                    checkoutVenueSelection.partnerSalonChairSlotId,
                city: activeContract.city,
                status: 'confirmed',
                totalPriceZar: quote.totalPayableZar,
                totalDurationMinutes: quote.totalDurationMinutes,
                scheduledAtIso: resolvedScheduledAtUtc.toIso8601String(),
                selectedModifierIds: quote.selectedLineItems
                    .map((item) => item.modifier.id)
                    .toList(growable: false),
              );
              FirebaseBackendService.instance.saveBookingPayload(
                bookingPayload,
                venueName: checkoutVenueSelection.venue.name,
                venueAddress: checkoutVenueSelection.venue.address,
              );
            }
            setState(() {
              _bookingCounter++;
              _liveBookings = <ActiveBookingSummary>[newSummary, ..._liveBookings];
              _bookings = <ActiveBookingSummary>[newSummary, ..._bookings];
              _focusedBooking = newSummary;
            });
          },
          onViewBookings: () {
            setState(() {
              _overlayRoute = null;
              _activeRole = AbeAppRole.client;
              _clientTabIndex = 1;
            });
          },
        );
      case _AbeOverlayRoute.techStartAppointment:
        final focusedStart = _focusedBooking;
        if (focusedStart == null) return _buildRoleShell();
        return TechStartAppointmentScreen(
          bookingId: focusedStart.bookingId,
          techId: focusedStart.techId,
          clientName: focusedStart.clientName,
          lookTitle: focusedStart.lookTitle,
          venueName: focusedStart.venueName,
          priceZar: focusedStart.totalPriceZar,
          durationMinutes: focusedStart.durationMinutes,
          lockService: _startLockService,
          onSelfieFallback: ({
            required String techId,
            required String reason,
          }) async {
            final adapter = LocalAuthBiometricAdapter();
            try {
              final passed = await adapter.authenticateWithSelfieFallback(
                techId: techId,
                reason: reason,
              );
              if (passed && mounted) {
                _showShellSnackBar(
                  'Live selfie verified (Gloves Mode). Enter the client 4-digit PIN to start.',
                );
              }
              return passed;
            } catch (_) {
              if (!FirebaseBackendService.instance.isReady) {
                if (mounted) {
                  _showShellSnackBar(
                    'Selfie check verified for preview (Gloves Mode).',
                  );
                }
                return true;
              }
              return false;
            }
          },
          onBack: _closeOverlay,
          onAppointmentStarted: (_) {
            _completionLockService.setBookingStatus(
              focusedStart.bookingId,
              'in_progress',
              techId: focusedStart.techId,
            );
            setState(() {
              _updateBooking(
                focusedStart.copyWith(
                  stage: BookingLifecycleStage.inProgress,
                ),
              );
              _overlayRoute = _AbeOverlayRoute.techCompleteAppointment;
            });
          },
        );
      case _AbeOverlayRoute.techCompleteAppointment:
        final focusedComplete = _focusedBooking;
        if (focusedComplete == null) return _buildRoleShell();
        final chairFeeCents = focusedComplete.isPartnerChair
            ? focusedComplete.chairFeeZar * 100
            : 0;
        final salonVenueId = focusedComplete.isPartnerChair
            ? _resolveSalonVenueIdForBooking(focusedComplete)
            : null;
        final artistCompletedCount =
            _resolveArtistCompletedBookingsCount(focusedComplete.techId);
        final isFoundingZeroFee = artistCompletedCount <
            BrandConfig.foundingArtistFreeBookingsLimit;
        final platformFeeZar = isFoundingZeroFee
            ? 0
            : (focusedComplete.totalPriceZar * BrandConfig.platformFeeRate)
                .round();
        final netEarningsZar = (focusedComplete.totalPriceZar -
                platformFeeZar -
                focusedComplete.chairFeeZar)
            .clamp(0, focusedComplete.totalPriceZar);
        return TechCompleteAppointmentScreen(
          bookingId: focusedComplete.bookingId,
          techId: focusedComplete.techId,
          clientName: focusedComplete.clientName,
          lookTitle: focusedComplete.lookTitle,
          netEarningsZar: netEarningsZar,
          completionService: _completionLockService,
          onBack: _closeOverlay,
          onAppointmentCompleted: (record) {
            final photoUrl = record.completionPhotoUrl;
            final shouldSettle = photoUrl != null &&
                photoUrl.isNotEmpty &&
                !_walletService.isBookingSettled(focusedComplete.bookingId);
            if (shouldSettle) {
              _walletService.recordCompletedBookingSettlement(
                bookingId: focusedComplete.bookingId,
                techId: focusedComplete.techId,
                grossAmountCents: focusedComplete.totalPriceZar * 100,
                completionPhotoUrl: photoUrl,
                idempotencyKey: 'settle_${focusedComplete.bookingId}',
                chairFeeCents: chairFeeCents,
                salonVenueId: salonVenueId,
                artistCompletedBookingsCount: artistCompletedCount,
              );
            }
            setState(() {
              if (shouldSettle) {
                _liveArtists = _liveArtists
                    .map(
                      (a) => a.userId == focusedComplete.techId
                          ? a.copyWith(
                              completedBookingsCount:
                                  a.completedBookingsCount + 1,
                            )
                          : a,
                    )
                    .toList();
              }
              _updateBooking(
                focusedComplete.copyWith(
                  stage: BookingLifecycleStage.completed,
                  completionPhotoUrl: photoUrl,
                  statusNote:
                      'Live completion photo verified. Net earnings credited to pending payout ledger.',
                ),
              );
            });
          },
          onDone: () {
            setState(() {
              _overlayRoute = null;
              _techTabIndex = 0;
            });
          },
          onViewEarnings: () {
            setState(() {
              _overlayRoute = null;
              _activeRole = AbeAppRole.tech;
              _techTabIndex = 3;
            });
          },
        );
      case _AbeOverlayRoute.stockUpStore:
        return StockUpStoreAndWarehouseScreen(
          actorId: _safeTechId,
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
