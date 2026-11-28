import 'package:material_ui/material_ui.dart';

import 'core/config/brand_config.dart';
import 'core/theme/abe_theme.dart';
import 'core/uac/uac_permission_matrix.dart';
import 'features/admin/domain/services/admin_command_service.dart';
import 'features/admin/presentation/screens/master_admin_command_centre_screen.dart';
import 'features/auth/presentation/screens/role_city_onboarding_screen.dart';
import 'features/auth/presentation/screens/welcome_auth_screen.dart';
import 'features/booking/domain/models/booking_modifier.dart';
import 'features/booking/domain/models/booking_venue_models.dart';
import 'features/booking/domain/services/appointment_completion_lock_service.dart';
import 'features/booking/domain/services/appointment_start_lock_service.dart';
import 'features/booking/presentation/screens/tech_complete_appointment_screen.dart';
import 'features/booking/presentation/screens/tech_start_appointment_screen.dart';
import 'features/booking/presentation/screens/visual_contract_detail_screen.dart';
import 'features/calendar/domain/models/calendar_models.dart';
import 'features/calendar/presentation/screens/tech_calendar_setup_screen.dart';
import 'features/disputes/domain/services/dispute_resolution_service.dart';
import 'features/disputes/presentation/screens/dispute_support_queue_screen.dart';
import 'features/payment/domain/services/checkout_payment_service.dart';
import 'features/payment/presentation/screens/checkout_payment_screen.dart';
import 'features/portfolio/data/repositories/visual_contract_repository.dart';
import 'features/portfolio/domain/models/visual_contract_item.dart';
import 'features/portfolio/presentation/screens/discovery_feed_screen.dart';
import 'features/portfolio/presentation/screens/tech_portfolio_upload_screen.dart';
import 'features/salon_partner/domain/services/salon_partner_portal_service.dart';
import 'features/salon_partner/presentation/screens/salon_partner_portal_screen.dart';
import 'features/store/domain/services/hybrid_inventory_and_store_service.dart';
import 'features/store/presentation/screens/stock_up_store_and_warehouse_screen.dart';
import 'features/tech_dashboard/domain/models/tech_dashboard_models.dart';
import 'features/tech_dashboard/presentation/screens/nail_tech_dashboard_screen.dart';
import 'features/venue/domain/models/commercial_venue.dart';
import 'features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'features/wallet/presentation/screens/client_wallet_screen.dart';
import 'features/wallet/presentation/screens/tech_earnings_screen.dart';

void main() {
  runApp(const AbeApp());
}

enum _AbePrototypeRoute {
  discoveryFeed,
  visualContractDetail,
  checkoutPayment,
  clientWallet,
  techDashboard,
  techPortfolioUpload,
  techCalendarSetup,
  techStartAppointment,
  techCompleteAppointment,
  techEarnings,
  stockUpStore,
  warehousePortal,
  salonPartnerPortal,
  disputeSupportQueue,
  masterAdminCommandCentre,
  welcomeAuth,
  onboarding,
}

/// Root application widget for Aqeelah's Beauty Empire (ABE).
///
/// Connects all 16 Stage 1 to Stage 5 screens into a unified interactive
/// prototype with shared in-memory services and a Workspace Hub switcher.
class AbeApp extends StatefulWidget {
  const AbeApp({super.key});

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
  late TechAvailabilitySchedule _techSchedule;

  _AbePrototypeRoute _currentRoute = _AbePrototypeRoute.discoveryFeed;
  String _activeCityFilter = 'ALL';
  String _userFullName = 'Aqeelah';
  String _userEmail = 'aqeelah@abe.co.za';
  VisualContractItem? _selectedContract;
  BookingPriceQuote? _selectedQuote;
  String _activeBookingId = 'bk_demo_01';
  String _activeDemoPin = '0000';
  int _catalogVersion = 0;

