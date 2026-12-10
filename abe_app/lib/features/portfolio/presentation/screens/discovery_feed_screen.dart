import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/device_location_service.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../domain/models/visual_contract_item.dart';

/// Client Discovery Feed showing nearby nail artists for the client's active city.
///
/// Defaults to "Near You" distance sorting using venue coordinates (R0 API cost).
/// City changes are managed via Profile -> Settings (or automatic GPS once wired).
class DiscoveryFeedScreen extends StatefulWidget {
  const DiscoveryFeedScreen({
    super.key,
    this.initialCityFilter = 'CPT',
    this.seedItems,
    this.verifiedVenues,
    this.onOpenAuthOrSwitchRole,
    this.onSelectContract,
    this.onOpenTechPortfolioUpload,
    this.onCityAutoDetected,
    this.locationResolver,
    this.appBarActions,
  });

  /// Active city code: `'CPT'`, `'JHB'`, or `'ALL'`.
  final String initialCityFilter;
  final List<VisualContractItem>? seedItems;
  final List<CommercialVenue>? verifiedVenues;
  final VoidCallback? onOpenAuthOrSwitchRole;
  final void Function(VisualContractItem item)? onSelectContract;
  final VoidCallback? onOpenTechPortfolioUpload;
  final ValueChanged<String>? onCityAutoDetected;
  final Future<DeviceCoordinates?> Function()? locationResolver;
  final List<Widget>? appBarActions;

  /// Realistic Cape Town (`CPT`) and Johannesburg (`JHB`) nail look seed data.
  static List<VisualContractItem> buildDefaultSeedCatalog() {
    final standardModifiers = <ContractModifier>[
      ContractModifier(
        id: 'mod_soak_off',
        name: 'Soak-Off / Removal',
        additionalPriceZar: 80,
        additionalDurationMinutes: 30,
      ),
      ContractModifier(
        id: 'mod_extra_length',
        name: 'Extra Length',
        additionalPriceZar: 60,
        additionalDurationMinutes: 15,
      ),
      ContractModifier(
        id: 'mod_nail_repair',
        name: 'Single Nail Repair',
        additionalPriceZar: 45,
        additionalDurationMinutes: 15,
      ),
    ];

    return <VisualContractItem>[
      VisualContractItem(
        id: 'vc_cpt_01',
        techId: 'tech_cpt_01',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.abe.co.za/cpt/nadia_biab_french.jpg',
        title: 'Sculpted Almond BIAB & Micro French',
        basePriceZar: 450,
        baseDurationMinutes: 90,
        city: 'CPT',
        venueId: 'venue_cpt_seapoint_01',
        venueName: 'Atelier Rose Studio, Sea Point',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'BIAB & Micro French',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_01',
        techId: 'tech_jhb_01',
        techDisplayName: 'Lerato Khumalo',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.abe.co.za/jhb/lerato_glazed_gelx.jpg',
        title: 'Champagne Glazed Gel-X Extensions',
        basePriceZar: 520,
        baseDurationMinutes: 105,
        city: 'JHB',
        venueId: 'venue_jhb_rosebank_01',
        venueName: 'House of Alabaster, Rosebank',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Gel-X Extensions & Chrome',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_02',
        techId: 'tech_cpt_02',
        techDisplayName: 'Amina Abrahams',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.abe.co.za/cpt/amina_blush_ombre.jpg',
        title: 'Soft Blush Baby Boomer Gel Overlay',
        basePriceZar: 390,
        baseDurationMinutes: 75,
        city: 'CPT',
        venueId: 'venue_cpt_claremont_02',
        venueName: 'Cavendish Lane Nail Bar, Claremont',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Structured Gel Ombre',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_02',
        techId: 'tech_jhb_02',
        techDisplayName: 'Thando Mokoena',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.abe.co.za/jhb/thando_tortoiseshell.jpg',
        title: 'Espresso & Gold Foil Tortoiseshell Set',
        basePriceZar: 480,
        baseDurationMinutes: 95,
        city: 'JHB',
        venueId: 'venue_jhb_sandton_02',
        venueName: 'Sandton Square Studio, Sandton',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_03',
        techId: 'tech_cpt_03',
        techDisplayName: 'Chloe van der Merwe',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.abe.co.za/cpt/chloe_clean_cuticle.jpg',
        title: 'Russian Manicure & Sheer Milky BIAB',
        basePriceZar: 340,
        baseDurationMinutes: 60,
        city: 'CPT',
        venueId: 'venue_cpt_century_03',
        venueName: 'Canal Walk Partner Salon, Century City',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Natural BIAB Overlay',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_03',
        techId: 'tech_jhb_03',
        techDisplayName: 'Zinhle Dlamini',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.abe.co.za/jhb/zinhle_velvet_cateye.jpg',
        title: 'Dusty Rose Magnetic Velvet Cat-Eye',
        basePriceZar: 360,
        baseDurationMinutes: 75,
        city: 'JHB',
        venueId: 'venue_jhb_melville_03',
        venueName: '7th Street Beauty Collective, Melville',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Magnetic Velvet Gel',
        allowedModifiers: standardModifiers,
      ),
    ];
  }

