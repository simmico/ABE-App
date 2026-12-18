import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/device_location_service.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../booking/domain/models/booking_modifier.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../domain/models/visual_contract_item.dart';
import '../widgets/discovery_feed_skeleton.dart';

enum _ExplorePriceFilter {
  all('All Prices'),
  under400('Under R400'),
  r400To500('R400 to R500'),
  over500('R500+');

  const _ExplorePriceFilter(this.label);
  final String label;

  bool matches(int priceZar) {
    switch (this) {
      case _ExplorePriceFilter.all:
        return true;
      case _ExplorePriceFilter.under400:
        return priceZar < 400;
      case _ExplorePriceFilter.r400To500:
        return priceZar >= 400 && priceZar <= 500;
      case _ExplorePriceFilter.over500:
        return priceZar > 500;
    }
  }
}

/// Client Discovery Feed showing nearby nail artists for the client's active city.
///
/// Groups looks by artist with an in-card swipeable carousel (showing a peek of
/// the next look on the right), price filtering with propagation into the artist
/// booking screen, and "Near You" distance sorting.
class DiscoveryFeedScreen extends StatefulWidget {
  const DiscoveryFeedScreen({
    super.key,
    this.initialCityFilter = 'CPT',
    this.seedItems,
    this.verifiedVenues,
    this.isLoading = false,
    this.onOpenAuthOrSwitchRole,
    this.onSelectContract,
    this.onSelectArtistLook,
    this.onOpenTechPortfolioUpload,
    this.onCityAutoDetected,
    this.locationResolver,
    this.appBarActions,
  });

  /// Active city code: `'CPT'`, `'JHB'`, or `'ALL'`.
  final String initialCityFilter;
  final List<VisualContractItem>? seedItems;
  final List<CommercialVenue>? verifiedVenues;
  final bool isLoading;
  final VoidCallback? onOpenAuthOrSwitchRole;
  final void Function(VisualContractItem item)? onSelectContract;
  final void Function({
    required VisualContractItem selectedLook,
    required List<VisualContractItem> artistLooks,
    required List<VisualContractItem> allArtistLooks,
    String? activeFilterLabel,
  })? onSelectArtistLook;
  final VoidCallback? onOpenTechPortfolioUpload;
  final ValueChanged<String>? onCityAutoDetected;
  final Future<DeviceCoordinates?> Function()? locationResolver;
  final List<Widget>? appBarActions;

