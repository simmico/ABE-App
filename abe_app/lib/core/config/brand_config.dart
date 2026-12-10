import 'package:material_ui/material_ui.dart';

/// Central brand and aesthetic configuration for Glossit.
///
/// Holds the brand name, tagline, launch cities, asset paths, typography families,
/// and the official Warm Luxury ("Dusty Rose & Alabaster Studio") colour palette
/// so they can be managed from a single source of truth.
abstract final class BrandConfig {
  /// Full official brand name.
  static const String appName = 'Glossit';

  /// Short brand name for compact badges and headers.
  static const String shortName = 'Glossit';

  /// Official brand tagline in UK/South African English (zero em-dashes).
  static const String tagline =
      'Book the exact nail look you love. Verified beauty studios in Cape Town and Johannesburg.';

  /// Venue safety statement displayed on discovery and booking screens.
  static const String venueSafetyStatement =
      'Every appointment takes place at a verified commercial studio or partner salon. '
      'No residential house calls are permitted.';

  /// Co-founder names for internal admin and brand credits.
  static const String founderBrandAndCptOps = 'Aqeelah';
  static const String founderTechAndJhbOps = 'Rio';

  /// Supported launch city codes and labels.
  static const List<String> launchCityCodes = <String>['CPT', 'JHB'];

  static const Map<String, String> cityDisplayNames = <String, String>{
    'CPT': 'Cape Town (CPT)',
    'JHB': 'Johannesburg (JHB)',
  };

  /// Asset paths (swappable in one place).
  static const String logoPrimaryAsset =
      'assets/branding/glossit_logo_primary.svg';
  static const String logoMonogramAsset =
      'assets/branding/glossit_monogram.svg';
  static const String certifiedProSealAsset =
      'assets/branding/certified_pro_seal.svg';

  /// Typography families.
  static const String signatureFontFamily = 'Alex Brush';
  static const String headingFontFamily = 'Cormorant Garamond';
  static const String bodyFontFamily = 'Plus Jakarta Sans';

  // ---------------------------------------------------------------------------
  // Official Glossit Colour Tokens ("Dusty Rose & Alabaster Studio")
  // ---------------------------------------------------------------------------

  /// Primary app scaffold background (warm alabaster cream, `#FAF6F5`).
  static const Color bgCream = Color(0xFFFAF6F5);

  /// Pure elevated card and sheet surface (`#FFFFFF`).
  static const Color surfaceCard = Color(0xFFFFFFFF);

  /// Highlight backgrounds, active selection pills, and soft badges (`#F5E6E8`).
  static const Color blushSoft = Color(0xFFF5E6E8);

  /// Primary CTA buttons, active toggles, and progress fills (`#C87D87`).
  static const Color rosePrimary = Color(0xFFC87D87);

  /// Pressed states, high-contrast badge text, and interactive links (`#A65E68`).
  static const Color roseDark = Color(0xFFA65E68);

  /// Secondary accents, Certified Pro seal borders, and Salon Partner tags (`#B89278`).
  static const Color champagne = Color(0xFFB89278);

  /// Primary typography and contrast pills (`#2B2123`).
  static const Color espresso = Color(0xFF2B2123);

  /// Subtitles, durations, and secondary metadata (`#6E5A5D`).
  static const Color textMuted = Color(0xFF6E5A5D);

  /// 1px card borders and warm hairline dividers (`#EADCD9`).
  static const Color borderWarm = Color(0xFFEADCD9);

  /// Verified badges, PIN confirmation, and completed states (`#5E8C76`).
  static const Color sageSuccess = Color(0xFF5E8C76);

  /// Warm terracotta error colour for validation and dispute alerts (`#B85450`).
  static const Color errorTerracotta = Color(0xFFB85450);

  /// Soft sage tint for verified and completed status surfaces (`#EAF2EE`).
  static const Color sageSoft = Color(0xFFEAF2EE);

  /// Soft terracotta tint for error and lockout banners (`#FCECEC`).
  static const Color errorSoft = Color(0xFFFCECEC);

  /// Soft warm champagne tint for offline queue and notice cards (`#FFF8EE`).
  static const Color champagneSoft = Color(0xFFFFF8EE);

  // ---------------------------------------------------------------------------
  // Component Radii & Shadows
  // ---------------------------------------------------------------------------

  static const double cardRadius = 18.0;
  static const double largeCardRadius = 22.0;
  static const double inputRadius = 14.0;
  static const double pillRadius = 999.0;

  /// Soft espresso elevation shadow (`rgba(43, 33, 35, 0.05)`).
  static const List<BoxShadow> softCardShadow = <BoxShadow>[
    BoxShadow(
      color: Color(0x0D2B2123),
      blurRadius: 18,
      offset: Offset(0, 6),
    ),
  ];

  /// Platform fee percentage (15%) and cancellation split constants.
  /// Phase 1 launch policy: 100% credited to Client Glossit Wallet (0% client fee).
  static const double platformFeeRate = 0.15;
  static const double clientLateCancelWalletRefundRate = 1.00;
  static const double clientLateCancelTechCompensationRate = 0.00;
  static const double techCancelClientWalletRefundRate = 1.00;

  /// Formats a duration in minutes into a human-friendly hours/minutes label
  /// (e.g. `105` -> `1h 45m`, `60` -> `1h`, `45` -> `45m`).
  static String formatDuration(int minutes) {
    final safe = minutes < 0 ? 0 : minutes;
    final hours = safe ~/ 60;
    final mins = safe % 60;
    if (hours == 0) return '${mins}m';
    if (mins == 0) return '${hours}h';
    return '${hours}h ${mins}m';
  }
}
