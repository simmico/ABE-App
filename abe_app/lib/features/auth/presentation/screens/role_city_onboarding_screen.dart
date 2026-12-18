import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../portfolio/data/repositories/visual_contract_repository.dart';
import '../../../venue/domain/models/commercial_venue.dart';

/// Role and City Onboarding selector for Glossit.
///
/// Lets new users select their launch city (`CPT` or `JHB`) and their primary
/// marketplace role (`client`, `tech`, or `salon_partner`), enforcing commercial
/// studio verification for Nail Technicians and Salon Partners.
class RoleCityOnboardingScreen extends StatefulWidget {
  const RoleCityOnboardingScreen({
    super.key,
    required this.userFullName,
    required this.userEmail,
    this.initialRole = AbeUacGroupId.client,
    this.showRoleSelector = false,
    this.availableVenues,
    this.onPartnerVenueIdsSelected,
    required this.onCompleted,
  });

  final String userFullName;
  final String userEmail;
  final AbeUacGroupId initialRole;

  /// Shows the role picker on this screen (disabled by default because users
  /// already choose their account type on [WelcomeAuthScreen]).
  final bool showRoleSelector;
  final List<CommercialVenue>? availableVenues;
  final ValueChanged<List<String>>? onPartnerVenueIdsSelected;

  final void Function({
    required String selectedCity,
    required AbeUacGroupId selectedRole,
    String? commercialVenueName,
    List<String> selectedPartnerVenues,
  }) onCompleted;

  /// Resolves selected partner venue display names back to their verified [CommercialVenue.id]s.
  static List<String> resolveVenueIds(
    List<String> selectedVenueNames,
    List<CommercialVenue> venues,
  ) {
    final ids = <String>[];
    for (final name in selectedVenueNames) {
      final match = venues.where((v) => v.name == name).firstOrNull;
      if (match != null && !ids.contains(match.id)) {
        ids.add(match.id);
      }
    }
    return ids;
  }

  @override
  State<RoleCityOnboardingScreen> createState() =>
      _RoleCityOnboardingScreenState();
}

enum _TechVenueMode { ownStudio, partnerChair }

class _RoleCityOnboardingScreenState extends State<RoleCityOnboardingScreen> {
  late List<CommercialVenue> _venues;
  String _selectedCity = 'CPT';
  late AbeUacGroupId _selectedRole;
  _TechVenueMode _techVenueMode = _TechVenueMode.partnerChair;
  final Set<String> _selectedPartnerVenueIds = <String>{};
  final TextEditingController _venueController = TextEditingController();
  String? _venueError;

  List<CommercialVenue> _partnerVenuesForCity(String city) {
    final cityVerified = _venues
        .where((v) => v.city == city && v.isVerified)
        .toList(growable: false);
    final partnerOnly = cityVerified
        .where((v) => v.type == CommercialVenueType.partnerSalon)
        .toList(growable: false);
    return partnerOnly.isNotEmpty ? partnerOnly : cityVerified;
  }

  @override
  void initState() {
    super.initState();
    _selectedRole = widget.initialRole;
    _venues = widget.availableVenues ?? VisualContractRepository().verifiedVenues;
    final initialCityVenues = _partnerVenuesForCity(_selectedCity);
    if (initialCityVenues.isNotEmpty) {
      _selectedPartnerVenueIds.add(initialCityVenues.first.id);
    }
  }

