import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/firebase_backend_service.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../data/admin_firestore_repository.dart';
import '../../domain/models/salon_addendum_model.dart';
import '../../domain/services/admin_command_service.dart';
import '../widgets/admin_inspector_drawer.dart';
import '../widgets/warm_metric_card.dart';
import 'artists_auditions_view.dart';

/// Workspace 3: Salons & Chairs
///
/// Manages `salon_partner_applications` + `commercial_venues` directory,
/// enforces 1-page Addendum (`Signed` vs `Awaiting Signature`) & Reception Check-In
/// (`Reception Ready` vs `Not Configured`) badges blocking `isVerified: true`
/// on `partner_salon`, and provides a live Hourly Chair-Use Rate (30-min blocks)
/// & `35%` guard simulator.
class SalonsChairsView extends StatefulWidget {
  const SalonsChairsView({
    super.key,
    required this.actorId,
    required this.adminService,
    required this.cityFilter,
    required this.searchQuery,
    required this.openInspector,
    required this.closeInspector,
    this.repository,
    this.onSaveVenue,
    this.onSyncWrite,
    this.onNotifyFeedback,
  });

  final String actorId;
  final AdminCommandService adminService;
  final String cityFilter;
  final String searchQuery;
  final InspectorOpenCallback openInspector;
  final VoidCallback closeInspector;
  final AdminFirestoreRepository? repository;
  final Future<FirebaseWriteResult> Function(CommercialVenue venue)? onSaveVenue;
  final Future<void> Function({
    required Future<FirebaseWriteResult> Function()? persist,
    required String successMessage,
    VoidCallback? onFailureRollback,
  })? onSyncWrite;
  final void Function(String message, {bool isError})? onNotifyFeedback;

  @override
  State<SalonsChairsView> createState() => _SalonsChairsViewState();
}

class _SalonsChairsViewState extends State<SalonsChairsView> {
  String _venueFilter = 'all';
  int _simHourlyZar = 70;
  int _simDurationMins = 90;
  int _simLookPriceZar = 350;

  bool _can(String key) =>
      widget.adminService.hasActivePermission(widget.actorId, key);

  bool _matchesFilter(String city, String searchableText) {
    if (widget.cityFilter != 'ALL' && city != widget.cityFilter) return false;
    final q = widget.searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return searchableText.toLowerCase().contains(q);
  }

  void _openVenueInspector({CommercialVenue? existing}) {
    final isNew = existing == null;
    widget.openInspector(
      title: isNew ? 'Add Commercial Venue' : 'Edit Commercial Venue',
      subtitle:
          'Partner Salons require signed 1-page Addendum and Reception Check-In before verification.',
      builder: (context) => _VenueInspectorForm(
        existing: existing,
        onCancel: widget.closeInspector,
        onSave: (venue) async {
          try {
            final saved = widget.adminService.upsertVenue(
              actorId: widget.actorId,
              venue: venue,
            );
            final res = widget.onSaveVenue != null
                ? await widget.onSaveVenue!(saved)
                : const FirebaseWriteResult(success: true);
            if (!res.success) {
              if (existing != null) {
                widget.adminService.upsertVenue(
                  actorId: widget.actorId,
                  venue: existing,
                );
              }
              if (mounted) setState(() {});
              widget.onNotifyFeedback?.call(
                res.errorMessage ?? 'Could not save venue.',
                isError: true,
              );
              return;
            }
            widget.closeInspector();
            if (mounted) setState(() {});
            final successMessage =
                '${isNew ? 'Added' : 'Updated'} venue ${saved.name}.';
            if (widget.onSyncWrite != null) {
              await widget.onSyncWrite!(
                persist: null,
                successMessage: successMessage,
              );
            } else {
              widget.onNotifyFeedback?.call(successMessage);
            }
          } catch (e) {
            widget.onNotifyFeedback?.call(
              'Could not save venue: $e',
              isError: true,
            );
          }
        },
      ),
    );
  }

