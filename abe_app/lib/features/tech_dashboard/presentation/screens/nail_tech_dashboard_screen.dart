import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../domain/models/tech_dashboard_models.dart';

/// Nail Technician In-App Dashboard displaying Today's Appointments,
/// Chair Turnover stats, Merit Tier Badge progress bar, Pending Payout
/// Balance, and Stock-Up Store credit allowance.
class NailTechDashboardScreen extends StatelessWidget {
  const NailTechDashboardScreen({
    super.key,
    required this.snapshot,
    this.onAppointmentTap,
    this.onBack,
    this.appBarActions,
  });

  final TechDashboardSnapshot snapshot;
  final ValueChanged<TechAppointmentSummary>? onAppointmentTap;
  final VoidCallback? onBack;
  final List<Widget>? appBarActions;

  @override
  Widget build(BuildContext context) {
    final tech = snapshot.techProfile;
    final eval = snapshot.tierEvaluation;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: onBack,
              )
            : null,
        title: const Text('Home'),
        actions: appBarActions,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: <Widget>[
          _buildHeaderCard(context, tech),
          const SizedBox(height: 14),
          _buildTierProgressCard(
            context,
            eval.currentTier,
            eval.nextTier,
            eval.progressToNextTier,
            eval.nextStepSummary,
          ),
          const SizedBox(height: 14),
          _buildMetricsRow(context),
          const SizedBox(height: 12),
          _buildFoundingArtistCard(context),
          const SizedBox(height: 22),
          Text(
            "Today's Appointments",
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (snapshot.todayAppointments.isEmpty)
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Column(
                children: <Widget>[
                  const Icon(
                    Icons.event_available_outlined,
                    size: 32,
                    color: BrandConfig.rosePrimary,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    'No bookings today',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'Your confirmed appointments for today will show up here.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                        ),
                  ),
                ],
              ),
            )
          else
            for (final appt in snapshot.todayAppointments) ...<Widget>[
              _buildAppointmentCard(context, appt),
              const SizedBox(height: 10),
            ],
        ],
      ),
    );
  }

  Widget _buildHeaderCard(BuildContext context, TechProfile tech) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Row(
        children: <Widget>[
          CircleAvatar(
            radius: 26,
            backgroundColor: BrandConfig.blushSoft,
            child: Text(
              tech.displayName.isNotEmpty
                  ? tech.displayName[0].toUpperCase()
                  : 'T',
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    color: BrandConfig.roseDark,
                  ),
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Hi, ${tech.displayName}',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 2),
                Text(
                  (BrandConfig.cityDisplayNames[tech.city] ?? tech.city)
                      .replaceAll(RegExp(r'\s*\([^)]*\)'), ''),
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFFEAF2EE),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '★ ${tech.rating.toStringAsFixed(1)}',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    color: BrandConfig.sageSuccess,
                    fontWeight: FontWeight.w700,
                  ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTierProgressCard(
    BuildContext context,
    TechTierBadge currentTier,
    TechTierBadge? nextTier,
    double progress,
    String nextStepSummary,
  ) {
    final isPro = currentTier == TechTierBadge.certifiedPro;

    return Container(
      key: const Key('tier_progress_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(
          color: isPro ? BrandConfig.champagne : BrandConfig.borderWarm,
          width: isPro ? 1.5 : 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          SizedBox(
            width: double.infinity,
            child: Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                  decoration: BoxDecoration(
                    color: isPro ? BrandConfig.espresso : BrandConfig.blushSoft,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    currentTier.label,
                    style: Theme.of(context).textTheme.labelMedium?.copyWith(
                          color: isPro
                              ? BrandConfig.surfaceCard
                              : BrandConfig.roseDark,
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                ),
                Text(
                  nextTier != null
                      ? 'Next: ${nextTier.label}'
                      : 'Top Tier Unlocked',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: BrandConfig.textMuted,
                        fontWeight: FontWeight.w600,
                      ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const Key('tier_progress_bar'),
              value: progress,
              minHeight: 8,
              backgroundColor: BrandConfig.blushSoft,
              valueColor: AlwaysStoppedAnimation<Color>(
                isPro ? BrandConfig.champagne : BrandConfig.rosePrimary,
              ),
            ),
          ),
          const SizedBox(height: 10),
          Text(
            nextStepSummary,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: BrandConfig.textMuted,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildMetricsRow(BuildContext context) {
    return Column(
      children: <Widget>[
        IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              Expanded(
                child: _StatTile(
                  tileKey: const Key('earned_this_week_tile'),
                  label: 'Earned This Week',
                  value: 'R${snapshot.earnedThisWeekZar}',
                  subtitle: 'Net after fees',
                  accentColor: BrandConfig.rosePrimary,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _StatTile(
                  tileKey: const Key('earned_this_month_tile'),
                  label: 'Earned This Month',
                  value: 'R${snapshot.earnedThisMonthZar}',
                  subtitle: '${snapshot.chairTurnoverCountToday} bookings today',
                  accentColor: BrandConfig.sageSuccess,
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        _StatTile(
          tileKey: const Key('pending_payout_tile'),
          label: 'Pending Payout',
          value: 'R${snapshot.pendingPayoutZar}',
          subtitle: 'Paid every Thursday via Peach EFT',
          accentColor: BrandConfig.champagne,
        ),
      ],
    );
  }

  Widget _buildFoundingArtistCard(BuildContext context) {
    final limit = snapshot.foundingLimit <= 0 ? 3 : snapshot.foundingLimit;
    final used = snapshot.foundingUsedCount;
    final remaining = (limit - used).clamp(0, limit);
    final progress = (used / limit).clamp(0.0, 1.0);
    final isActive = snapshot.isFoundingZeroFeeActive;

    return Container(
      key: const Key('founding_artist_progress_card'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(
          color: isActive ? BrandConfig.champagne : BrandConfig.borderWarm,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Founding Artist 0%-Fee Promo',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isActive
                      ? BrandConfig.sageSoft
                      : BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                ),
                child: Text(
                  '$used / $limit used',
                  style: Theme.of(context).textTheme.labelSmall?.copyWith(
                        color: isActive
                            ? BrandConfig.sageSuccess
                            : BrandConfig.espresso,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: LinearProgressIndicator(
              key: const Key('founding_artist_progress_bar'),
              value: progress,
              minHeight: 7,
              backgroundColor: BrandConfig.blushSoft,
              valueColor: AlwaysStoppedAnimation<Color>(
                isActive ? BrandConfig.sageSuccess : BrandConfig.champagne,
              ),
            ),
          ),
          const SizedBox(height: 8),
          Text(
            isActive
                ? '$remaining zero-fee ${remaining == 1 ? 'booking' : 'bookings'} remaining (0% platform fee, then 15%).'
                : 'Founding 0%-fee promo completed ($used / $limit bookings used). Standard 15% platform fee applies.',
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: BrandConfig.textMuted,
                ),
          ),
        ],
      ),
    );
  }

  Widget _buildAppointmentCard(
    BuildContext context,
    TechAppointmentSummary appt,
  ) {
    final isCompleted = appt.status == 'completed';
    final isInProgress = appt.status == 'in_progress';
    final statusLabel = isCompleted
        ? 'Completed'
        : isInProgress
            ? 'In Progress'
            : 'Confirmed';

    return Material(
      type: MaterialType.transparency,
      child: InkWell(
        key: Key('dashboard_appt_${appt.bookingId}'),
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        onTap: onAppointmentTap != null ? () => onAppointmentTap!(appt) : null,
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: BrandConfig.surfaceCard,
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
            border: Border.all(color: BrandConfig.borderWarm),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  appt.startTimeLabel,
                  style: Theme.of(context).textTheme.labelLarge?.copyWith(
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
                      appt.lookTitle,
                      style: Theme.of(context).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '${appt.clientName} • ${BrandConfig.formatDuration(appt.durationMinutes)} • ${appt.venueName}',
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: <Widget>[
                        Text(
                          'R${appt.priceZar}',
                          style:
                              Theme.of(context).textTheme.labelLarge?.copyWith(
                                    fontWeight: FontWeight.w700,
                                    color: BrandConfig.espresso,
                                  ),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isCompleted
                                ? const Color(0xFFEAF2EE)
                                : BrandConfig.bgCream,
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(color: BrandConfig.borderWarm),
                          ),
                          child: Text(
                            statusLabel,
                            style: Theme.of(context)
                                .textTheme
                                .labelSmall
                                ?.copyWith(
                                  color: isCompleted
                                      ? BrandConfig.sageSuccess
                                      : BrandConfig.espresso,
                                  fontWeight: FontWeight.w700,
                                ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              if (onAppointmentTap != null)
                const Padding(
                  padding: EdgeInsets.only(left: 8, top: 4),
                  child: Icon(
                    Icons.chevron_right_rounded,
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

class _StatTile extends StatelessWidget {
  const _StatTile({
    this.tileKey,
    required this.label,
    required this.value,
    required this.subtitle,
    required this.accentColor,
  });

  final Key? tileKey;
  final String label;
  final String value;
  final String subtitle;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: tileKey,
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            label,
            style: Theme.of(context).textTheme.labelMedium?.copyWith(
                  color: BrandConfig.textMuted,
                  fontWeight: FontWeight.w600,
                ),
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: BrandConfig.espresso,
                ),
          ),
          const SizedBox(height: 4),
          Row(
            children: <Widget>[
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color: accentColor,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  subtitle,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