  @override
  State<DiscoveryFeedScreen> createState() => _DiscoveryFeedScreenState();
}

class _DiscoveryFeedScreenState extends State<DiscoveryFeedScreen> {
  // Reference demo venue coordinates (Sea Point CPT / Rosebank JHB) for R0-cost
  // Haversine "Near You" sorting when live venue coordinates are absent.
  static const Map<String, (double, double)> _defaultVenueCoords =
      <String, (double, double)>{
    'venue_cpt_seapoint_01': (-33.9180, 18.3880),
    'venue_cpt_claremont_02': (-33.9806, 18.4648),
    'venue_cpt_century_03': (-33.8934, 18.5117),
    'venue_jhb_rosebank_01': (-26.1467, 28.0416),
    'venue_jhb_sandton_02': (-26.1076, 28.0567),
    'venue_jhb_melville_03': (-26.1763, 28.0063),
  };

  late String _cityFilter;
  late List<VisualContractItem> _catalog;
  late Map<String, (double, double)> _venueCoords;
  DeviceCoordinates? _liveUserCoords;

  @override
  void initState() {
    super.initState();
    _cityFilter = widget.initialCityFilter.toUpperCase();
    _catalog =
        widget.seedItems ?? DiscoveryFeedScreen.buildDefaultSeedCatalog();
    _refreshVenueCoords();
    _resolveDeviceLocation();
  }

  void _refreshVenueCoords() {
    final resolved = Map<String, (double, double)>.of(_defaultVenueCoords);
    for (final venue in widget.verifiedVenues ?? const <CommercialVenue>[]) {
      if (venue.latitude != null && venue.longitude != null) {
        resolved[venue.id] = (venue.latitude!, venue.longitude!);
      }
    }
    _venueCoords = resolved;
  }

  Future<void> _resolveDeviceLocation() async {
    final resolver =
        widget.locationResolver ?? DeviceLocationService.resolveCurrentLocation;
    final coords = await resolver();
    if (!mounted || coords == null) return;
    final detectedCity = DeviceLocationService.detectLaunchCity(coords);
    setState(() {
      _liveUserCoords = coords;
      if (_cityFilter != 'ALL') {
        _cityFilter = detectedCity;
      }
    });
    widget.onCityAutoDetected?.call(detectedCity);
  }

