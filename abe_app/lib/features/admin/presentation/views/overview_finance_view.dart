import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../data/admin_firestore_repository.dart';
import '../../domain/services/admin_command_service.dart';
import '../widgets/admin_inspector_drawer.dart';
import '../widgets/warm_metric_card.dart';

/// Workspace 1: Overview & Finance
///
/// Displays live KPIs, 3-line financial ledger explorer, weekly Thursday Peach
/// EFT payout batch monitor, guarded Global Demo Mode toggle, and SARS CSV export.
class OverviewFinanceView extends StatefulWidget {
  const OverviewFinanceView({
    super.key,
    required this.actorId,
    required this.adminService,
    required this.cityFilter,
    required this.searchQuery,
    required this.openDisputesCount,
    this.repository,
    this.onToggleGlobalDemoMode,
    this.onExportCsv,
    this.exportedCsvPreview,
    this.onNotifyFeedback,
  });

  final String actorId;
  final AdminCommandService adminService;
  final String cityFilter;
  final String searchQuery;
  final int openDisputesCount;
  final AdminFirestoreRepository? repository;
  final Future<void> Function(bool enabled)? onToggleGlobalDemoMode;
  final VoidCallback? onExportCsv;
  final String? exportedCsvPreview;
  final void Function(String message, {bool isError})? onNotifyFeedback;

  @override
  State<OverviewFinanceView> createState() => _OverviewFinanceViewState();
}

class _OverviewFinanceViewState extends State<OverviewFinanceView> {
  bool _runningBatch = false;
  bool _lastBatchWasDryRun = false;

  bool _can(String key) =>
      widget.adminService.hasActivePermission(widget.actorId, key);

  Future<void> _confirmAndToggleDemoMode(bool next) async {
    final confirmed = await AdminInspectorDrawer.confirmAction(
      context: context,
      title: next ? 'Enable Global Demo Mode?' : 'Disable Global Demo Mode?',
      message: next
          ? 'Empty live Firestore collections will display staging demo CPT & JHB seed data.'
          : 'Demo seed data will be hidden so only live CPT & JHB Firestore records appear.',
      confirmLabel: next ? 'Enable Demo' : 'Disable Demo',
      isDestructive: !next,
    );
    if (!confirmed || !mounted) return;
    await widget.onToggleGlobalDemoMode?.call(next);
  }

