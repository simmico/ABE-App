import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';

/// Legal document categories available from Auth and Profile screens.
enum LegalDocumentType {
  privacyPolicy('Privacy Policy (POPIA)'),
  termsOfService('Terms of Service');

  const LegalDocumentType(this.title);

  final String title;
}

/// Draft placeholder screen for South African POPIA Privacy Policy and
/// Terms of Service, clearly marked as pending legal review prior to launch.
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({
    super.key,
    required this.documentType,
  });

  final LegalDocumentType documentType;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final sections = documentType == LegalDocumentType.privacyPolicy
        ? _privacySections
        : _termsSections;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        title: Text(documentType.title),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          children: <Widget>[
            Container(
              key: const Key('legal_draft_placeholder_banner'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandConfig.champagneSoft,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.champagne),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  const Icon(
                    Icons.gavel_rounded,
                    color: BrandConfig.espresso,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Draft placeholder pending formal legal review before public launch.',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.espresso,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
                boxShadow: BrandConfig.softCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    '${BrandConfig.appName} ${documentType.title}',
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Jurisdiction: Republic of South Africa (Cape Town & Johannesburg)',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                    ),
                  ),
                  const SizedBox(height: 18),
                  for (final section in sections) ...<Widget>[
                    Text(
                      section.$1,
                      style: textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      section.$2,
                      style: textTheme.bodyMedium?.copyWith(
                        color: BrandConfig.espresso,
                        height: 1.5,
                      ),
                    ),
                    const SizedBox(height: 16),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static List<(String, String)> get _privacySections => <(String, String)>[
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

  static List<(String, String)> get _termsSections => <(String, String)>[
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
}
