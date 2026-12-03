import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';

/// Top-level workspace roles supported by the ABE application shell.
enum AbeAppRole {
  client('Client', 'Browse nail portfolios, book verified salons, and manage wallet'),
  tech('Nail Tech Studio', 'Manage bookings, PIN locks, portfolio, venues, and payouts'),
  salonPartner('Partner Salon', 'Free live chair diary, staff logins, and Empty Chair revenue'),
  admin('Operations & Admin', '3-photo disputes, warehouse fulfilment, and UAC');

  const AbeAppRole(this.label, this.subtitle);

  final String label;
  final String subtitle;
}

/// Account & Workspace Profile screen used inside the Client bottom nav
/// (and accessible from other roles) for city switching, auth, and role testing.
class AccountProfileScreen extends StatelessWidget {
  const AccountProfileScreen({
    super.key,
    required this.userFullName,
    required this.userEmail,
    required this.activeCityFilter,
    required this.activeRole,
    required this.previewMode,
    required this.onCityChanged,
    required this.onRoleSelected,
    required this.onOpenAuth,
  });

  final String userFullName;
  final String userEmail;
  final String activeCityFilter;
  final AbeAppRole activeRole;
  final bool previewMode;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<AbeAppRole> onRoleSelected;
  final VoidCallback onOpenAuth;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final List<AbeAppRole> visibleRoles = previewMode
        ? const <AbeAppRole>[AbeAppRole.client, AbeAppRole.tech]
        : AbeAppRole.values;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Profile & Workspace'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            if (previewMode) ...<Widget>[
              Container(
                key: const Key('founder_preview_banner'),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                decoration: BoxDecoration(
                  color: BrandConfig.champagneSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.champagne),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.auto_awesome_outlined,
                      color: BrandConfig.espresso,
                      size: 18,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Founder Preview Mode: focused on the Client and Nail Tech experience.',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.espresso,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 14),
            ],
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
                boxShadow: BrandConfig.softCardShadow,
              ),
              child: Row(
                children: <Widget>[
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: BrandConfig.blushSoft,
                    child: Text(
                      userFullName.isNotEmpty
                          ? userFullName[0].toUpperCase()
                          : 'A',
                      style: textTheme.headlineMedium?.copyWith(
                        color: BrandConfig.roseDark,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(userFullName, style: textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          userEmail,
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  OutlinedButton(
                    key: const Key('profile_open_auth_button'),
                    onPressed: onOpenAuth,
                    child: const Text('Account'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('Launch City Preference', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                for (final city in const <String>['ALL', 'CPT', 'JHB'])
                  ChoiceChip(
                    key: Key('profile_city_$city'),
                    label: Text(
                      city == 'ALL'
                          ? 'All Cities'
                          : BrandConfig.cityDisplayNames[city] ?? city,
                    ),
                    selected: activeCityFilter == city,
                    onSelected: (_) => onCityChanged(city),
                  ),
              ],
            ),
            const SizedBox(height: 22),
            Text('Switch App View (Preview)', style: textTheme.titleLarge),
            const SizedBox(height: 6),
            Text(
              previewMode
                  ? 'Test both sides of the marketplace on your phone. In production, each login only sees its own role.'
                  : 'Preview each account type below. In production, each login is locked to its own role screens.',
              style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
            ),
            const SizedBox(height: 12),
            for (final role in visibleRoles) ...<Widget>[
              _RoleCard(
                role: role,
                isSelected: activeRole == role,
                onTap: () => onRoleSelected(role),
              ),
              const SizedBox(height: 10),
            ],
          ],
        ),
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  const _RoleCard({
    required this.role,
    required this.isSelected,
    required this.onTap,
  });

  final AbeAppRole role;
  final bool isSelected;
  final VoidCallback onTap;

  IconData get _icon {
    switch (role) {
      case AbeAppRole.client:
        return Icons.spa_outlined;
      case AbeAppRole.tech:
        return Icons.brush_outlined;
      case AbeAppRole.salonPartner:
        return Icons.storefront_outlined;
      case AbeAppRole.admin:
        return Icons.admin_panel_settings_outlined;
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return InkWell(
      key: Key('role_switch_${role.name}'),
      borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: isSelected ? BrandConfig.blushSoft : BrandConfig.surfaceCard,
          borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          border: Border.all(
            color: isSelected ? BrandConfig.rosePrimary : BrandConfig.borderWarm,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: <Widget>[
            Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: isSelected ? BrandConfig.surfaceCard : BrandConfig.bgCream,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _icon,
                color: isSelected ? BrandConfig.roseDark : BrandConfig.espresso,
                size: 20,
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    role.label,
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    role.subtitle,
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              const Icon(
                Icons.check_circle_rounded,
                color: BrandConfig.roseDark,
                size: 20,
              )
            else
              const Icon(
                Icons.chevron_right_rounded,
                color: BrandConfig.textMuted,
                size: 20,
              ),
          ],
        ),
      ),
    );
  }
}
