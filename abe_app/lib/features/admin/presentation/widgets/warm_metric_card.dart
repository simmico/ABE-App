import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';

/// Warm Luxury KPI metric card with tabular numerals and subtle espresso shadow.
class WarmMetricCard extends StatelessWidget {
  const WarmMetricCard({
    super.key,
    required this.label,
    required this.value,
    this.caption,
    this.accentColor,
    this.icon,
  });

  final String label;
  final String value;
  final String? caption;
  final Color? accentColor;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return MergeSemantics(
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: BrandConfig.surfaceCard,
          borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          border: Border.all(color: BrandConfig.borderWarm),
          boxShadow: BrandConfig.softCardShadow,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                if (icon != null)
                  Icon(
                    icon,
                    size: 16,
                    color: accentColor ?? BrandConfig.champagne,
                  ),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              value,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: textTheme.titleLarge?.copyWith(
                fontWeight: FontWeight.w700,
                color: accentColor ?? BrandConfig.espresso,
                fontFeatures: const <FontFeature>[
                  FontFeature.tabularFigures(),
                ],
              ),
            ),
            if (caption != null && caption!.isNotEmpty) ...<Widget>[
              const SizedBox(height: 4),
              Text(
                caption!,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.textMuted,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// Pill badge styled in the Glossit Warm Luxury palette.
class AdminStatusPill extends StatelessWidget {
  const AdminStatusPill({
    super.key,
    required this.label,
    required this.background,
    this.borderColor,
    this.textColor = BrandConfig.espresso,
  });

  final String label;
  final Color background;
  final Color? borderColor;
  final Color textColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
        border: borderColor != null ? Border.all(color: borderColor!) : null,
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: Theme.of(context).textTheme.labelMedium?.copyWith(
              color: textColor,
              fontWeight: FontWeight.w700,
            ),
      ),
    );
  }
}

/// Shared pure white card container with warm border & espresso shadow.
class AdminSurfaceCard extends StatelessWidget {
  const AdminSurfaceCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.borderColor = BrandConfig.borderWarm,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: borderColor),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: child,
    );
  }
}