  @override
  void didUpdateWidget(covariant RoleCityOnboardingScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.availableVenues != widget.availableVenues) {
      _venues =
          widget.availableVenues ?? VisualContractRepository().verifiedVenues;
      final cityVenues = _partnerVenuesForCity(_selectedCity);
      final validIds = cityVenues.map((v) => v.id).toSet();
      _selectedPartnerVenueIds.removeWhere((id) => !validIds.contains(id));
      if (_selectedPartnerVenueIds.isEmpty && cityVenues.isNotEmpty) {
        _selectedPartnerVenueIds.add(cityVenues.first.id);
      }
    }
  }

  @override
  void dispose() {
    _venueController.dispose();
    super.dispose();
  }

  bool get _requiresVenueSetup =>
      _selectedRole == AbeUacGroupId.tech ||
      _selectedRole == AbeUacGroupId.salonPartner;

  void _selectCity(String city) {
    if (_selectedCity == city) return;
    final cityVenues = _partnerVenuesForCity(city);
    setState(() {
      _selectedCity = city;
      _selectedPartnerVenueIds.clear();
      if (cityVenues.isNotEmpty) {
        _selectedPartnerVenueIds.add(cityVenues.first.id);
      }
      _venueError = null;
    });
  }

  String _ctaLabel() {
    final cityName = _selectedCity == 'CPT' ? 'Cape Town' : 'Johannesburg';
    switch (_selectedRole) {
      case AbeUacGroupId.tech:
        return 'Open My Nail Tech Studio';
      case AbeUacGroupId.salonPartner:
        return 'Open My Salon Portal';
      default:
        return 'Browse $cityName Portfolios';
    }
  }

  void _completeOnboarding() {
    String? sanitisedVenue;
    var chosenPartnerVenueNames = <String>[];
    var chosenPartnerVenueIds = <String>[];

    if (_selectedRole == AbeUacGroupId.salonPartner ||
        (_selectedRole == AbeUacGroupId.tech &&
            _techVenueMode == _TechVenueMode.ownStudio)) {
      sanitisedVenue = InputSanitiser.sanitiseText(
        _venueController.text,
        maxLength: 140,
      );
      if (sanitisedVenue.length < 3) {
        setState(() {
          _venueError = _selectedRole == AbeUacGroupId.salonPartner
              ? 'Please enter your nail bar or salon name.'
              : 'Please enter your commercial studio name (no house calls).';
        });
        return;
      }
    } else if (_selectedRole == AbeUacGroupId.tech &&
        _techVenueMode == _TechVenueMode.partnerChair) {
      if (_selectedPartnerVenueIds.isEmpty) {
        setState(() {
          _venueError =
              'Select at least 1 approved partner salon where you can take bookings.';
        });
        return;
      }
      final cityVenues = _partnerVenuesForCity(_selectedCity);
      final selectedVenues = cityVenues
          .where((v) => _selectedPartnerVenueIds.contains(v.id))
          .toList(growable: false);
      chosenPartnerVenueNames =
          selectedVenues.map((v) => v.name).toList(growable: false);
      chosenPartnerVenueIds =
          selectedVenues.map((v) => v.id).toList(growable: false);
    }

    setState(() {
      _venueError = null;
    });

    widget.onPartnerVenueIdsSelected?.call(chosenPartnerVenueIds);
    widget.onCompleted(
      selectedCity: _selectedCity,
      selectedRole: _selectedRole,
      commercialVenueName: sanitisedVenue,
      selectedPartnerVenues: chosenPartnerVenueNames,
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        title: Text(
          widget.showRoleSelector
              ? 'Select City & Role'
              : (_requiresVenueSetup ? 'Finish Studio Setup' : 'Choose Your City'),
        ),
      ),
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Welcome, ${widget.userFullName}',
                    style: textTheme.displaySmall,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    widget.showRoleSelector
                        ? 'Choose your city and how you will use Glossit.'
                        : (_requiresVenueSetup
                            ? 'Choose your city and confirm your commercial venue details.'
                            : 'Choose your city to discover verified nail artists near you.'),
                    style: textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 24),
                  Text(
                    (widget.showRoleSelector || _requiresVenueSetup)
                        ? '1. Choose Your City'
                        : 'Choose Your City',
                    style: textTheme.titleMedium,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: _CitySelectorCard(
                          key: const Key('onboarding_city_cpt'),
                          cityCode: 'CPT',
                          title: 'Cape Town',
                          subtitle: 'Sea Point, Claremont, Century City & surrounds',
                          isSelected: _selectedCity == 'CPT',
                          onTap: () => _selectCity('CPT'),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _CitySelectorCard(
                          key: const Key('onboarding_city_jhb'),
                          cityCode: 'JHB',
                          title: 'Johannesburg',
                          subtitle: 'Sandton, Rosebank, Melville & surrounds',
                          isSelected: _selectedCity == 'JHB',
                          onTap: () => _selectCity('JHB'),
                        ),
                      ),
                    ],
                  ),
                  if (widget.showRoleSelector) ...<Widget>[
                    const SizedBox(height: 24),
                    Text(
                      '2. Confirm Your Account Type',
                      style: textTheme.titleMedium,
                    ),
                    const SizedBox(height: 12),
                    _RoleOptionTile(
                      key: const Key('onboarding_role_client'),
                      title: 'I want to get my nails done',
                      description:
                          'Browse fixed-price nail portfolios, add optional soak-off or extra length, and book instant slots at verified salons.',
                      icon: Icons.spa_outlined,
                      isSelected: _selectedRole == AbeUacGroupId.client,
                      onTap: () => setState(() {
                        _selectedRole = AbeUacGroupId.client;
                        _venueError = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    _RoleOptionTile(
                      key: const Key('onboarding_role_tech'),
                      title: "I'm a nail tech",
                      description:
                          'Post your nail portfolio with fixed pricing, work from your own studio or book Empty Chairs at partner salons, and get protected payouts.',
                      icon: Icons.brush_outlined,
                      isSelected: _selectedRole == AbeUacGroupId.tech,
                      onTap: () => setState(() {
                        _selectedRole = AbeUacGroupId.tech;
                        _venueError = null;
                      }),
                    ),
                    const SizedBox(height: 10),
                    _RoleOptionTile(
                      key: const Key('onboarding_role_salon'),
                      title: 'I own a nail bar or salon',
                      description:
                          'Use our free synced chair calendar for your own clients and earn a chair-use rate per 30 minutes (capped at 35% of look price) when vetted Glossit techs book your quiet hours.',
                      icon: Icons.storefront_outlined,
                      isSelected: _selectedRole == AbeUacGroupId.salonPartner,
                      onTap: () => setState(() {
                        _selectedRole = AbeUacGroupId.salonPartner;
                        _venueError = null;
                      }),
                    ),
                  ],
                  if (_requiresVenueSetup) ...<Widget>[
                    const SizedBox(height: 20),
                    _buildVenueSetupCard(textTheme),
                  ],
                  const SizedBox(height: 28),
                  ElevatedButton(
                    key: const Key('onboarding_continue_button'),
                    onPressed: _completeOnboarding,
                    child: Text(_ctaLabel()),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildVenueSetupCard(TextTheme textTheme) {
    final cityVenues = _partnerVenuesForCity(_selectedCity);

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            _selectedRole == AbeUacGroupId.salonPartner
                ? 'Your Nail Bar or Salon Details'
                : 'Where Will You Take Bookings?',
            style: textTheme.labelLarge,
          ),
          const SizedBox(height: 4),
          Text(
            'For client and technician safety, all Glossit appointments take place at verified commercial venues (no house calls).',
            style: textTheme.bodyMedium?.copyWith(fontSize: 13),
          ),
          const SizedBox(height: 12),
          if (_selectedRole == AbeUacGroupId.tech) ...<Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: ChoiceChip(
                    key: const Key('onboarding_tech_mode_partner'),
                    label: const Text('Partner Salon Chairs'),
                    selected: _techVenueMode == _TechVenueMode.partnerChair,
                    onSelected: (_) => setState(() {
                      _techVenueMode = _TechVenueMode.partnerChair;
                      _venueError = null;
                    }),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: ChoiceChip(
                    key: const Key('onboarding_tech_mode_studio'),
                    label: const Text('My Own Studio'),
                    selected: _techVenueMode == _TechVenueMode.ownStudio,
                    onSelected: (_) => setState(() {
                      _techVenueMode = _TechVenueMode.ownStudio;
                      _venueError = null;
                    }),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
          ],
          if (_selectedRole == AbeUacGroupId.tech &&
              _techVenueMode == _TechVenueMode.partnerChair) ...<Widget>[
            Text(
              'Select 1 to 3 approved partner venues in $_selectedCity (bring your own kit; switch cities or venues anytime in Profile):',
              style: textTheme.bodyMedium?.copyWith(fontSize: 12),
            ),
            const SizedBox(height: 10),
            if (cityVenues.isEmpty)
              Text(
                'No verified partner venues are currently listed in $_selectedCity. Switch to "My Own Studio" above to enter your studio name.',
                style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: cityVenues.map((venue) {
                  final isSelected = _selectedPartnerVenueIds.contains(venue.id);
                  return FilterChip(
                    key: Key('onboarding_partner_venue_${venue.id}'),
                    label: Text(venue.name),
                    selected: isSelected,
                    onSelected: (selected) {
                      setState(() {
                        if (selected) {
                          if (_selectedPartnerVenueIds.length < 3) {
                            _selectedPartnerVenueIds.add(venue.id);
                          }
                        } else {
                          _selectedPartnerVenueIds.remove(venue.id);
                        }
                        _venueError = null;
                      });
                    },
                  );
                }).toList(growable: false),
              ),
            if (_venueError != null) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                _venueError!,
                style: textTheme.bodyMedium?.copyWith(
                  color: BrandConfig.errorTerracotta,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ] else ...<Widget>[
            TextField(
              key: const Key('onboarding_venue_name_field'),
              controller: _venueController,
              decoration: InputDecoration(
                labelText: _selectedRole == AbeUacGroupId.salonPartner
                    ? 'Nail Bar or Salon Name'
                    : 'Commercial Studio Name',
                hintText: _selectedCity == 'CPT'
                    ? 'e.g. Atelier Rose Studio, Sea Point'
                    : 'e.g. Rosebank Nail Atelier, JHB',
                errorText: _venueError,
              ),
            ),
            if (_selectedRole == AbeUacGroupId.salonPartner) ...<Widget>[
              const SizedBox(height: 8),
              Text(
                'Once inside, you can add your chairs, invite staff with their own logins, and set your chair-use rate per 30 minutes (capped at 35% of look price).',
                style: textTheme.bodyMedium?.copyWith(fontSize: 12),
              ),
            ],
          ],
        ],
      ),
    );
  }
}

class _CitySelectorCard extends StatelessWidget {
  const _CitySelectorCard({
    super.key,
    required this.cityCode,
    required this.title,
    required this.subtitle,
    required this.isSelected,
    required this.onTap,
  });

  final String cityCode;
  final String title;
  final String subtitle;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected ? BrandConfig.blushSoft : BrandConfig.surfaceCard,
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
            border: Border.all(
              color: isSelected
                  ? BrandConfig.rosePrimary
                  : BrandConfig.borderWarm,
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? BrandConfig.rosePrimary
                          : BrandConfig.bgCream,
                      borderRadius:
                          BorderRadius.circular(BrandConfig.pillRadius),
                    ),
                    child: Text(
                      cityCode,
                      style: TextStyle(
                        fontFamily: BrandConfig.bodyFontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: isSelected
                            ? BrandConfig.surfaceCard
                            : BrandConfig.espresso,
                      ),
                    ),
                  ),
                  if (isSelected)
                    const Icon(
                      Icons.check_circle,
                      color: BrandConfig.roseDark,
                      size: 18,
                    ),
                ],
              ),
              const SizedBox(height: 12),
              Text(
                title,
                style: const TextStyle(
                  fontFamily: BrandConfig.headingFontFamily,
                  fontSize: 20,
                  fontWeight: FontWeight.w700,
                  color: BrandConfig.espresso,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: const TextStyle(
                  fontFamily: BrandConfig.bodyFontFamily,
                  fontSize: 12,
                  color: BrandConfig.textMuted,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _RoleOptionTile extends StatelessWidget {
  const _RoleOptionTile({
    super.key,
    required this.title,
    required this.description,
    required this.icon,
    required this.isSelected,
    required this.onTap,
  });

  final String title;
  final String description;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: isSelected,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        child: Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected ? BrandConfig.blushSoft : BrandConfig.surfaceCard,
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
            border: Border.all(
              color: isSelected
                  ? BrandConfig.rosePrimary
                  : BrandConfig.borderWarm,
              width: isSelected ? 1.8 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Icon(
                  icon,
                  color: isSelected
                      ? BrandConfig.roseDark
                      : BrandConfig.espresso,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(
                        fontFamily: BrandConfig.bodyFontFamily,
                        fontSize: 15,
                        fontWeight: FontWeight.w700,
                        color: BrandConfig.espresso,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      description,
                      style: const TextStyle(
                        fontFamily: BrandConfig.bodyFontFamily,
                        fontSize: 13,
                        height: 1.4,
                        color: BrandConfig.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Icon(
                isSelected
                    ? Icons.radio_button_checked
                    : Icons.radio_button_off,
                color: isSelected ? BrandConfig.roseDark : BrandConfig.textMuted,
                size: 20,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