  /// Realistic Cape Town (`CPT`) and Johannesburg (`JHB`) nail look seed data.
  static List<VisualContractItem> buildDefaultSeedCatalog() {
    final standardModifiers = BookingModifier.standardPresets()
        .map((m) => m.toContractModifier())
        .toList();

    return <VisualContractItem>[
      VisualContractItem(
        id: 'vc_cpt_01',
        techId: 'tech_cpt_01',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_biab_french.jpg',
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
        id: 'vc_cpt_01b',
        techId: 'tech_cpt_01',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_sheer_rose.jpg',
        title: 'Clean Cuticle Sheer Rose BIAB',
        basePriceZar: 360,
        baseDurationMinutes: 70,
        city: 'CPT',
        venueId: 'venue_cpt_gardens_04',
        venueName: 'Kloof Botanica Nail Bar, Gardens',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Natural BIAB Overlay',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_01c',
        techId: 'tech_cpt_01',
        techDisplayName: 'Nadia Jacobs',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_chrome_stiletto.jpg',
        title: 'Pearl Glazed Chrome Almond Extensions',
        basePriceZar: 560,
        baseDurationMinutes: 115,
        city: 'CPT',
        venueId: 'venue_cpt_gardens_04',
        venueName: 'Kloof Botanica Nail Bar, Gardens',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Gel-X & Chrome',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_01',
        techId: 'tech_jhb_01',
        techDisplayName: 'Lerato Khumalo',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/jhb/lerato_glazed_gelx.jpg',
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
        id: 'vc_jhb_01b',
        techId: 'tech_jhb_01',
        techDisplayName: 'Lerato Khumalo',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/jhb/lerato_milky_biab.jpg',
        title: 'Soft Milky BIAB Short Square',
        basePriceZar: 380,
        baseDurationMinutes: 75,
        city: 'JHB',
        venueId: 'venue_jhb_rosebank_01',
        venueName: 'House of Alabaster, Rosebank',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Natural BIAB Overlay',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_02',
        techId: 'tech_cpt_02',
        techDisplayName: 'Amina Abrahams',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/cpt/amina_blush_ombre.jpg',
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
        id: 'vc_cpt_02b',
        techId: 'tech_cpt_02',
        techDisplayName: 'Amina Abrahams',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/cpt/amina_gold_foil.jpg',
        title: 'Champagne & Gold Leaf Sculpted Acrylic',
        basePriceZar: 490,
        baseDurationMinutes: 95,
        city: 'CPT',
        venueId: 'venue_cpt_claremont_02',
        venueName: 'Cavendish Lane Nail Bar, Claremont',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_02',
        techId: 'tech_jhb_02',
        techDisplayName: 'Thando Mokoena',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/jhb/thando_tortoiseshell.jpg',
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
        photoUrl: 'https://assets.glossit.co.za/cpt/chloe_clean_cuticle.jpg',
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
        id: 'vc_cpt_03b',
        techId: 'tech_cpt_03',
        techDisplayName: 'Chloe van der Merwe',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_biab_french.jpg',
        title: 'Classic Crisp White Micro French',
        basePriceZar: 370,
        baseDurationMinutes: 75,
        city: 'CPT',
        venueId: 'venue_cpt_seapoint_01',
        venueName: 'Atelier Rose Studio, Sea Point',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'BIAB & Micro French',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_04',
        techId: 'tech_cpt_04',
        techDisplayName: 'Kayla Hendricks',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/cpt/amina_gold_foil.jpg',
        title: 'Espresso Gel & Delicate Gold Foil',
        basePriceZar: 470,
        baseDurationMinutes: 90,
        city: 'CPT',
        venueId: 'venue_cpt_gardens_04',
        venueName: 'Kloof Botanica Nail Bar, Gardens',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_04b',
        techId: 'tech_cpt_04',
        techDisplayName: 'Kayla Hendricks',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_chrome_stiletto.jpg',
        title: 'Warm Champagne Glazed Almond Set',
        basePriceZar: 510,
        baseDurationMinutes: 100,
        city: 'CPT',
        venueId: 'venue_cpt_claremont_02',
        venueName: 'Cavendish Lane Nail Bar, Claremont',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Gel-X & Chrome',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_05',
        techId: 'tech_cpt_05',
        techDisplayName: 'Tarryn September',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/cpt/thando_tortoiseshell.jpg',
        title: 'Amber Tortoiseshell & Warm Nude',
        basePriceZar: 460,
        baseDurationMinutes: 90,
        city: 'CPT',
        venueId: 'venue_cpt_greenpoint_05',
        venueName: 'Somerset Silk Studio, Green Point',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_05b',
        techId: 'tech_cpt_05',
        techDisplayName: 'Tarryn September',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_sheer_rose.jpg',
        title: 'Sheer Rose Gloss Rubber Base',
        basePriceZar: 350,
        baseDurationMinutes: 65,
        city: 'CPT',
        venueId: 'venue_cpt_seapoint_01',
        venueName: 'Atelier Rose Studio, Sea Point',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Natural BIAB Overlay',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_06',
        techId: 'tech_cpt_06',
        techDisplayName: 'Mia Botha',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/cpt/amina_blush_ombre.jpg',
        title: 'Milky Pink Baby Boomer Extensions',
        basePriceZar: 440,
        baseDurationMinutes: 90,
        city: 'CPT',
        venueId: 'venue_cpt_century_03',
        venueName: 'Canal Walk Partner Salon, Century City',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Structured Gel Ombre',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_06b',
        techId: 'tech_cpt_06',
        techDisplayName: 'Mia Botha',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_biab_french.jpg',
        title: 'Soft Almond French Builder Gel',
        basePriceZar: 410,
        baseDurationMinutes: 85,
        city: 'CPT',
        venueId: 'venue_cpt_gardens_04',
        venueName: 'Kloof Botanica Nail Bar, Gardens',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'BIAB & Micro French',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_07',
        techId: 'tech_cpt_07',
        techDisplayName: 'Zara Davids',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_chrome_stiletto.jpg',
        title: 'Pearl Chrome Sculpted Gel-X',
        basePriceZar: 540,
        baseDurationMinutes: 105,
        city: 'CPT',
        venueId: 'venue_cpt_claremont_02',
        venueName: 'Cavendish Lane Nail Bar, Claremont',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Gel-X Extensions & Chrome',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_07b',
        techId: 'tech_cpt_07',
        techDisplayName: 'Zara Davids',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/cpt/amina_gold_foil.jpg',
        title: 'Mocha & 24k Gold Leaf Accent Set',
        basePriceZar: 495,
        baseDurationMinutes: 95,
        city: 'CPT',
        venueId: 'venue_cpt_greenpoint_05',
        venueName: 'Somerset Silk Studio, Green Point',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_08',
        techId: 'tech_cpt_08',
        techDisplayName: 'Liyema Nkomo',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_sheer_rose.jpg',
        title: 'Short Natural Dusty Rose BIAB',
        basePriceZar: 310,
        baseDurationMinutes: 60,
        city: 'CPT',
        venueId: 'venue_cpt_gardens_04',
        venueName: 'Kloof Botanica Nail Bar, Gardens',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Natural BIAB Overlay',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_08b',
        techId: 'tech_cpt_08',
        techDisplayName: 'Liyema Nkomo',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/cpt/amina_blush_ombre.jpg',
        title: 'Soft Blush Sheer Ombre Overlay',
        basePriceZar: 360,
        baseDurationMinutes: 75,
        city: 'CPT',
        venueId: 'venue_cpt_century_03',
        venueName: 'Canal Walk Partner Salon, Century City',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Structured Gel Ombre',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_09',
        techId: 'tech_cpt_09',
        techDisplayName: 'Jade Petersen',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_biab_french.jpg',
        title: 'Editorial Ultra-Thin French BIAB',
        basePriceZar: 430,
        baseDurationMinutes: 85,
        city: 'CPT',
        venueId: 'venue_cpt_seapoint_01',
        venueName: 'Atelier Rose Studio, Sea Point',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'BIAB & Micro French',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_09b',
        techId: 'tech_cpt_09',
        techDisplayName: 'Jade Petersen',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/cpt/thando_tortoiseshell.jpg',
        title: 'Caramel Tortoiseshell French Tips',
        basePriceZar: 475,
        baseDurationMinutes: 95,
        city: 'CPT',
        venueId: 'venue_cpt_claremont_02',
        venueName: 'Cavendish Lane Nail Bar, Claremont',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_10',
        techId: 'tech_cpt_10',
        techDisplayName: 'Robyn Cloete',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/cpt/amina_blush_ombre.jpg',
        title: 'Velvet Rose Gloss Gel Overlay',
        basePriceZar: 320,
        baseDurationMinutes: 65,
        city: 'CPT',
        venueId: 'venue_cpt_greenpoint_05',
        venueName: 'Somerset Silk Studio, Green Point',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Magnetic Velvet Gel',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_cpt_10b',
        techId: 'tech_cpt_10',
        techDisplayName: 'Robyn Cloete',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/cpt/nadia_chrome_stiletto.jpg',
        title: 'Sheer Glazed Pearl Soft Gel Tips',
        basePriceZar: 420,
        baseDurationMinutes: 90,
        city: 'CPT',
        venueId: 'venue_cpt_century_03',
        venueName: 'Canal Walk Partner Salon, Century City',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Gel-X & Chrome',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_03',
        techId: 'tech_jhb_03',
        techDisplayName: 'Zinhle Dlamini',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/jhb/zinhle_velvet_cateye.jpg',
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
      VisualContractItem(
        id: 'vc_jhb_03b',
        techId: 'tech_jhb_03',
        techDisplayName: 'Zinhle Dlamini',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/jhb/nadia_sheer_rose.jpg',
        title: 'Clean Cuticle Nude Rubber Base',
        basePriceZar: 320,
        baseDurationMinutes: 60,
        city: 'JHB',
        venueId: 'venue_jhb_parkhurst_04',
        venueName: '4th Avenue Gloss Lounge, Parkhurst',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Natural BIAB Overlay',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_04',
        techId: 'tech_jhb_04',
        techDisplayName: 'Boitumelo Sithole',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/jhb/nadia_biab_french.jpg',
        title: 'Sculpted Almond Micro French BIAB',
        basePriceZar: 460,
        baseDurationMinutes: 90,
        city: 'JHB',
        venueId: 'venue_jhb_parkhurst_04',
        venueName: '4th Avenue Gloss Lounge, Parkhurst',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'BIAB & Micro French',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_04b',
        techId: 'tech_jhb_04',
        techDisplayName: 'Boitumelo Sithole',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/jhb/amina_gold_foil.jpg',
        title: 'Rich Espresso & Gold Leaf Gel-X',
        basePriceZar: 530,
        baseDurationMinutes: 105,
        city: 'JHB',
        venueId: 'venue_jhb_rosebank_01',
        venueName: 'House of Alabaster, Rosebank',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_05',
        techId: 'tech_jhb_05',
        techDisplayName: 'Naledi Mahlangu',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/jhb/amina_blush_ombre.jpg',
        title: 'Soft Blush Baby Boomer BIAB',
        basePriceZar: 410,
        baseDurationMinutes: 80,
        city: 'JHB',
        venueId: 'venue_jhb_fourways_05',
        venueName: 'Pineslopes Beauty Collective, Fourways',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Structured Gel Ombre',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_05b',
        techId: 'tech_jhb_05',
        techDisplayName: 'Naledi Mahlangu',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/jhb/nadia_chrome_stiletto.jpg',
        title: 'Glazed Champagne Almond Extensions',
        basePriceZar: 500,
        baseDurationMinutes: 100,
        city: 'JHB',
        venueId: 'venue_jhb_sandton_02',
        venueName: 'Sandton Square Studio, Sandton',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Gel-X & Chrome',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_06',
        techId: 'tech_jhb_06',
        techDisplayName: 'Dineo Motsepe',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/jhb/thando_tortoiseshell.jpg',
        title: 'Luxury Amber Tortoiseshell Overlay',
        basePriceZar: 490,
        baseDurationMinutes: 95,
        city: 'JHB',
        venueId: 'venue_jhb_rosebank_01',
        venueName: 'House of Alabaster, Rosebank',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_06b',
        techId: 'tech_jhb_06',
        techDisplayName: 'Dineo Motsepe',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/jhb/nadia_sheer_rose.jpg',
        title: 'Russian Cuticle Sheer Rose BIAB',
        basePriceZar: 390,
        baseDurationMinutes: 75,
        city: 'JHB',
        venueId: 'venue_jhb_melville_03',
        venueName: '7th Street Beauty Collective, Melville',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Natural BIAB Overlay',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_07',
        techId: 'tech_jhb_07',
        techDisplayName: 'Kgalalelo Mashaba',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/jhb/amina_gold_foil.jpg',
        title: 'Dark Chocolate & Gold Foil Almond',
        basePriceZar: 470,
        baseDurationMinutes: 90,
        city: 'JHB',
        venueId: 'venue_jhb_parkhurst_04',
        venueName: '4th Avenue Gloss Lounge, Parkhurst',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_07b',
        techId: 'tech_jhb_07',
        techDisplayName: 'Kgalalelo Mashaba',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/jhb/nadia_biab_french.jpg',
        title: 'Clean Milky White Micro French',
        basePriceZar: 420,
        baseDurationMinutes: 80,
        city: 'JHB',
        venueId: 'venue_jhb_fourways_05',
        venueName: 'Pineslopes Beauty Collective, Fourways',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'BIAB & Micro French',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_08',
        techId: 'tech_jhb_08',
        techDisplayName: 'Bianca Ferreira',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/jhb/nadia_sheer_rose.jpg',
        title: 'Natural Gloss Squoval Rubber Base',
        basePriceZar: 300,
        baseDurationMinutes: 60,
        city: 'JHB',
        venueId: 'venue_jhb_fourways_05',
        venueName: 'Pineslopes Beauty Collective, Fourways',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Natural BIAB Overlay',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_08b',
        techId: 'tech_jhb_08',
        techDisplayName: 'Bianca Ferreira',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/jhb/amina_blush_ombre.jpg',
        title: 'Soft Pink Ombre Gel Extensions',
        basePriceZar: 410,
        baseDurationMinutes: 90,
        city: 'JHB',
        venueId: 'venue_jhb_parkhurst_04',
        venueName: '4th Avenue Gloss Lounge, Parkhurst',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Structured Gel Ombre',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_09',
        techId: 'tech_jhb_09',
        techDisplayName: 'Ayanda Zulu',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/jhb/nadia_chrome_stiletto.jpg',
        title: 'Champagne Glaze Soft Gel Extensions',
        basePriceZar: 510,
        baseDurationMinutes: 100,
        city: 'JHB',
        venueId: 'venue_jhb_sandton_02',
        venueName: 'Sandton Square Studio, Sandton',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'Gel-X Extensions & Chrome',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_09b',
        techId: 'tech_jhb_09',
        techDisplayName: 'Ayanda Zulu',
        techTierBadge: TechTierBadge.verified,
        photoUrl: 'https://assets.glossit.co.za/jhb/thando_tortoiseshell.jpg',
        title: 'Autumn Tortoiseshell & Nude Set',
        basePriceZar: 465,
        baseDurationMinutes: 90,
        city: 'JHB',
        venueId: 'venue_jhb_fourways_05',
        venueName: 'Pineslopes Beauty Collective, Fourways',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Hand-Painted Nail Art',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_10',
        techId: 'tech_jhb_10',
        techDisplayName: 'Refilwe Modise',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/jhb/amina_blush_ombre.jpg',
        title: 'Blush Quartz Structured BIAB',
        basePriceZar: 350,
        baseDurationMinutes: 70,
        city: 'JHB',
        venueId: 'venue_jhb_melville_03',
        venueName: '7th Street Beauty Collective, Melville',
        venueType: CommercialVenueType.partnerSalon,
        styleCategory: 'Structured Gel Ombre',
        allowedModifiers: standardModifiers,
      ),
      VisualContractItem(
        id: 'vc_jhb_10b',
        techId: 'tech_jhb_10',
        techDisplayName: 'Refilwe Modise',
        techTierBadge: TechTierBadge.rising,
        photoUrl: 'https://assets.glossit.co.za/jhb/nadia_biab_french.jpg',
        title: 'Crisp Micro French Natural Overlay',
        basePriceZar: 380,
        baseDurationMinutes: 75,
        city: 'JHB',
        venueId: 'venue_jhb_rosebank_01',
        venueName: 'House of Alabaster, Rosebank',
        venueType: CommercialVenueType.verifiedStudio,
        styleCategory: 'BIAB & Micro French',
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
    'venue_cpt_claremont_02': (-33.9806, 18.4650),
    'venue_cpt_century_03': (-33.8934, 18.5117),
    'venue_cpt_gardens_04': (-33.9316, 18.4112),
    'venue_cpt_greenpoint_05': (-33.9097, 18.4095),
    'venue_jhb_rosebank_01': (-26.1467, 28.0416),
    'venue_jhb_sandton_02': (-26.1076, 28.0567),
    'venue_jhb_melville_03': (-26.1763, 28.0063),
    'venue_jhb_parkhurst_04': (-26.1404, 28.0169),
    'venue_jhb_fourways_05': (-26.0175, 28.0085),
  };

  late String _cityFilter;
  _ExplorePriceFilter _priceFilter = _ExplorePriceFilter.all;
  late List<VisualContractItem> _catalog;
  late Map<String, (double, double)> _venueCoords;
  DeviceCoordinates? _liveUserCoords;

  String? get _activeFilterLabel =>
      _priceFilter == _ExplorePriceFilter.all ? null : _priceFilter.label;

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
    final cityMatches = _catalog.where((item) {
      if (_cityFilter != 'ALL' && item.city != _cityFilter) {
        return false;
      }
      return true;
    }).toList();

    final Map<String, List<VisualContractItem>> allByArtist =
        <String, List<VisualContractItem>>{};
    for (final item in cityMatches) {
      allByArtist.putIfAbsent(item.techId, () => <VisualContractItem>[]).add(item);
    }

    final filteredMatches = cityMatches
        .where((item) => _priceFilter.matches(item.basePriceZar))
        .toList();

    final Map<String, List<VisualContractItem>> grouped =
        <String, List<VisualContractItem>>{};
    for (final item in filteredMatches) {
      grouped.putIfAbsent(item.techId, () => <VisualContractItem>[]).add(item);
    }

    final artists = grouped.entries.map((entry) {
      final looks = entry.value;
      looks.sort((a, b) => a.basePriceZar.compareTo(b.basePriceZar));
      final allLooks = List<VisualContractItem>.of(
        allByArtist[entry.key] ?? looks,
      )..sort((a, b) => a.basePriceZar.compareTo(b.basePriceZar));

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
        allCityLooks: allLooks,
      );
    }).toList();

    artists.sort((a, b) {
      final da = a.nearestDistanceKm ?? 9999.0;
      final db = b.nearestDistanceKm ?? 9999.0;
      return da.compareTo(db);
    });
    return artists;
  }

  void _handleSelectArtistLook(
    _NearbyArtistSummary artist,
    VisualContractItem selectedLook,
  ) {
    if (widget.onSelectArtistLook != null) {
      widget.onSelectArtistLook!(
        selectedLook: selectedLook,
        artistLooks: artist.looks,
        allArtistLooks: artist.allCityLooks,
        activeFilterLabel: _activeFilterLabel,
      );
      return;
    }
    widget.onSelectContract?.call(selectedLook);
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
                    const SizedBox(height: 12),
                    SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: <Widget>[
                          for (final filter in _ExplorePriceFilter.values) ...<Widget>[
                            ChoiceChip(
                              key: Key('price_filter_${filter.name}'),
                              label: Text(filter.label),
                              selected: _priceFilter == filter,
                              selectedColor: BrandConfig.blushSoft,
                              backgroundColor: BrandConfig.surfaceCard,
                              side: BorderSide(
                                color: _priceFilter == filter
                                    ? BrandConfig.rosePrimary
                                    : BrandConfig.borderWarm,
                              ),
                              labelStyle: textTheme.labelMedium?.copyWith(
                                color: _priceFilter == filter
                                    ? BrandConfig.roseDark
                                    : BrandConfig.espresso,
                                fontWeight: FontWeight.w700,
                              ),
                              onSelected: (_) {
                                setState(() => _priceFilter = filter);
                              },
                            ),
                            const SizedBox(width: 8),
                          ],
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (widget.isLoading)
              const SliverToBoxAdapter(
                child: DiscoveryFeedSkeletonGrid(),
              )
            else if (artists.isEmpty)
              SliverFillRemaining(
                hasScrollBody: false,
                child: _buildEmptyState(textTheme, cityLabel),
              )
            else
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 32),
                sliver: SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final artist = artists[index];
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 16),
                        child: _NearbyArtistCard(
                          key: ValueKey<String>(
                            'artist_swipe_card_${artist.techId}_${_priceFilter.name}_${artist.looks.length}',
                          ),
                          artist: artist,
                          onSelectLook: (look) =>
                              _handleSelectArtistLook(artist, look),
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

  Widget _buildEmptyState(TextTheme textTheme, String cityLabel) {
    final bool hasPriceFilter = _priceFilter != _ExplorePriceFilter.all;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(
              hasPriceFilter
                  ? Icons.filter_alt_off_outlined
                  : Icons.spa_outlined,
              size: 44,
              color: BrandConfig.rosePrimary,
            ),
            const SizedBox(height: 12),
            Text(
              hasPriceFilter
                  ? 'No looks available at ${_priceFilter.label}'
                  : 'No verified nail looks in $cityLabel yet',
              textAlign: TextAlign.center,
              style: textTheme.headlineMedium,
            ),
            const SizedBox(height: 6),
            Text(
              hasPriceFilter
                  ? 'Clear the active price filter to browse all verified nail looks in your city.'
                  : 'New Cape Town and Johannesburg artists are onboarding soon. You can switch your preferred city anytime in Profile -> Settings.',
              textAlign: TextAlign.center,
              style: textTheme.bodyMedium,
            ),
            if (hasPriceFilter) ...<Widget>[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                key: const Key('discovery_clear_filters_button'),
                onPressed: () =>
                    setState(() => _priceFilter = _ExplorePriceFilter.all),
                icon: const Icon(Icons.close_rounded, size: 18),
                label: const Text('Clear filters'),
              ),
            ],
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
    required this.allCityLooks,
  });

