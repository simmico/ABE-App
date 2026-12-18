import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../data/legal_documents_copy.dart';

/// Legal document categories available across Auth, Profile, and Partner Salon screens.
enum LegalDocumentType {
  privacyPolicy('Privacy Policy (POPIA)'),
  termsOfService('Terms of Service'),
  partnerSalonAddendum('Partner Salon Addendum');

  const LegalDocumentType(this.title);

  final String title;
}

/// Draft placeholder screen for South African POPIA Privacy Policy, Terms of
/// Service, and the 1-page Partner Salon Addendum, clearly marked as pending
/// legal review prior to launch.
class LegalDocumentScreen extends StatelessWidget {
  const LegalDocumentScreen({
    super.key,
    required this.documentType,
  });

  final LegalDocumentType documentType;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final sections = switch (documentType) {
      LegalDocumentType.privacyPolicy =>
        LegalDocumentsCopy.privacyPolicySections,
      LegalDocumentType.termsOfService =>
        LegalDocumentsCopy.termsOfServiceSections,
      LegalDocumentType.partnerSalonAddendum =>
        LegalDocumentsCopy.partnerSalonAddendumSections,
    };

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        title: Text(documentType.title),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 32),
          children: <Widget>[
            if (LegalDocumentsCopy.isDraftPendingLegalReview) ...<Widget>[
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
                        LegalDocumentsCopy.draftNoticeBanner,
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
            ],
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
                    LegalDocumentsCopy.jurisdictionNotice,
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
}