  @override
  void initState() {
    super.initState();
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
    final seededPin = _startLockService.generatePinForConfirmedBooking(
      bookingId: _activeBookingId,
      clientId: 'client_demo_01',
      techId: 'tech_cpt_01',
    );
    _activeDemoPin = seededPin.pinCode;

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
    );
    _storeService = HybridInventoryAndStoreService(
      uacMatrix: _uacMatrix,
      walletService: _walletService,
    );
    _salonPortalService = SalonPartnerPortalService();
    _techSchedule = _buildDefaultTechSchedule();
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
    final venue = CommercialVenue(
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

  void _goTo(_AbePrototypeRoute route) {
    setState(() {
      _currentRoute = route;
    });
  }

  void _openWorkspaceHub(BuildContext sheetContext) {
    showModalBottomSheet<void>(
      context: sheetContext,
      isScrollControlled: true,
      backgroundColor: BrandConfig.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (modalContext) {
        return DraggableScrollableSheet(
          expand: false,
          initialChildSize: 0.72,
          minChildSize: 0.45,
          maxChildSize: 0.92,
          builder: (_, scrollController) {
            return ListView(
              controller: scrollController,
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: BrandConfig.borderWarm,
                      borderRadius: BorderRadius.circular(2),
                    ),
                  ),
                ),
                const SizedBox(height: 14),
                const Text(
                  'ABE Workspace Switcher',
                  style: TextStyle(
                    fontFamily: BrandConfig.headingFontFamily,
                    fontSize: 24,
                    fontWeight: FontWeight.w700,
                    color: BrandConfig.espresso,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Jump directly to any Client, Nail Tech, Salon Partner, Support, or Master Admin screen.',
                  style: TextStyle(
                    fontFamily: BrandConfig.bodyFontFamily,
                    fontSize: 13,
                    color: BrandConfig.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                _HubSection(
                  title: 'Client Experience',
                  items: <_HubItem>[
                    _HubItem(
                      label: 'Discovery Feed (CPT & JHB)',
                      icon: Icons.grid_view_rounded,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.discoveryFeed);
                      },
                    ),
                    _HubItem(
                      label: 'Visual Contract Booking Detail',
                      icon: Icons.calendar_today_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.visualContractDetail);
                      },
                    ),
                    _HubItem(
                      label: 'Secure ZAR Checkout & BNPL',
                      icon: Icons.payments_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.checkoutPayment);
                      },
                    ),
                    _HubItem(
                      label: 'Client Closed-Loop Wallet',
                      icon: Icons.account_balance_wallet_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.clientWallet);
                      },
                    ),
                  ],
                ),
                _HubSection(
                  title: 'Nail Tech Studio',
                  items: <_HubItem>[
                    _HubItem(
                      label: 'Tech Studio Hub (Dashboard)',
                      icon: Icons.dashboard_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.techDashboard);
                      },
                    ),
                    _HubItem(
                      label: 'Publish Visual Contract Set',
                      icon: Icons.add_a_photo_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.techPortfolioUpload);
                      },
                    ),
                    _HubItem(
                      label: 'Availability Calendar Setup',
                      icon: Icons.schedule_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.techCalendarSetup);
                      },
                    ),
                    _HubItem(
                      label: 'Start Appointment (PIN: $_activeDemoPin)',
                      icon: Icons.lock_open_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.techStartAppointment);
                      },
                    ),
                    _HubItem(
                      label: 'Complete Appointment (Live Camera)',
                      icon: Icons.camera_alt_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.techCompleteAppointment);
                      },
                    ),
                    _HubItem(
                      label: 'Tech Earnings & Payout Ledger',
                      icon: Icons.receipt_long_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.techEarnings);
                      },
                    ),
                    _HubItem(
                      label: 'Stock-Up Supply Store',
                      icon: Icons.shopping_bag_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.stockUpStore);
                      },
                    ),
                  ],
                ),
                _HubSection(
                  title: 'Salons, Operations & Admin',
                  items: <_HubItem>[
                    _HubItem(
                      label: 'Partner Salon Empty Chair Portal',
                      icon: Icons.storefront_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.salonPartnerPortal);
                      },
                    ),
                    _HubItem(
                      label: 'Dispute & Support Queue',
                      icon: Icons.support_agent_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.disputeSupportQueue);
                      },
                    ),
                    _HubItem(
                      label: 'Warehouse Fulfilment Portal',
                      icon: Icons.inventory_2_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.warehousePortal);
                      },
                    ),
                    _HubItem(
                      label: 'Master Admin Command Centre',
                      icon: Icons.admin_panel_settings_outlined,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.masterAdminCommandCentre);
                      },
                    ),
                    _HubItem(
                      label: 'Auth & City Onboarding',
                      icon: Icons.person_outline,
                      onTap: () {
                        Navigator.pop(modalContext);
                        _goTo(_AbePrototypeRoute.welcomeAuth);
                      },
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: BrandConfig.appName,
      debugShowCheckedModeBanner: false,
      theme: AbeTheme.lightTheme,
      home: Builder(
        builder: (innerContext) {
          return Stack(
            children: <Widget>[
              _buildCurrentScreen(),
              Positioned(
                right: 16,
                bottom: 16,
                child: SafeArea(
                  child: FloatingActionButton.extended(
                    key: const Key('prototype_hub_button'),
                    backgroundColor: BrandConfig.espresso,
                    foregroundColor: BrandConfig.surfaceCard,
                    onPressed: () => _openWorkspaceHub(innerContext),
                    icon: const Icon(
                      Icons.apps_rounded,
                      color: BrandConfig.champagne,
                    ),
                    label: const Text(
                      'Workspaces',
                      style: TextStyle(
                        fontFamily: BrandConfig.bodyFontFamily,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildCurrentScreen() {
    final activeContract = _selectedContract ?? _repository.items.first;

    switch (_currentRoute) {
      case _AbePrototypeRoute.welcomeAuth:
        return WelcomeAuthScreen(
          onAuthenticated: ({
            required String fullName,
            required String email,
            required bool isNewRegistration,
          }) {
            setState(() {
              _userFullName = fullName;
              _userEmail = email;
              _currentRoute = isNewRegistration
                  ? _AbePrototypeRoute.onboarding
                  : _AbePrototypeRoute.discoveryFeed;
            });
          },
          onBrowseFeedDirectly: () => _goTo(_AbePrototypeRoute.discoveryFeed),
        );
      case _AbePrototypeRoute.onboarding:
        return RoleCityOnboardingScreen(
          userFullName: _userFullName,
          userEmail: _userEmail,
          onCompleted: ({
            required String selectedCity,
            required AbeUacGroupId selectedRole,
            String? commercialVenueName,
          }) {
            setState(() {
              _activeCityFilter = selectedCity;
              if (selectedRole == AbeUacGroupId.tech) {
                _currentRoute = _AbePrototypeRoute.techPortfolioUpload;
              } else if (selectedRole == AbeUacGroupId.salonPartner) {
                _currentRoute = _AbePrototypeRoute.salonPartnerPortal;
              } else {
                _currentRoute = _AbePrototypeRoute.discoveryFeed;
              }
            });
          },
        );
      case _AbePrototypeRoute.visualContractDetail:
        return VisualContractDetailScreen(
          key: ValueKey<String>('detail_${activeContract.id}'),
          contract: activeContract,
          onBack: () => _goTo(_AbePrototypeRoute.discoveryFeed),
          onConfirmBooking: (quote) {
            setState(() {
              _selectedQuote = quote;
              _currentRoute = _AbePrototypeRoute.checkoutPayment;
            });
          },
        );
      case _AbePrototypeRoute.checkoutPayment:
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
        return CheckoutPaymentScreen(
          bookingId: _activeBookingId,
          clientId: 'client_demo_01',
          clientEmail: _userEmail,
          contract: activeContract,
          quote: quote,
          venueSelection: _venueSelectionFor(activeContract),
          paymentService: _paymentService,
          onBack: () => _goTo(_AbePrototypeRoute.visualContractDetail),
          onCheckoutConfirmed: (receipt) {
            setState(() {
              _activeBookingId = receipt.bookingId;
              _activeDemoPin = _startLockService
                  .getPinForClient(
                    bookingId: receipt.bookingId,
                    requesterId: 'client_demo_01',
                  )
                  .pinCode;
            });
          },
        );
      case _AbePrototypeRoute.clientWallet:
        return ClientWalletScreen(
          clientId: 'client_demo_01',
          walletService: _walletService,
          onBack: () => _goTo(_AbePrototypeRoute.discoveryFeed),
          onBrowseLooks: () => _goTo(_AbePrototypeRoute.discoveryFeed),
        );
      case _AbePrototypeRoute.techDashboard:
        return NailTechDashboardScreen(
          snapshot: TechDashboardSnapshot.demo(),
          onOpenCalendarSetup: () =>
              _goTo(_AbePrototypeRoute.techCalendarSetup),
          onOpenPortfolioUpload: () =>
              _goTo(_AbePrototypeRoute.techPortfolioUpload),
          onBack: () => _goTo(_AbePrototypeRoute.discoveryFeed),
        );
      case _AbePrototypeRoute.techPortfolioUpload:
        return TechPortfolioUploadScreen(
          repository: _repository,
          initialCity: _activeCityFilter == 'JHB' ? 'JHB' : 'CPT',
          onBack: () => _goTo(_AbePrototypeRoute.discoveryFeed),
          onContractPublished: (createdContract) {
            setState(() {
              _catalogVersion++;
              _selectedContract = createdContract;
              _currentRoute = _AbePrototypeRoute.discoveryFeed;
            });
          },
        );
      case _AbePrototypeRoute.techCalendarSetup:
        return TechCalendarSetupScreen(
          initialSchedule: _techSchedule,
          onSave: (updated) {
            setState(() {
              _techSchedule = updated;
              _currentRoute = _AbePrototypeRoute.techDashboard;
            });
          },
          onBack: () => _goTo(_AbePrototypeRoute.techDashboard),
        );
      case _AbePrototypeRoute.techStartAppointment:
        return TechStartAppointmentScreen(
          bookingId: _activeBookingId,
          techId: 'tech_cpt_01',
          clientName: 'Zara Naidoo',
          lookTitle: activeContract.title,
          venueName: activeContract.venueName,
          priceZar: activeContract.basePriceZar,
          durationMinutes: activeContract.baseDurationMinutes,
          lockService: _startLockService,
          onBack: () => _goTo(_AbePrototypeRoute.techDashboard),
          onAppointmentStarted: (_) =>
              _goTo(_AbePrototypeRoute.techCompleteAppointment),
        );
      case _AbePrototypeRoute.techCompleteAppointment:
        return TechCompleteAppointmentScreen(
          bookingId: _activeBookingId,
          techId: 'tech_cpt_01',
          clientName: 'Zara Naidoo',
          lookTitle: activeContract.title,
          netEarningsZar: (activeContract.basePriceZar * 0.85).round(),
          completionService: _completionLockService,
          onBack: () => _goTo(_AbePrototypeRoute.techDashboard),
          onAppointmentCompleted: (_) =>
              _goTo(_AbePrototypeRoute.techEarnings),
        );
      case _AbePrototypeRoute.techEarnings:
        return TechEarningsScreen(
          techId: 'tech_cpt_01',
          walletService: _walletService,
          onBack: () => _goTo(_AbePrototypeRoute.techDashboard),
        );
      case _AbePrototypeRoute.stockUpStore:
        return StockUpStoreAndWarehouseScreen(
          actorId: 'tech_cpt_01',
          actorUacGroup: AbeUacGroupId.tech.code,
          storeService: _storeService,
          onBack: () => _goTo(_AbePrototypeRoute.techDashboard),
        );
      case _AbePrototypeRoute.warehousePortal:
        return StockUpStoreAndWarehouseScreen(
          actorId: 'supplier_01',
          actorUacGroup: AbeUacGroupId.supplierPartner.code,
          storeService: _storeService,
          initialShowWarehousePortal: true,
          onBack: () => _goTo(_AbePrototypeRoute.masterAdminCommandCentre),
        );
      case _AbePrototypeRoute.salonPartnerPortal:
        return SalonPartnerPortalScreen(
          portalService: _salonPortalService,
          initialCity: _activeCityFilter,
          onBack: () => _goTo(_AbePrototypeRoute.discoveryFeed),
        );
      case _AbePrototypeRoute.disputeSupportQueue:
        return DisputeSupportQueueScreen(
          actorId: 'staff_support_01',
          actorUacGroup: AbeUacGroupId.supportAgent.code,
          disputeService: _disputeService,
          onBack: () => _goTo(_AbePrototypeRoute.masterAdminCommandCentre),
        );
      case _AbePrototypeRoute.masterAdminCommandCentre:
        return MasterAdminCommandCentreScreen(
          actorId: 'admin_rio',
          adminService: _adminService,
          onBack: () => _goTo(_AbePrototypeRoute.discoveryFeed),
          onOpenDisputeQueue: () =>
              _goTo(_AbePrototypeRoute.disputeSupportQueue),
        );
      case _AbePrototypeRoute.discoveryFeed:
        return DiscoveryFeedScreen(
          key: ValueKey<String>('feed_${_activeCityFilter}_$_catalogVersion'),
          initialCityFilter: _activeCityFilter,
          seedItems: _repository.items,
          onOpenAuthOrSwitchRole: () =>
              _goTo(_AbePrototypeRoute.welcomeAuth),
          onSelectContract: (contract) {
            setState(() {
              _selectedContract = contract;
              _currentRoute = _AbePrototypeRoute.visualContractDetail;
            });
          },
          onOpenTechPortfolioUpload: () =>
              _goTo(_AbePrototypeRoute.techPortfolioUpload),
        );
    }
  }
}

class _HubSection extends StatelessWidget {
  const _HubSection({required this.title, required this.items});

  final String title;
  final List<_HubItem> items;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.only(top: 10, bottom: 6),
          child: Text(
            title.toUpperCase(),
            style: const TextStyle(
              fontFamily: BrandConfig.bodyFontFamily,
              fontSize: 11,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.8,
              color: BrandConfig.roseDark,
            ),
          ),
        ),
        for (final item in items)
          ListTile(
            dense: true,
            contentPadding: const EdgeInsets.symmetric(horizontal: 6),
            leading: Icon(item.icon, color: BrandConfig.espresso, size: 20),
            title: Text(
              item.label,
              style: const TextStyle(
                fontFamily: BrandConfig.bodyFontFamily,
                fontSize: 14,
                fontWeight: FontWeight.w600,
                color: BrandConfig.espresso,
              ),
            ),
            trailing: const Icon(
              Icons.chevron_right_rounded,
              color: BrandConfig.textMuted,
              size: 18,
            ),
            onTap: item.onTap,
          ),
      ],
    );
  }
}

class _HubItem {
  const _HubItem({
    required this.label,
    required this.icon,
    required this.onTap,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
}
