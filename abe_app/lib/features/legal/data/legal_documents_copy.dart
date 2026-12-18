import '../../../../core/config/brand_config.dart';

/// Isolated legal copy for POPIA Privacy Policy, Terms of Service, and the
/// 1-page Partner Salon Addendum.
///
/// Replace the draft text below and set [isDraftPendingLegalReview] to `false`
/// once lawyer-reviewed legal copy is approved for public launch.
abstract final class LegalDocumentsCopy {
  /// Flip to `false` once formal legal sign-off is complete to hide the draft banner.
  static const bool isDraftPendingLegalReview = true;

  static const String draftNoticeBanner =
      'Draft placeholder pending formal legal review before public launch.';

  static const String jurisdictionNotice =
      'Jurisdiction: Republic of South Africa (Cape Town & Johannesburg)';

  static const List<(String, String)> privacyPolicySections = <(String, String)>[
    (
      '1. POPIA Commitment',
      '${BrandConfig.appName} processes personal information in accordance with the Protection of Personal Information Act (POPIA) of South Africa. This draft placeholder summarises our data practices ahead of final legal sign-off.',
    ),
    (
      '2. Information We Collect',
      'We collect only the details required to run bookings safely: your name, email address, city preference (Cape Town or Johannesburg), booking history, and verified commercial venue details for nail artists and partner salons.',
    ),
    (
      '3. Payments & Security',
      'Card payments are processed via regulated South African payment gateways using tokenisation. We never store raw card numbers or CVV codes. Appointment start PINs and live completion photos are used strictly for fraud and dispute protection.',
    ),
    (
      '4. Your Rights & Account Deletion',
      'Under POPIA you may access, correct, or delete your personal information at any time. You can permanently delete your account directly under Profile > Personal Details > Delete Account.',
    ),
  ];

  static const List<(String, String)> termsOfServiceSections = <(String, String)>[
    (
      '1. Scope of Service',
      '${BrandConfig.appName} connects clients with independent nail artists at verified commercial studios and partner salons in Cape Town and Johannesburg. These draft terms are a placeholder pending formal legal review.',
    ),
    (
      '2. Strict Commercial Venue Policy',
      'For client and artist safety, all appointments must take place at a verified commercial studio or partner salon chair. Residential house calls and home visits are strictly prohibited.',
    ),
    (
      '3. Transparent Look Pricing & Add-Ons',
      'Every published look carries a fixed base price in ZAR and an exact base duration, with optional add-ons (such as soak-off, extra length, or nail repair) confirmed upfront before checkout.',
    ),
    (
      '4. Wallet Credits & Cancellations',
      'Customer wallet credits are closed-loop and redeemable towards future bookings on the platform; wallet balances cannot be withdrawn as cash. During Phase 1 launch, cancelled bookings are credited 100% to your in-app wallet.',
    ),
    (
      '5. Appointment Verification',
      'Appointments start only after the nail artist enters your randomised 4-digit booking PIN, and conclude with a live in-app photo of the finished set to protect both parties in the event of a dispute.',
    ),
  ];

  static const List<(String, String)> partnerSalonAddendumSections =
      <(String, String)>[
    (
      '1. Commercial Venue & Lease Permission',
      'This draft placeholder summarises the 1-page Partner Salon Addendum pending formal legal review. The host salon confirms its commercial lease permits pre-vetted independent ${BrandConfig.appName} nail artists to use allocated stations during off-peak hours. Residential house calls are strictly prohibited.',
    ),
    (
      '2. Chair-Use Rate & 35% Look Cap',
      'The host salon sets its chair-use rate in ZAR per 30-minute block. Every Empty Chair booking enforces a maximum chair fee of 35% of the booked look price. There is no monthly listing fee and ${BrandConfig.appName} takes 0% commission from the salon\'s own walk-in or regular clients.',
    ),
    (
      '3. 100% Direct Upsell Retention',
      'If a visiting ${BrandConfig.appName} client purchases additional services or retail products directly from the host salon (such as hair, lashes, brows, skincare, or retail items), the host salon charges the client directly and retains 100% of that revenue.',
    ),
    (
      '4. Equipment, Sterilisation & Desk Care',
      'The host salon provides the nail desk, client and artist chairs, power outlet, bin, and surface sanitiser. The visiting artist brings personal sterilised metal implements, single-use files, UV/LED lamp, dust collector, and all nail consumables. Both parties agree to fair chemical and desk damage responsibility as set out in the signed addendum.',
    ),
    (
      '5. Anti-Poaching & Reception Check-In',
      'Visiting artists are prohibited from soliciting or poaching the host salon\'s walk-in or existing clients off-platform. Host reception receives read-only check-in alerts (artist name, client first name, chair, and slot time), and every booking is protected by biometric/selfie plus 4-digit PIN start locks and live completion photos.',
    ),
    (
      '6. Weekly Thursday Peach EFT Payouts',
      'Chair fees from completed bookings settle into the host salon\'s FICA-verified South African bank account in weekly Thursday Peach Payments (Growth Plan) realtime-eft payout batches.',
    ),
  ];
}