  Future<void> _handleSalonApplication(
    SalonPartnerApplicationRecord app, {
    required bool approved,
  }) async {
    final confirmed = await AdminInspectorDrawer.confirmAction(
      context: context,
      title: approved
          ? 'Onboard Partner Salon?'
          : 'Decline Salon Application?',
      message: approved
          ? 'Onboard ${app.salonName} (${app.city}) into pending compliance verification (1-page Addendum + Reception Check-In required)?'
          : 'Decline partner salon application for ${app.salonName} (${app.city})?',
      confirmLabel: approved ? 'Onboard Salon' : 'Decline',
      isDestructive: !approved,
    );
    if (!confirmed || !mounted) return;

    final prevApp = app;
    try {
      final resolved = widget.adminService.resolveSalonApplication(
        actorId: widget.actorId,
        applicationId: app.id,
        approved: approved,
      );
      final appRes = await widget.repository?.updateSalonApplicationStatus(
        applicationId: app.id,
        status: resolved.status,
      );
      if (appRes != null && !appRes.success) {
        widget.adminService.rollbackSalonApplication(
          previousApplication: prevApp,
          removeCreatedVenueId: approved ? 'venue_${app.id}' : null,
        );
        if (mounted) setState(() {});
        widget.onNotifyFeedback?.call(
          appRes.errorMessage ?? 'Could not update salon partner application.',
          isError: true,
        );
        return;
      }
      if (approved) {
        final createdVenue = widget.adminService.venues
            .where((v) => v.id == 'venue_${app.id}')
            .firstOrNull;
        if (createdVenue != null && widget.onSaveVenue != null) {
          final venueRes = await widget.onSaveVenue!(createdVenue);
          if (!venueRes.success) {
            widget.adminService.rollbackSalonApplication(
              previousApplication: prevApp,
              removeCreatedVenueId: 'venue_${app.id}',
            );
            if (mounted) setState(() {});
            widget.onNotifyFeedback?.call(
              venueRes.errorMessage ?? 'Could not save onboarded salon venue.',
              isError: true,
            );
            return;
          }
        }
      }
      if (mounted) setState(() {});
      widget.onNotifyFeedback?.call(
        approved
            ? 'Approved ${app.salonName} into pending compliance verification (Addendum + Reception required).'
            : 'Declined salon application for ${app.salonName}.',
      );
    } catch (e) {
      widget.onNotifyFeedback?.call(
        'Could not process salon application: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (!_can(AbePermissions.techsApprove)) {
      return AdminSurfaceCard(
        borderColor: BrandConfig.errorTerracotta,
        child: Text(
          'Requires techs.approve permission to manage studios and partner salons.',
          style: textTheme.bodyMedium?.copyWith(color: BrandConfig.espresso),
        ),
      );
    }

    final applications = widget.adminService.salonApplications
        .where(
          (a) => _matchesFilter(
            a.city,
            '${a.salonName} ${a.ownerName} ${a.suburb} ${a.streetAddress}',
          ),
        )
        .toList();

    final venues = widget.adminService.venues.where((v) {
      if (!_matchesFilter(v.city, '${v.name} ${v.suburb} ${v.address}')) {
        return false;
      }
      if (_venueFilter == 'verified') return v.isVerified;
      if (_venueFilter == 'pending') return !v.isVerified;
      return true;
    }).toList();

    final sim = ChairFeeSimulationResult.evaluate(
      hourlyChairRateCents: _simHourlyZar * 100,
      durationMinutes: _simDurationMins,
      lookPriceCents: _simLookPriceZar * 100,
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        _buildSimulatorCard(textTheme, sim),
        const SizedBox(height: 16),
        Text(
          'Partner Salon Applications (${applications.length})',
          style: textTheme.headlineMedium,
        ),
        const SizedBox(height: 10),
        if (applications.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No partner salon applications match this filter.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final app in applications)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AdminSurfaceCard(
                key: Key('admin_salon_app_card_${app.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${app.salonName} (${app.city})',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        AdminStatusPill(
                          label: app.status.toUpperCase(),
                          background: app.status == 'approved'
                              ? BrandConfig.sageSoft
                              : (app.status == 'rejected'
                                  ? BrandConfig.errorSoft
                                  : BrandConfig.blushSoft),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Owner: ${app.ownerName} • ${app.suburb} • ${app.availableChairs} chairs • R${app.suggestedChairFeeZar}/30 min • ${app.quietDaysWindow}',
                      style: textTheme.bodySmall,
                    ),
                    if (app.status == 'pending_verification') ...<Widget>[
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              key: Key('admin_salon_app_decline_${app.id}'),
                              onPressed: () =>
                                  _handleSalonApplication(app, approved: false),
                              child: const Text('Decline'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              key: Key('admin_salon_app_approve_${app.id}'),
                              onPressed: () =>
                                  _handleSalonApplication(app, approved: true),
                              child: const Text('Onboard Salon'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: <Widget>[
            Text(
              'Studios & Partner Salons (${venues.length})',
              style: textTheme.headlineMedium,
            ),
            ElevatedButton.icon(
              key: const Key('admin_add_venue_button'),
              onPressed: () => _openVenueInspector(),
              icon: const Icon(Icons.add_business_outlined, size: 18),
              label: const Text('Add Venue'),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final entry in const <(String, String)>[
              ('all', 'All'),
              ('verified', 'Verified'),
              ('pending', 'Pending Verification'),
            ])
              ChoiceChip(
                key: Key('admin_venue_filter_${entry.$1}'),
                label: Text(entry.$2),
                selected: _venueFilter == entry.$1,
                onSelected: (_) => setState(() => _venueFilter = entry.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (venues.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No commercial venues match this filter yet.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final venue in venues) _buildVenueCard(textTheme, venue),
      ],
    );
  }

  Widget _buildSimulatorCard(
    TextTheme textTheme,
    ChairFeeSimulationResult sim,
  ) {
    return AdminSurfaceCard(
      key: const Key('admin_chair_rate_simulator'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Text(
                  'Chair-Use Rate (per 30 min) & 35% Guard Simulator',
                  style: textTheme.titleMedium,
                ),
              ),
              AdminStatusPill(
                label: sim.isCompliant ? '35% Guard Pass' : 'Exceeds 35% Cap',
                background: sim.isCompliant
                    ? BrandConfig.sageSoft
                    : BrandConfig.errorSoft,
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Priced per 30-minute block. Recommended: R30 to R48 per 30 min (R50/30 min practical ceiling).',
            style: textTheme.bodySmall,
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final halfHour in const <int>[30, 35, 40, 50, 65])
                ChoiceChip(
                  key: Key('sim_rate_${halfHour * 2}'),
                  label: Text('R$halfHour/30m'),
                  selected: _simHourlyZar == halfHour * 2,
                  onSelected: (_) =>
                      setState(() => _simHourlyZar = halfHour * 2),
                ),
              for (final mins in const <int>[60, 90, 120])
                ChoiceChip(
                  key: Key('sim_mins_$mins'),
                  label: Text('$mins mins'),
                  selected: _simDurationMins == mins,
                  onSelected: (_) => setState(() => _simDurationMins = mins),
                ),
              for (final price in const <int>[250, 350, 450])
                ChoiceChip(
                  key: Key('sim_price_$price'),
                  label: Text('Look R$price'),
                  selected: _simLookPriceZar == price,
                  onSelected: (_) => setState(() => _simLookPriceZar = price),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Billed: ${sim.billedHalfHourBlocks} x 30m blocks • Chair Fee: R${(sim.chairFeeCents / 100).toStringAsFixed(2)} '
            '(${sim.chairFeeSharePct.toStringAsFixed(1)}% of R$_simLookPriceZar) • '
            'Min compliant look price: R${(sim.minimumCompliantLookPriceCents / 100).ceil()}',
            key: const Key('admin_chair_sim_result_text'),
            style: textTheme.bodySmall?.copyWith(
              color: sim.isCompliant
                  ? BrandConfig.espresso
                  : BrandConfig.errorTerracotta,
              fontWeight: FontWeight.w700,
              fontFeatures: const <FontFeature>[FontFeature.tabularFigures()],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVenueCard(TextTheme textTheme, CommercialVenue venue) {
    final isPartner = venue.type == CommercialVenueType.partnerSalon;
    final canVerifyPartner = !isPartner ||
        (venue.addendumAccepted && venue.receptionCheckInReady);

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: AdminSurfaceCard(
        key: Key('admin_venue_card_${venue.id}'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    '${venue.name} (${venue.city})',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                AdminStatusPill(
                  label: venue.isVerified ? 'Verified' : 'Pending',
                  background: venue.isVerified
                      ? BrandConfig.sageSoft
                      : BrandConfig.blushSoft,
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${venue.type.label} • ${venue.suburb} • ${venue.address}',
              style: textTheme.bodySmall,
            ),
            const SizedBox(height: 4),
            Text(
              'GPS: ${venue.latitude != null && venue.longitude != null ? '${venue.latitude!.toStringAsFixed(4)}, ${venue.longitude!.toStringAsFixed(4)}' : 'Not set'}'
              '${venue.operatingHours != null ? ' • ${venue.operatingHours}' : ''}'
              '${venue.chairCount != null ? ' • Chairs: ${venue.abeChairAllocation ?? 0}/${venue.chairCount} Glossit' : ''}'
              '${venue.hourlyChairRateCents > 0 ? ' • R${venue.halfHourChairRateZar}/30 min' : ''}',
              style: textTheme.bodySmall,
            ),
            if (isPartner) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: <Widget>[
                  AdminStatusPill(
                    key: Key('admin_addendum_badge_${venue.id}'),
                    label: venue.addendumAccepted
                        ? 'Addendum: Signed'
                        : 'Addendum: Awaiting Signature',
                    background: venue.addendumAccepted
                        ? BrandConfig.sageSoft
                        : BrandConfig.errorSoft,
                  ),
                  AdminStatusPill(
                    key: Key('admin_reception_badge_${venue.id}'),
                    label: venue.receptionCheckInReady
                        ? 'Reception Ready'
                        : 'Reception: Not Configured',
                    background: venue.receptionCheckInReady
                        ? BrandConfig.sageSoft
                        : BrandConfig.champagneSoft,
                  ),
                ],
              ),
            ],
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                OutlinedButton(
                  key: Key('admin_edit_venue_${venue.id}'),
                  onPressed: () => _openVenueInspector(existing: venue),
                  child: const Text('Edit'),
                ),
                if (isPartner &&
                    (!venue.addendumAccepted || !venue.receptionCheckInReady))
                  OutlinedButton(
                    key: Key('admin_mark_addendum_${venue.id}'),
                    onPressed: () async {
                      final updated =
                          widget.adminService.updatePartnerSalonCompliance(
                        actorId: widget.actorId,
                        venueId: venue.id,
                        addendumAccepted: true,
                        receptionCheckInReady: true,
                      );
                      setState(() {});
                      void rollback() {
                        widget.adminService.updatePartnerSalonCompliance(
                          actorId: widget.actorId,
                          venueId: venue.id,
                          addendumAccepted: venue.addendumAccepted,
                          receptionCheckInReady: venue.receptionCheckInReady,
                        );
                      }

                      final msg =
                          'Confirmed 1-page Addendum & Reception Check-In for ${updated.name}.';
                      if (widget.onSyncWrite != null) {
                        await widget.onSyncWrite!(
                          persist: widget.onSaveVenue != null
                              ? () => widget.onSaveVenue!(updated)
                              : null,
                          successMessage: msg,
                          onFailureRollback: rollback,
                        );
                      } else if (widget.onSaveVenue != null) {
                        final res = await widget.onSaveVenue!(updated);
                        if (!res.success) {
                          rollback();
                          if (mounted) setState(() {});
                          widget.onNotifyFeedback?.call(
                            res.errorMessage ?? 'Could not save salon compliance.',
                            isError: true,
                          );
                          return;
                        }
                        widget.onNotifyFeedback?.call(msg);
                      } else {
                        widget.onNotifyFeedback?.call(msg);
                      }
                    },
                    child: const Text('Confirm Addendum & Reception'),
                  ),
                ElevatedButton(
                  key: Key('admin_verify_venue_${venue.id}'),
                  onPressed: (!venue.isVerified && !canVerifyPartner)
                      ? null
                      : () async {
                          final nextVerified = !venue.isVerified;
                          if (!nextVerified) {
                            final confirmed =
                                await AdminInspectorDrawer.confirmAction(
                              context: context,
                              title: 'Unverify Commercial Venue?',
                              message:
                                  'Unverifying ${venue.name} hides it from active client discovery and artist slot selection.',
                              confirmLabel: 'Unverify',
                              isDestructive: true,
                            );
                            if (!confirmed || !mounted) return;
                          }
                          try {
                            final updated = widget.adminService.setVenueVerified(
                              actorId: widget.actorId,
                              venueId: venue.id,
                              isVerified: nextVerified,
                            );
                            setState(() {});
                            void rollback() {
                              widget.adminService.setVenueVerified(
                                actorId: widget.actorId,
                                venueId: venue.id,
                                isVerified: !nextVerified,
                              );
                            }

                            final msg = nextVerified
                                ? 'Verified ${updated.name}.'
                                : 'Marked ${updated.name} pending verification.';
                            if (widget.onSyncWrite != null) {
                              await widget.onSyncWrite!(
                                persist: widget.onSaveVenue != null
                                    ? () => widget.onSaveVenue!(updated)
                                    : null,
                                successMessage: msg,
                                onFailureRollback: rollback,
                              );
                            } else if (widget.onSaveVenue != null) {
                              final res = await widget.onSaveVenue!(updated);
                              if (!res.success) {
                                rollback();
                                if (mounted) setState(() {});
                                widget.onNotifyFeedback?.call(
                                  res.errorMessage ??
                                      'Could not update venue verification.',
                                  isError: true,
                                );
                                return;
                              }
                              widget.onNotifyFeedback?.call(msg);
                            } else {
                              widget.onNotifyFeedback?.call(msg);
                            }
                          } catch (e) {
                            widget.onNotifyFeedback?.call(
                              'Could not update venue verification: $e',
                              isError: true,
                            );
                          }
                        },
                  child: Text(venue.isVerified ? 'Unverify' : 'Verify'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _VenueInspectorForm extends StatefulWidget {
  const _VenueInspectorForm({
    required this.existing,
    required this.onSave,
    required this.onCancel,
  });

  final CommercialVenue? existing;
  final Future<void> Function(CommercialVenue venue) onSave;
  final VoidCallback onCancel;

  @override
  State<_VenueInspectorForm> createState() => _VenueInspectorFormState();
}

class _VenueInspectorFormState extends State<_VenueInspectorForm> {
  late final TextEditingController _idCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _suburbCtrl;
  late final TextEditingController _addressCtrl;
  late final TextEditingController _latCtrl;
  late final TextEditingController _lngCtrl;
  late final TextEditingController _hoursCtrl;
  late final TextEditingController _chairsCtrl;
  late final TextEditingController _abeChairsCtrl;
  late final TextEditingController _feeCtrl;
  late String _city;
  late CommercialVenueType _venueType;
  late bool _isVerified;
  late bool _addendumAccepted;
  late bool _receptionCheckInReady;
  String? _inlineError;

  bool get _isNew => widget.existing == null;

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _idCtrl = TextEditingController(
      text: existing?.id ?? 'venue_${DateTime.now().millisecondsSinceEpoch}',
    );
    _nameCtrl = TextEditingController(text: existing?.name ?? '');
    _city = existing?.city ?? 'CPT';
    _suburbCtrl = TextEditingController(text: existing?.suburb ?? '');
    _addressCtrl = TextEditingController(text: existing?.address ?? '');
    _venueType = existing?.type ?? CommercialVenueType.verifiedStudio;
    _latCtrl = TextEditingController(text: existing?.latitude?.toString() ?? '');
    _lngCtrl = TextEditingController(text: existing?.longitude?.toString() ?? '');
    _hoursCtrl = TextEditingController(
      text: existing?.operatingHours ?? 'Tue - Sat 09:00 - 18:00',
    );
    _chairsCtrl =
        TextEditingController(text: existing?.chairCount?.toString() ?? '');
    _abeChairsCtrl = TextEditingController(
      text: existing?.abeChairAllocation?.toString() ?? '',
    );
    _feeCtrl = TextEditingController(
      text: (existing?.halfHourChairRateZar ?? 0).toString(),
    );
    _isVerified = existing?.isVerified ??
        (_venueType == CommercialVenueType.verifiedStudio);
    _addendumAccepted = existing?.addendumAccepted ?? false;
    _receptionCheckInReady = existing?.receptionCheckInReady ?? false;
  }

  @override
  void dispose() {
    _idCtrl.dispose();
    _nameCtrl.dispose();
    _suburbCtrl.dispose();
    _addressCtrl.dispose();
    _latCtrl.dispose();
    _lngCtrl.dispose();
    _hoursCtrl.dispose();
    _chairsCtrl.dispose();
    _abeChairsCtrl.dispose();
    _feeCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isPartner = _venueType == CommercialVenueType.partnerSalon;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: const Key('admin_venue_id_input'),
          controller: _idCtrl,
          enabled: _isNew,
          decoration: const InputDecoration(
            labelText: 'Venue ID',
            hintText: 'e.g. venue_cpt_gardens_01',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_venue_name_input'),
          controller: _nameCtrl,
          decoration: const InputDecoration(labelText: 'Studio / Salon Name'),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: <Widget>[
            for (final c in const <String>['CPT', 'JHB'])
              ChoiceChip(
                label: Text(c),
                selected: _city == c,
                onSelected: (_) => setState(() => _city = c),
              ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_venue_suburb_input'),
          controller: _suburbCtrl,
          decoration: const InputDecoration(labelText: 'Suburb'),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_venue_address_input'),
          controller: _addressCtrl,
          decoration: const InputDecoration(
            labelText: 'Commercial Street Address',
          ),
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<CommercialVenueType>(
          key: const Key('admin_venue_type_dropdown'),
          initialValue: _venueType,
          decoration: const InputDecoration(labelText: 'Venue Type'),
          items: <DropdownMenuItem<CommercialVenueType>>[
            for (final t in CommercialVenueType.values)
              DropdownMenuItem<CommercialVenueType>(
                value: t,
                child: Text(t.label),
              ),
          ],
          onChanged: (val) {
            if (val != null) {
              setState(() {
                _venueType = val;
                if (val == CommercialVenueType.partnerSalon &&
                    (!_addendumAccepted || !_receptionCheckInReady)) {
                  _isVerified = false;
                }
              });
            }
          },
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('admin_venue_lat_input'),
                controller: _latCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Latitude',
                  hintText: '-33.9180',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('admin_venue_lng_input'),
                controller: _lngCtrl,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                  signed: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Longitude',
                  hintText: '18.3880',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_venue_hours_input'),
          controller: _hoursCtrl,
          decoration: const InputDecoration(labelText: 'Operating Hours'),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('admin_venue_chairs_input'),
                controller: _chairsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Total Chairs'),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('admin_venue_abe_chairs_input'),
                controller: _abeChairsCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Glossit Chairs'),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_venue_fee_input'),
          controller: _feeCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Chair-Use Rate (ZAR per 30 min)',
          ),
        ),
        if (isPartner) ...<Widget>[
          const SizedBox(height: 8),
          SwitchListTile.adaptive(
            key: const Key('admin_venue_addendum_switch'),
            contentPadding: EdgeInsets.zero,
            activeTrackColor: BrandConfig.sageSuccess,
            title: const Text('1-Page Partner Salon Addendum Signed'),
            value: _addendumAccepted,
            onChanged: (val) => setState(() {
              _addendumAccepted = val;
              if (!val) _isVerified = false;
            }),
          ),
          SwitchListTile.adaptive(
            key: const Key('admin_venue_reception_switch'),
            contentPadding: EdgeInsets.zero,
            activeTrackColor: BrandConfig.sageSuccess,
            title: const Text('Reception Check-In Desk Ready'),
            value: _receptionCheckInReady,
            onChanged: (val) => setState(() {
              _receptionCheckInReady = val;
              if (!val) _isVerified = false;
            }),
          ),
        ],
        SwitchListTile.adaptive(
          key: const Key('admin_venue_verified_switch'),
          contentPadding: EdgeInsets.zero,
          activeTrackColor: BrandConfig.sageSuccess,
          title: const Text('Verified Commercial Venue'),
          value: _isVerified,
          onChanged: (val) {
            if (val &&
                isPartner &&
                (!_addendumAccepted || !_receptionCheckInReady)) {
              setState(() {
                _inlineError =
                    'Partner Salons require signed 1-page Addendum and Reception Check-In before verification.';
              });
              return;
            }
            setState(() {
              _inlineError = null;
              _isVerified = val;
            });
          },
        ),
        if (_inlineError != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _inlineError!,
            key: const Key('admin_venue_error_text'),
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: BrandConfig.errorTerracotta,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                onPressed: widget.onCancel,
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                key: const Key('admin_venue_save_button'),
                onPressed: () {
                  final latText = _latCtrl.text.trim();
                  final lngText = _lngCtrl.text.trim();
                  if (latText.isEmpty != lngText.isEmpty) {
                    setState(() {
                      _inlineError =
                          'Provide both latitude and longitude together, or leave both blank.';
                    });
                    return;
                  }
                  double? lat;
                  double? lng;
                  if (latText.isNotEmpty) {
                    lat = double.tryParse(latText);
                    lng = double.tryParse(lngText);
                    if (lat == null || lng == null) {
                      setState(() {
                        _inlineError =
                            'Latitude and longitude must be valid decimal numbers.';
                      });
                      return;
                    }
                  }
                  int? chairs;
                  if (_chairsCtrl.text.trim().isNotEmpty) {
                    chairs = int.tryParse(_chairsCtrl.text.trim());
                    if (chairs == null) {
                      setState(() => _inlineError = 'Total chairs must be a whole number.');
                      return;
                    }
                  }
                  int? abeChairs;
                  if (_abeChairsCtrl.text.trim().isNotEmpty) {
                    abeChairs = int.tryParse(_abeChairsCtrl.text.trim());
                    if (abeChairs == null) {
                      setState(() => _inlineError = 'Glossit chairs must be a whole number.');
                      return;
                    }
                  }
                  final fee = int.tryParse(_feeCtrl.text.trim());
                  if (fee == null) {
                    setState(() {
                      _inlineError =
                          'Chair rate must be a whole number in Rands (per 30 min).';
                    });
                    return;
                  }
                  if (isPartner &&
                      _isVerified &&
                      (!_addendumAccepted || !_receptionCheckInReady)) {
                    setState(() {
                      _inlineError =
                          'Partner Salons require signed 1-page Addendum and Reception Check-In before verification.';
                    });
                    return;
                  }
                  try {
                    final venue = CommercialVenue(
                      id: _idCtrl.text.trim(),
                      name: _nameCtrl.text.trim(),
                      city: _city,
                      suburb: _suburbCtrl.text.trim(),
                      address: _addressCtrl.text.trim(),
                      type: _venueType,
                      isVerified: _isVerified,
                      hourlyChairRateCents: fee * 200,
                      addendumAccepted: _addendumAccepted,
                      addendumAcceptedAtIso: _addendumAccepted
                          ? (widget.existing?.addendumAcceptedAtIso ??
                              DateTime.now().toUtc().toIso8601String())
                          : null,
                      addendumVersion: _addendumAccepted ? 'v1.0' : null,
                      receptionCheckInReady: _receptionCheckInReady,
                      bankDetailsVerified:
                          widget.existing?.bankDetailsVerified ?? false,
                      latitude: lat,
                      longitude: lng,
                      operatingHours: _hoursCtrl.text.trim(),
                      chairCount: chairs,
                      abeChairAllocation: abeChairs,
                    );
                    widget.onSave(venue);
                  } catch (e) {
                    setState(() => _inlineError = e.toString());
                  }
                },
                child: const Text('Save Venue'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