  @override
  void didUpdateWidget(covariant DiscoveryFeedScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialCityFilter != widget.initialCityFilter) {
      _cityFilter = widget.initialCityFilter.toUpperCase();
    }
    if (oldWidget.seedItems != widget.seedItems) {
      _catalog =
          widget.seedItems ?? DiscoveryFeedScreen.buildDefaultSeedCatalog();
    }
    if (oldWidget.verifiedVenues != widget.verifiedVenues) {
      _refreshVenueCoords();
    }
  }

  double? _distanceKmFor(VisualContractItem item) {
    final coords = _venueCoords[item.venueId];
    if (coords == null) return null;
    final ref = _liveUserCoords ??
        (item.city == 'JHB'
            ? DeviceLocationService.johannesburgCentre
            : DeviceLocationService.capeTownCentre);
    return DeviceLocationService.haversineKm(
      ref.latitude,
      ref.longitude,
      coords.$1,
      coords.$2,
    );
  }

  List<_NearbyArtistSummary> get _nearbyArtists {
    final matches = _catalog.where((item) {
      if (_cityFilter != 'ALL' && item.city != _cityFilter) {
        return false;
      }
      return true;
    }).toList();

    final Map<String, List<VisualContractItem>> grouped =
        <String, List<VisualContractItem>>{};
    for (final item in matches) {
      grouped.putIfAbsent(item.techId, () => <VisualContractItem>[]).add(item);
    }

    final artists = grouped.entries.map((entry) {
      final looks = entry.value;
      looks.sort((a, b) => a.basePriceZar.compareTo(b.basePriceZar));
      VisualContractItem closestLook = looks.first;
      double? closestKm = _distanceKmFor(closestLook);
      for (final look in looks.skip(1)) {
        final km = _distanceKmFor(look);
        if (km != null && (closestKm == null || km < closestKm)) {
          closestKm = km;
          closestLook = look;
        }
      }
      return _NearbyArtistSummary(
        techId: entry.key,
        techDisplayName: closestLook.techDisplayName,
        tierBadge: closestLook.techTierBadge,
        city: closestLook.city,
        nearestAreaLabel: closestLook.venueName.contains(',')
            ? closestLook.venueName.split(',').last.trim()
            : (BrandConfig.cityDisplayNames[closestLook.city] ??
                closestLook.city),
        nearestDistanceKm: closestKm,
        startingPriceZar: looks.first.basePriceZar,
        looks: looks,
      );
    }).toList();

    artists.sort((a, b) {
      final da = a.nearestDistanceKm ?? 9999.0;
      final db = b.nearestDistanceKm ?? 9999.0;
      return da.compareTo(db);
    });
    return artists;
  }

  void _openArtistPortfolioSheet(_NearbyArtistSummary artist) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    decoration: BoxDecoration(
                      color: BrandConfig.borderWarm,
                      borderRadius: BorderRadius.circular(999),
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Row(
                  children: <Widget>[
                    CircleAvatar(
                      radius: 24,
                      backgroundColor: BrandConfig.blushSoft,
                      child: Text(
                        artist.techDisplayName.isNotEmpty
                            ? artist.techDisplayName[0].toUpperCase()
                            : 'A',
                        style: textTheme.titleLarge?.copyWith(
                          color: BrandConfig.roseDark,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            artist.techDisplayName,
                            style: textTheme.headlineSmall,
                          ),
                          const SizedBox(height: 2),
                          Text(
                            artist.nearestDistanceKm != null
                                ? '${artist.nearestAreaLabel} • ~${artist.nearestDistanceKm!.toStringAsFixed(1)} km away'
                                : artist.nearestAreaLabel,
                            style: textTheme.bodySmall?.copyWith(
                              color: BrandConfig.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  'Choose a nail set',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 10),
                for (final look in artist.looks) ...<Widget>[
                  InkWell(
                    key: Key('artist_look_option_${look.id}'),
                    borderRadius:
                        BorderRadius.circular(BrandConfig.cardRadius),
                    onTap: () {
                      Navigator.of(sheetContext).pop();
                      widget.onSelectContract?.call(look);
                    },
                    child: Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: BrandConfig.surfaceCard,
                        borderRadius:
                            BorderRadius.circular(BrandConfig.cardRadius),
                        border: Border.all(color: BrandConfig.borderWarm),
                      ),
                      child: Row(
                        children: <Widget>[
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: BrandConfig.blushSoft,
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(
                              Icons.spa_outlined,
                              color: BrandConfig.roseDark,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: <Widget>[
                                Text(
                                  look.title,
                                  style: textTheme.titleSmall?.copyWith(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  '${look.styleCategory} • Est. ${BrandConfig.formatDuration(look.baseDurationMinutes)}',
                                  style: textTheme.bodySmall?.copyWith(
                                    color: BrandConfig.textMuted,
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 10),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: <Widget>[
                              Text(
                                look.formattedBasePrice,
                                style: textTheme.titleMedium?.copyWith(
                                  fontWeight: FontWeight.w800,
                                  color: BrandConfig.espresso,
                                ),
                              ),
                              const Icon(
                                Icons.chevron_right_rounded,
                                size: 18,
                                color: BrandConfig.textMuted,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final artists = _nearbyArtists;
    final textTheme = Theme.of(context).textTheme;
    final String cityLabel = _cityFilter == 'ALL'
        ? 'Cape Town & Johannesburg'
        : (BrandConfig.cityDisplayNames[_cityFilter] ?? _cityFilter)
            .replaceAll(RegExp(r'\s*\([^)]*\)'), '');

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text(
          BrandConfig.appName,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: BrandConfig.signatureFontFamily,
            fontSize: 38,
            fontWeight: FontWeight.w400,
            height: 1.05,
            color: BrandConfig.espresso,
          ),
        ),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: CustomScrollView(
          slivers: <Widget>[
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Nail Artists Near You',
                      style: textTheme.displaySmall,
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: <Widget>[
                        const Icon(
                          Icons.near_me_outlined,
                          size: 15,
                          color: BrandConfig.roseDark,
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            _liveUserCoords != null
                                ? 'Near your location in $cityLabel'
                                : 'Showing artists closest to you in $cityLabel',
                            style: textTheme.bodyMedium?.copyWith(
                              color: BrandConfig.textMuted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (artists.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmptyState(textTheme),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final artist = artists[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 14),
                        child: _NearbyArtistCard(
                          artist: artist,
                          onOpenArtist: () {
                            if (artist.looks.length == 1 &&
                                widget.onSelectContract != null) {
                              widget.onSelectContract!(artist.looks.first);
                            } else {
                              _openArtistPortfolioSheet(artist);
                            }
                          },
                          onSelectLook: (look) {
                            widget.onSelectContract?.call(look);
                          },
                        ),
                      );
                    },
                    childCount: artists.length,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState(TextTheme textTheme) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(
              Icons.location_off_outlined,
              size: 44,
              color: BrandConfig.rosePrimary,
            ),
            const SizedBox(height: 12),
            Text(
              'No nail artists found nearby',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              'You can change your preferred city anytime in Profile -> Settings.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
          ],
        ),
      ),
    );
  }
}

class _NearbyArtistSummary {
  const _NearbyArtistSummary({
    required this.techId,
    required this.techDisplayName,
    required this.tierBadge,
    required this.city,
    required this.nearestAreaLabel,
    required this.nearestDistanceKm,
    required this.startingPriceZar,
    required this.looks,
  });

  final String techId;
  final String techDisplayName;
  final TechTierBadge tierBadge;
  final String city;
  final String nearestAreaLabel;
  final double? nearestDistanceKm;
  final int startingPriceZar;
  final List<VisualContractItem> looks;
}

class _NearbyArtistCard extends StatelessWidget {
  const _NearbyArtistCard({
    required this.artist,
    required this.onOpenArtist,
    required this.onSelectLook,
  });

  final _NearbyArtistSummary artist;
  final VoidCallback onOpenArtist;
  final ValueChanged<VisualContractItem> onSelectLook;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bool isCertifiedPro = artist.tierBadge == TechTierBadge.certifiedPro;
    final featuredLook = artist.looks.first;

    return Semantics(
      button: true,
      label: '${artist.techDisplayName}, starting from R${artist.startingPriceZar}',
      child: InkWell(
        key: Key('artist_card_${artist.techId}'),
        borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
        onTap: onOpenArtist,
        child: Container(
          decoration: BoxDecoration(
            color: BrandConfig.surfaceCard,
            borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
            border: Border.all(color: BrandConfig.borderWarm),
            boxShadow: BrandConfig.softCardShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Container(
                height: 150,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: <Color>[
                      BrandConfig.blushSoft,
                      Color(0xFFEED5D9),
                      Color(0xFFE7CFC6),
                    ],
                  ),
                ),
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: <Widget>[
                          Container(
                            width: 52,
                            height: 52,
                            decoration: BoxDecoration(
                              color: const Color(0xE6FFFFFF),
                              shape: BoxShape.circle,
                              border: Border.all(color: BrandConfig.borderWarm),
                            ),
                            child: const Icon(
                              Icons.spa_outlined,
                              color: BrandConfig.roseDark,
                              size: 26,
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            featuredLook.styleCategory,
                            style: textTheme.labelMedium?.copyWith(
                              color: BrandConfig.espresso,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Positioned(
                      top: 12,
                      left: 12,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: isCertifiedPro
                              ? BrandConfig.espresso
                              : BrandConfig.surfaceCard,
                          borderRadius:
                              BorderRadius.circular(BrandConfig.pillRadius),
                          border: Border.all(
                            color: isCertifiedPro
                                ? BrandConfig.champagne
                                : BrandConfig.borderWarm,
                          ),
                        ),
                        child: Text(
                          artist.tierBadge.label,
                          style: textTheme.labelSmall?.copyWith(
                            color: isCertifiedPro
                                ? BrandConfig.surfaceCard
                                : BrandConfig.espresso,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                    if (artist.nearestDistanceKm != null)
                      Positioned(
                        top: 12,
                        right: 12,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: BrandConfig.surfaceCard,
                            borderRadius:
                                BorderRadius.circular(BrandConfig.pillRadius),
                            border: Border.all(color: BrandConfig.borderWarm),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              const Icon(
                                Icons.near_me_rounded,
                                size: 13,
                                color: BrandConfig.roseDark,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                '~${artist.nearestDistanceKm!.toStringAsFixed(1)} km',
                                style: textTheme.labelSmall?.copyWith(
                                  color: BrandConfig.espresso,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(16),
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
                                artist.techDisplayName,
                                style: textTheme.titleLarge?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                artist.nearestAreaLabel,
                                style: textTheme.bodySmall?.copyWith(
                                  color: BrandConfig.textMuted,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: <Widget>[
                            Text(
                              'From R${artist.startingPriceZar}',
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: BrandConfig.espresso,
                              ),
                            ),
                            Text(
                              'Est. ${BrandConfig.formatDuration(featuredLook.baseDurationMinutes)}',
                              style: textTheme.bodySmall?.copyWith(
                                color: BrandConfig.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: BrandConfig.bgCream,
                        borderRadius:
                            BorderRadius.circular(BrandConfig.inputRadius),
                        border: Border.all(color: BrandConfig.borderWarm),
                      ),
                      child: Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              featuredLook.title,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: textTheme.bodySmall?.copyWith(
                                color: BrandConfig.espresso,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            artist.looks.length > 1
                                ? 'View ${artist.looks.length} sets'
                                : 'View look',
                            style: textTheme.labelMedium?.copyWith(
                              color: BrandConfig.roseDark,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const Icon(
                            Icons.chevron_right_rounded,
                            size: 16,
                            color: BrandConfig.roseDark,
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
      ),
    );
  }
}