  Future<void> _triggerPayoutBatch() async {
    final demoModeOn = widget.adminService.globalDemoModeEnabled;
    final confirmed = await AdminInspectorDrawer.confirmAction(
      context: context,
      title: demoModeOn
          ? 'Demo Mode Active: Run Staging Batch Check?'
          : 'Submit Thursday Peach EFT Batch?',
      message: demoModeOn
          ? 'Global Demo Mode is currently ON. Live Peach Payments EFT transfers should only run against live Firestore data. Proceed with a staging/dry-run check?'
          : 'This will submit the weekly Peach Payments realtime-eft payout batch for all artists and partner salons with unpaid earnings.',
      confirmLabel: demoModeOn ? 'Run Staging Check' : 'Submit Thursday Batch',
      isDestructive: !demoModeOn,
    );
    if (!confirmed || !mounted) return;

    setState(() => _runningBatch = true);
    try {
      final result = await widget.repository?.runWeeklyPayoutBatchViaFunction();
      if (!mounted) return;
      if (result != null && result['ok'] == false) {
        widget.onNotifyFeedback?.call(
          result['error']?.toString() ??
              'Thursday payout batch returned an error.',
          isError: true,
        );
        return;
      }

      final isLocalDryRun = result == null || result['mode'] == 'local_domain';
      if (isLocalDryRun) {
        widget.adminService.recordAuditLog(
          actorId: widget.actorId,
          action: 'ledger.payout_batch_dry_run',
          targetId: 'payout_batches',
          notes:
              'Checked Thursday Peach EFT payout batch in local/demo dry-run mode',
        );
        setState(() => _lastBatchWasDryRun = true);
        widget.onNotifyFeedback?.call(
          'Local/demo dry-run only: Cloud Functions offline, so no live Peach EFT payout was submitted.',
        );
      } else {
        widget.adminService.recordAuditLog(
          actorId: widget.actorId,
          action: 'ledger.run_payout_batch',
          targetId: 'payout_batches',
          notes: 'Triggered Thursday Peach EFT payout batch run',
        );
        setState(() => _lastBatchWasDryRun = false);
        widget.onNotifyFeedback?.call(
          'Weekly Thursday Peach EFT payout batch submitted.',
        );
      }
    } catch (e) {
      widget.onNotifyFeedback?.call(
        'Could not trigger payout batch: $e',
        isError: true,
      );
    } finally {
      if (mounted) setState(() => _runningBatch = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final telemetry = widget.adminService.buildTelemetrySnapshot(
      openDisputesCount: widget.openDisputesCount,
      cityFilter: widget.cityFilter,
    );
    final canToggleDemo =
        _can(AbePermissions.uacManageRoles) || _can(AbePermissions.techsApprove);
    final canExport = _can(AbePermissions.ledgerExport);
    final demoEnabled = widget.adminService.globalDemoModeEnabled;
    final query = widget.searchQuery.trim().toLowerCase();
    final ledgerGroups = widget.adminService
        .buildBookingLedgerGroups(cityFilter: widget.cityFilter)
        .where((g) => query.isEmpty || g.bookingId.toLowerCase().contains(query))
        .toList();
    final batches = widget.adminService.payoutBatches
        .where(
          (b) =>
              widget.adminService.batchMatchesCity(b, widget.cityFilter) &&
              (query.isEmpty ||
                  b.id.toLowerCase().contains(query) ||
                  b.peachBatchReference.toLowerCase().contains(query)),
        )
        .toList();

    final cityBookingText = switch (widget.cityFilter) {
      'CPT' => 'Cape Town: ${telemetry.cptBookingsCount}',
      'JHB' => 'Johannesburg: ${telemetry.jhbBookingsCount}',
      _ =>
        'Cape Town: ${telemetry.cptBookingsCount} • Johannesburg: ${telemetry.jhbBookingsCount}',
    };

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text('Financial & City Telemetry', style: textTheme.headlineMedium),
        const SizedBox(height: 12),
        LayoutBuilder(
          builder: (context, constraints) {
            final columns = constraints.maxWidth >= 760
                ? 3
                : (constraints.maxWidth >= 420 ? 2 : 1);
            final spacing = 12.0;
            final cardWidth =
                (constraints.maxWidth - (spacing * (columns - 1))) / columns;
            final cards = <Widget>[
              WarmMetricCard(
                label: 'Total Float Held',
                value: 'R${telemetry.totalFloatZar.toStringAsFixed(2)}',
                caption: widget.cityFilter == 'ALL'
                    ? 'Client wallets + unpaid tech & salon earnings'
                    : '${widget.cityFilter} unpaid artist & salon earnings',
                icon: Icons.account_balance_wallet_outlined,
              ),
              WarmMetricCard(
                label: 'Total GMV',
                value: 'R${telemetry.totalGmvZar.toStringAsFixed(2)}',
                caption: widget.cityFilter == 'ALL'
                    ? 'Pre-voucher gross completed bookings'
                    : '${widget.cityFilter} gross completed bookings',
                icon: Icons.payments_outlined,
              ),
              WarmMetricCard(
                label: '15% Platform Revenue',
                value: 'R${telemetry.platformRevenueZar.toStringAsFixed(2)}',
                caption: '0% promo on Founding first 3 bookings',
                accentColor: BrandConfig.roseDark,
                icon: Icons.trending_up_rounded,
              ),
              WarmMetricCard(
                label: 'Salon Payouts Pending',
                value: 'R${telemetry.salonPayoutsPendingZar.toStringAsFixed(2)}',
                caption: 'Partner Salon chair credits (per 30 min)',
                icon: Icons.chair_outlined,
              ),
              WarmMetricCard(
                label: 'Chair Turnover Rate',
                value: '${telemetry.chairTurnoverRate.toStringAsFixed(1)} / day',
                caption: cityBookingText,
                icon: Icons.event_available_outlined,
              ),
              WarmMetricCard(
                label: 'Open Disputes & Safety',
                value:
                    '${telemetry.openDisputesCount} disputes • ${telemetry.openSecurityAlertsCount} alerts',
                caption: 'Active Workspace 5 review items',
                accentColor: telemetry.openSecurityAlertsCount > 0
                    ? BrandConfig.errorTerracotta
                    : BrandConfig.sageSuccess,
                icon: Icons.shield_outlined,
              ),
            ];
            return Wrap(
              spacing: spacing,
              runSpacing: spacing,
              children: <Widget>[
                for (final card in cards)
                  SizedBox(width: cardWidth, child: card),
              ],
            );
          },
        ),
        const SizedBox(height: 16),
        AdminSurfaceCard(
          padding: EdgeInsets.zero,
          child: ClipRRect(
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
            child: Material(
              type: MaterialType.transparency,
              child: SwitchListTile.adaptive(
                key: const Key('admin_global_demo_switch'),
                activeTrackColor: BrandConfig.roseDark,
                title: Text(
                  'Global Demo Mode (Staging Fallback)',
                  style:
                      textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  demoEnabled
                      ? 'On: demo CPT & JHB seed data fills empty live collections.'
                      : 'Off: live CPT & JHB Firestore data only (demo seed hidden).',
                  style:
                      textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
                ),
                value: demoEnabled,
                onChanged: canToggleDemo ? _confirmAndToggleDemoMode : null,
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                '3-Line Ledger Explorer (${ledgerGroups.length})',
                style: textTheme.headlineMedium,
              ),
            ),
            ElevatedButton.icon(
              key: const Key('admin_export_csv_button'),
              onPressed: canExport ? widget.onExportCsv : null,
              icon: const Icon(Icons.download_outlined, size: 18),
              label: const Text('Export SARS CSV'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        if (ledgerGroups.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No settled booking ledger rows match the current filter yet.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final group in ledgerGroups.take(15))
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AdminSurfaceCard(
                key: Key('admin_ledger_group_${group.bookingId}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Booking ${group.bookingId} • Gross R${(group.grossAmountCents / 100).toStringAsFixed(2)}',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        AdminStatusPill(
                          label: group.isFoundingZeroFee
                              ? '0% Founding Promo'
                              : (group.isChairFeeCompliant
                                  ? '3-Line Compliant'
                                  : 'Check 35% Cap'),
                          background: group.isChairFeeCompliant
                              ? BrandConfig.sageSoft
                              : BrandConfig.errorSoft,
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Platform Fee: R${(group.platformFeeCents / 100).toStringAsFixed(2)} • '
                      'Salon Chair Fee: R${(group.salonChairFeeCents / 100).toStringAsFixed(2)} • '
                      'Artist Net: R${(group.techNetCents / 100).toStringAsFixed(2)}',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.espresso,
                        fontFeatures: const <FontFeature>[
                          FontFeature.tabularFigures(),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
        if (widget.exportedCsvPreview != null) ...<Widget>[
          const SizedBox(height: 12),
          AdminSurfaceCard(
            key: const Key('admin_csv_preview_box'),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Text(
                        'SARS / Accountant CSV Export Preview',
                        style: textTheme.titleSmall,
                      ),
                    ),
                    OutlinedButton.icon(
                      key: const Key('admin_copy_csv_button'),
                      onPressed: () async {
                        await Clipboard.setData(
                          ClipboardData(text: widget.exportedCsvPreview!),
                        );
                        widget.onNotifyFeedback?.call(
                          'SARS CSV copied to clipboard.',
                        );
                      },
                      icon: const Icon(Icons.copy_rounded, size: 16),
                      label: const Text('Copy CSV'),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                SelectableText(
                  widget.exportedCsvPreview!,
                  style: textTheme.bodySmall,
                ),
              ],
            ),
          ),
        ],
        const SizedBox(height: 18),
        Row(
          children: <Widget>[
            Expanded(
              child: Text(
                'Thursday Peach EFT Payout Batches (${batches.length})',
                style: textTheme.headlineMedium,
              ),
            ),
            if (canExport)
              OutlinedButton.icon(
                key: const Key('admin_run_payout_batch_button'),
                onPressed: _runningBatch ? null : _triggerPayoutBatch,
                icon: const Icon(Icons.send_rounded, size: 16),
                label: Text(_runningBatch ? 'Submitting...' : 'Run Thursday Batch'),
              ),
          ],
        ),
        if (_lastBatchWasDryRun) ...<Widget>[
          const SizedBox(height: 8),
          Container(
            key: const Key('admin_payout_dry_run_notice'),
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: BrandConfig.champagneSoft,
              borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
              border: Border.all(color: BrandConfig.champagne),
            ),
            child: Text(
              'Local/Demo Dry-Run Indicator: Cloud Functions transport is offline. No live Peach Payments EFT transfer was executed.',
              style: textTheme.bodySmall?.copyWith(
                color: BrandConfig.espresso,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
        const SizedBox(height: 10),
        if (batches.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No Peach Payments Thursday EFT payout batches recorded yet.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final batch in batches)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AdminSurfaceCard(
                key: Key('admin_payout_batch_${batch.id}'),
                borderColor: batch.status == 'partial_failure'
                    ? BrandConfig.errorTerracotta
                    : BrandConfig.borderWarm,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${batch.peachBatchReference} • R${batch.totalAmountZar.toStringAsFixed(2)}',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        AdminStatusPill(
                          label: batch.status.toUpperCase(),
                          background: batch.status == 'settled'
                              ? BrandConfig.sageSoft
                              : (batch.status == 'partial_failure'
                                  ? BrandConfig.errorSoft
                                  : BrandConfig.blushSoft),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Scheduled: ${batch.scheduledDateIso} • ${batch.techCount} artists • ${batch.salonCount} salons',
                      style: textTheme.bodySmall,
                    ),
                    for (final failed in batch.failedBeneficiaries) ...<Widget>[
                      const SizedBox(height: 8),
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: BrandConfig.errorSoft,
                          borderRadius:
                              BorderRadius.circular(BrandConfig.inputRadius),
                        ),
                        child: Text(
                          'Failed EFT: ${failed.name} (${failed.beneficiaryId}) • ${failed.reason}',
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.espresso,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }
}