  final String techId;
  final String techDisplayName;
  final TechTierBadge tierBadge;
  final String city;
  final String nearestAreaLabel;
  final double? nearestDistanceKm;
  final int startingPriceZar;
  final List<VisualContractItem> looks;
  final List<VisualContractItem> allCityLooks;
}

class _NearbyArtistCard extends StatefulWidget {
  const _NearbyArtistCard({
    super.key,
    required this.artist,
    required this.onSelectLook,
  });

  final _NearbyArtistSummary artist;
  final ValueChanged<VisualContractItem> onSelectLook;

  @override
  State<_NearbyArtistCard> createState() => _NearbyArtistCardState();
}

class _NearbyArtistCardState extends State<_NearbyArtistCard> {
  late PageController _pageController;
  int _activeIndex = 0;

  @override
  void initState() {
    super.initState();
    _pageController = PageController(
      viewportFraction: widget.artist.looks.length > 1 ? 0.86 : 1.0,
    );
  }

  @override
  void didUpdateWidget(covariant _NearbyArtistCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_activeIndex >= widget.artist.looks.length) {
      _activeIndex = 0;
    }
    if ((oldWidget.artist.looks.length > 1) !=
        (widget.artist.looks.length > 1)) {
      _pageController.dispose();
      _pageController = PageController(
        initialPage: _activeIndex,
        viewportFraction: widget.artist.looks.length > 1 ? 0.86 : 1.0,
      );
    }
  }

  @override
  void dispose() {
    _pageController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final artist = widget.artist;
    final bool isCertifiedPro = artist.tierBadge == TechTierBadge.certifiedPro;
    final bool hasMultipleLooks = artist.looks.length > 1;
    final VisualContractItem activeLook =
        artist.looks[_activeIndex.clamp(0, artist.looks.length - 1)];

    return Semantics(
      button: true,
      label:
          '${artist.techDisplayName}, ${activeLook.title}, ${activeLook.formattedBasePrice}',
      child: Container(
        key: Key('artist_card_${artist.techId}'),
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
            SizedBox(
              height: 204,
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  PageView.builder(
                    key: Key('artist_looks_pager_${artist.techId}'),
                    controller: _pageController,
                    padEnds: false,
                    itemCount: artist.looks.length,
                    onPageChanged: (index) {
                      setState(() => _activeIndex = index);
                    },
                    itemBuilder: (context, lookIndex) {
                      final look = artist.looks[lookIndex];
                      final isLast = lookIndex == artist.looks.length - 1;
                      return Padding(
                        padding: EdgeInsets.only(
                          right: hasMultipleLooks && !isLast ? 8 : 0,
                        ),
                        child: GestureDetector(
                          key: Key('artist_look_slide_${look.id}'),
                          onTap: () => widget.onSelectLook(look),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: lookIndex.isEven
                                    ? const <Color>[
                                        BrandConfig.blushSoft,
                                        Color(0xFFEED5D9),
                                        Color(0xFFE7CFC6),
                                      ]
                                    : const <Color>[
                                        Color(0xFFF3E4E0),
                                        Color(0xFFE9D2D6),
                                        Color(0xFFE2C7BE),
                                      ],
                              ),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                Center(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 16,
                                    ),
                                    child: Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: <Widget>[
                                        Container(
                                          width: 52,
                                          height: 52,
                                          decoration: BoxDecoration(
                                            color: const Color(0xE6FFFFFF),
                                            shape: BoxShape.circle,
                                            border: Border.all(
                                              color: BrandConfig.borderWarm,
                                            ),
                                          ),
                                          child: const Icon(
                                            Icons.spa_outlined,
                                            color: BrandConfig.roseDark,
                                            size: 26,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          look.styleCategory,
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style:
                                              textTheme.labelMedium?.copyWith(
                                            color: BrandConfig.espresso,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                                if (BrandConfig.localSampleAssetForUrl(
                                        look.photoUrl) !=
                                    null)
                                  Positioned.fill(
                                    child: Image.asset(
                                      BrandConfig.localSampleAssetForUrl(
                                          look.photoUrl)!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox.shrink(),
                                    ),
                                  )
                                else if (look.photoUrl.trim().startsWith('http'))
                                  Positioned.fill(
                                    child: Image.network(
                                      look.photoUrl.trim(),
                                      fit: BoxFit.cover,
                                      loadingBuilder:
                                          (context, child, loadingProgress) {
                                        if (loadingProgress == null) {
                                          return child;
                                        }
                                        return const SizedBox.shrink();
                                      },
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                                Positioned(
                                  left: 12,
                                  bottom: 12,
                                  child: Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    decoration: BoxDecoration(
                                      color: const Color(0xF2FAF6F5),
                                      borderRadius: BorderRadius.circular(
                                        BrandConfig.pillRadius,
                                      ),
                                      border: Border.all(
                                        color: BrandConfig.borderWarm,
                                      ),
                                    ),
                                    child: Text(
                                      '${look.formattedBasePrice} \u2022 ${BrandConfig.formatDuration(look.baseDurationMinutes)}',
                                      style: textTheme.labelSmall?.copyWith(
                                        color: BrandConfig.espresso,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                  Positioned(
                    top: 12,
                    left: 12,
                    child: IgnorePointer(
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
                  ),
                  if (artist.nearestDistanceKm != null)
                    Positioned(
                      top: 12,
                      right: 12,
                      child: IgnorePointer(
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
                    ),
                  if (hasMultipleLooks)
                    Positioned(
                      right: 12,
                      bottom: 12,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xD92B2123),
                            borderRadius:
                                BorderRadius.circular(BrandConfig.pillRadius),
                          ),
                          child: Text(
                            '${_activeIndex + 1} / ${artist.looks.length}',
                            key: Key('artist_look_counter_${artist.techId}'),
                            style: textTheme.labelSmall?.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            if (hasMultipleLooks)
              Padding(
                padding: const EdgeInsets.only(top: 10),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    for (int i = 0; i < artist.looks.length; i++)
                      AnimatedContainer(
                        duration: const Duration(milliseconds: 180),
                        margin: const EdgeInsets.symmetric(horizontal: 3),
                        width: i == _activeIndex ? 16 : 6,
                        height: 6,
                        decoration: BoxDecoration(
                          color: i == _activeIndex
                              ? BrandConfig.roseDark
                              : BrandConfig.borderWarm,
                          borderRadius: BorderRadius.circular(999),
                        ),
                      ),
                  ],
                ),
              ),
            InkWell(
              onTap: () => widget.onSelectLook(activeLook),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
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
                              activeLook.formattedBasePrice,
                              key: Key('artist_active_price_${artist.techId}'),
                              style: textTheme.titleMedium?.copyWith(
                                fontWeight: FontWeight.w800,
                                color: BrandConfig.espresso,
                              ),
                            ),
                            Text(
                              'Est. ${BrandConfig.formatDuration(activeLook.baseDurationMinutes)}',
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
                              activeLook.title,
                              key: Key('artist_active_title_${artist.techId}'),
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
                            hasMultipleLooks ? 'Swipe or book' : 'Book look',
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
            ),
          ],
        ),
      ),
    );
  }
}
