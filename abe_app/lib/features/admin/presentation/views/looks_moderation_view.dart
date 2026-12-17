import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../portfolio/domain/models/visual_contract_item.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../data/admin_firestore_repository.dart';
import '../../domain/services/admin_command_service.dart';
import '../widgets/admin_inspector_drawer.dart';
import '../widgets/warm_metric_card.dart';
import 'artists_auditions_view.dart';

/// Workspace 4: Looks & Moderation
///
/// Renders the booked nail look gallery (`visual_contract_items`), policy warning
/// chips (`< R250 Floor`, `> 35% Chair Fee`, `Unverified Venue`), Approve/Hide/Edit
/// moderation actions, and the In-App Founding Look Seeder Drawer (replacing
/// `public-site/admin-seeder.html`).
class LooksModerationView extends StatefulWidget {
  const LooksModerationView({
    super.key,
    required this.actorId,
    required this.adminService,
    required this.cityFilter,
    required this.searchQuery,
    required this.openInspector,
    required this.closeInspector,
    this.repository,
    this.onNotifyFeedback,
  });

  final String actorId;
  final AdminCommandService adminService;
  final String cityFilter;
  final String searchQuery;
  final InspectorOpenCallback openInspector;
  final VoidCallback closeInspector;
  final AdminFirestoreRepository? repository;
  final void Function(String message, {bool isError})? onNotifyFeedback;

  @override
  State<LooksModerationView> createState() => _LooksModerationViewState();
}

class _LooksModerationViewState extends State<LooksModerationView> {
  String _statusFilter = 'all';

  bool _canModerate() =>
      widget.adminService
          .hasActivePermission(widget.actorId, AbePermissions.techsApprove) ||
      widget.adminService
          .hasActivePermission(widget.actorId, AbePermissions.techsAwardPro);

  void _openFoundingSeeder() {
    widget.openInspector(
      title: 'In-App Founding Look Seeder',
      subtitle:
          'Publishes a compliant booked nail look directly to visual_contract_items (R250 floor, verified venue, <= 35% chair fee).',
      builder: (context) => _FoundingLookSeederForm(
        artists: widget.adminService.artists,
        venues: widget.adminService.venues.where((v) => v.isVerified).toList(),
        onCancel: widget.closeInspector,
        onSeed: ({
          required String techId,
          required String title,
          required String photoUrl,
          required int basePriceZar,
          required int baseDurationMinutes,
          required String venueId,
          required String styleCategory,
        }) async {
          final created = widget.adminService.seedFoundingLook(
            actorId: widget.actorId,
            techId: techId,
            title: title,
            photoUrl: photoUrl,
            basePriceZar: basePriceZar,
            baseDurationMinutes: baseDurationMinutes,
            venueId: venueId,
            styleCategory: styleCategory,
          );
          final res = await widget.repository?.seedFoundingLook(
            look: created.item,
            seededBy: widget.actorId,
            createdAtIso: DateTime.now().toUtc().toIso8601String(),
          );
          if (res != null && !res.success) {
            widget.adminService.removeLook(created.item.id);
            if (mounted) setState(() {});
            widget.onNotifyFeedback?.call(
              res.errorMessage ?? 'Could not seed founding nail look.',
              isError: true,
            );
            return;
          }
          widget.closeInspector();
          if (mounted) setState(() {});
          widget.onNotifyFeedback?.call(
            'Seeded founding look "${created.item.title}" (R${created.item.basePriceZar}).',
          );
        },
      ),
    );
  }

  void _openEditLookInspector(LookModerationRecord record) {
    widget.openInspector(
      title: 'Edit Look Pricing & Duration',
      subtitle: '${record.item.title} by ${record.item.techDisplayName}',
      builder: (context) => _EditLookPricingForm(
        record: record,
        onCancel: widget.closeInspector,
        onSave: (priceZar, durationMinutes, reason) async {
          try {
            final updated = widget.adminService.moderateLook(
              actorId: widget.actorId,
              lookId: record.item.id,
              moderationStatus: record.moderationStatus,
              moderationReason: reason,
              updatedBasePriceZar: priceZar,
              updatedBaseDurationMinutes: durationMinutes,
            );
            final res = await widget.repository?.saveLookModeration(
              itemId: updated.item.id,
              moderationStatus: updated.moderationStatus,
              moderationReason: updated.moderationReason,
              basePriceZar: updated.item.basePriceZar,
              baseDurationMinutes: updated.item.baseDurationMinutes,
            );
            if (res != null && !res.success) {
              widget.adminService.moderateLook(
                actorId: widget.actorId,
                lookId: record.item.id,
                moderationStatus: record.moderationStatus,
                moderationReason: record.moderationReason,
                updatedBasePriceZar: record.item.basePriceZar,
                updatedBaseDurationMinutes: record.item.baseDurationMinutes,
              );
              if (mounted) setState(() {});
              widget.onNotifyFeedback?.call(
                res.errorMessage ?? 'Could not update look moderation status.',
                isError: true,
              );
              return;
            }
            widget.closeInspector();
            if (mounted) setState(() {});
            widget.onNotifyFeedback?.call(
              'Updated "${updated.item.title}" to R${updated.item.basePriceZar} (${updated.item.baseDurationMinutes} mins).',
            );
          } catch (e) {
            widget.onNotifyFeedback?.call(
              'Could not update look pricing: $e',
              isError: true,
            );
          }
        },
      ),
    );
  }

  Future<void> _setModeration(
    LookModerationRecord record,
    String nextStatus,
  ) async {
    if (nextStatus == 'hidden') {
      final confirmed = await AdminInspectorDrawer.confirmAction(
        context: context,
        title: 'Hide Nail Look?',
        message:
            'Hide "${record.item.title}" by ${record.item.techDisplayName} from client discovery?',
        confirmLabel: 'Hide Look',
        isDestructive: true,
      );
      if (!confirmed || !mounted) return;
    }

    final prevStatus = record.moderationStatus;
    try {
      final updated = widget.adminService.moderateLook(
        actorId: widget.actorId,
        lookId: record.item.id,
        moderationStatus: nextStatus,
      );
      final res = await widget.repository?.saveLookModeration(
        itemId: updated.item.id,
        moderationStatus: nextStatus,
      );
      if (res != null && !res.success) {
        widget.adminService.moderateLook(
          actorId: widget.actorId,
          lookId: record.item.id,
          moderationStatus: prevStatus,
          moderationReason: record.moderationReason,
        );
        if (mounted) setState(() {});
        widget.onNotifyFeedback?.call(
          res.errorMessage ?? 'Could not update look moderation status.',
          isError: true,
        );
        return;
      }
      if (mounted) setState(() {});
      widget.onNotifyFeedback?.call(
        'Marked "${updated.item.title}" as ${nextStatus.toUpperCase()}.',
      );
    } catch (e) {
      widget.onNotifyFeedback?.call(
        'Could not update look status: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    if (!_canModerate()) {
      return AdminSurfaceCard(
        borderColor: BrandConfig.errorTerracotta,
        child: Text(
          'Requires techs.approve or techs.award_pro permission to moderate nail looks.',
          style: textTheme.bodyMedium?.copyWith(color: BrandConfig.espresso),
        ),
      );
    }

    final query = widget.searchQuery.trim().toLowerCase();
    final filtered = widget.adminService.looks.where((record) {
      final item = record.item;
      if (widget.cityFilter != 'ALL' && item.city != widget.cityFilter) {
        return false;
      }
      if (_statusFilter != 'all' && record.moderationStatus != _statusFilter) {
        return false;
      }
      if (query.isNotEmpty) {
        final hay =
            '${item.title} ${item.techDisplayName} ${item.venueName} ${item.styleCategory}'
                .toLowerCase();
        if (!hay.contains(query)) return false;
      }
      return true;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: <Widget>[
            Text(
              'Nail Looks Gallery (${filtered.length})',
              style: textTheme.headlineMedium,
            ),
            if (widget.adminService
                .hasActivePermission(widget.actorId, AbePermissions.techsApprove))
              ElevatedButton.icon(
                key: const Key('admin_open_look_seeder_button'),
                onPressed: _openFoundingSeeder,
                icon: const Icon(Icons.add_photo_alternate_outlined, size: 18),
                label: const Text('Seed Founding Look'),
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
              ('approved', 'Approved'),
              ('pending', 'Pending'),
              ('hidden', 'Hidden'),
            ])
              ChoiceChip(
                key: Key('admin_looks_filter_${entry.$1}'),
                label: Text(entry.$2),
                selected: _statusFilter == entry.$1,
                onSelected: (_) => setState(() => _statusFilter = entry.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (filtered.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No nail look listings match this filter.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final record in filtered) _buildLookCard(textTheme, record),
      ],
    );
  }

  void _openLookLightbox(VisualContractItem item) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => Dialog(
        key: const Key('admin_look_lightbox_dialog'),
        backgroundColor: BrandConfig.surfaceCard,
        insetPadding: const EdgeInsets.all(20),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 620),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            item.title,
                            style: Theme.of(context).textTheme.headlineMedium,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                          Text(
                            '${item.techDisplayName} • ${item.city} • R${item.basePriceZar} (${item.baseDurationMinutes} mins)',
                            style: Theme.of(context).textTheme.bodySmall,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      key: const Key('admin_look_lightbox_close'),
                      tooltip: 'Close lightbox',
                      onPressed: () => Navigator.of(dialogContext).pop(),
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                    child: Container(
                      color: BrandConfig.bgCream,
                      child: InteractiveViewer(
                        minScale: 1.0,
                        maxScale: 4.0,
                        child: Center(
                          child: BrandConfig.localSampleAssetForUrl(
                                      item.photoUrl) !=
                                  null
                              ? Image.asset(
                                  BrandConfig.localSampleAssetForUrl(
                                      item.photoUrl)!,
                                  fit: BoxFit.contain,
                                )
                              : Image.network(
                                  item.photoUrl,
                                  fit: BoxFit.contain,
                                  errorBuilder: (_, _, _) => Container(
                              color: BrandConfig.blushSoft,
                              alignment: Alignment.center,
                              padding: const EdgeInsets.all(24),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: <Widget>[
                                  const Icon(
                                    Icons.spa_outlined,
                                    size: 40,
                                    color: BrandConfig.roseDark,
                                  ),
                                  const SizedBox(height: 8),
                                  Text(
                                    item.title,
                                    style: Theme.of(context).textTheme.titleSmall,
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLookCard(TextTheme textTheme, LookModerationRecord record) {
    final item = record.item;
    final warnings = widget.adminService.evaluateLookPolicyWarnings(record);
    final isHidden = record.moderationStatus == 'hidden';

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: AdminSurfaceCard(
        key: Key('admin_look_card_${item.id}'),
        borderColor: warnings.isNotEmpty
            ? BrandConfig.errorTerracotta
            : BrandConfig.borderWarm,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                InkWell(
                  key: Key('admin_look_photo_${item.id}'),
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => _openLookLightbox(item),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Stack(
                      children: <Widget>[
                        SizedBox(
                          width: 76,
                          height: 88,
                          child: BrandConfig.localSampleAssetForUrl(
                                      item.photoUrl) !=
                                  null
                              ? Image.asset(
                                  BrandConfig.localSampleAssetForUrl(
                                      item.photoUrl)!,
                                  fit: BoxFit.cover,
                                )
                              : Image.network(
                                  item.photoUrl,
                                  fit: BoxFit.cover,
                                  errorBuilder: (_, _, _) => Container(
                              color: BrandConfig.blushSoft,
                              alignment: Alignment.center,
                              child: const Icon(
                                Icons.spa_outlined,
                                color: BrandConfig.roseDark,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          right: 4,
                          bottom: 4,
                          child: Container(
                            padding: const EdgeInsets.all(3),
                            decoration: BoxDecoration(
                              color: BrandConfig.espresso.withValues(alpha: 0.72),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Icon(
                              Icons.zoom_in_rounded,
                              size: 12,
                              color: BrandConfig.surfaceCard,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: Text(
                              item.title,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          AdminStatusPill(
                            label: record.moderationStatus.toUpperCase(),
                            background: isHidden
                                ? BrandConfig.errorSoft
                                : (record.moderationStatus == 'approved'
                                    ? BrandConfig.sageSoft
                                    : BrandConfig.blushSoft),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        '${item.techDisplayName} • ${item.city} • ${item.venueName}',
                        style: textTheme.bodySmall,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'R${item.basePriceZar} • ${item.baseDurationMinutes} mins • ${item.styleCategory}',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.espresso,
                          fontWeight: FontWeight.w700,
                          fontFeatures: const <FontFeature>[
                            FontFeature.tabularFigures(),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            if (warnings.isNotEmpty) ...<Widget>[
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: <Widget>[
                  for (final w in warnings)
                    AdminStatusPill(
                      label: w,
                      background: BrandConfig.errorSoft,
                      borderColor: BrandConfig.errorTerracotta,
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
                  key: Key('admin_look_edit_${item.id}'),
                  onPressed: () => _openEditLookInspector(record),
                  child: const Text('Edit'),
                ),
                if (record.moderationStatus != 'approved')
                  ElevatedButton(
                    key: Key('admin_look_approve_${item.id}'),
                    onPressed: () => _setModeration(record, 'approved'),
                    child: const Text('Approve'),
                  ),
                if (!isHidden)
                  OutlinedButton(
                    key: Key('admin_look_hide_${item.id}'),
                    onPressed: () => _setModeration(record, 'hidden'),
                    child: const Text('Hide'),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FoundingLookSeederForm extends StatefulWidget {
  const _FoundingLookSeederForm({
    required this.artists,
    required this.venues,
    required this.onSeed,
    required this.onCancel,
  });

  final List<TechProfile> artists;
  final List<CommercialVenue> venues;
  final Future<void> Function({
    required String techId,
    required String title,
    required String photoUrl,
    required int basePriceZar,
    required int baseDurationMinutes,
    required String venueId,
    required String styleCategory,
  }) onSeed;
  final VoidCallback onCancel;

  @override
  State<_FoundingLookSeederForm> createState() =>
      _FoundingLookSeederFormState();
}

class _FoundingLookSeederFormState extends State<_FoundingLookSeederForm> {
  late String _selectedTechId;
  late String _selectedVenueId;
  final TextEditingController _titleCtrl = TextEditingController();
  final TextEditingController _photoUrlCtrl = TextEditingController(
    text:
        'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/demo%2Ffounding_look.jpg?alt=media',
  );
  final TextEditingController _priceCtrl = TextEditingController(text: '380');
  final TextEditingController _durationCtrl = TextEditingController(text: '90');
  String _styleCategory = 'BIAB & Structured Gel';
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _selectedTechId =
        widget.artists.isNotEmpty ? widget.artists.first.userId : '';
    _selectedVenueId = widget.venues.isNotEmpty ? widget.venues.first.id : '';
  }

  @override
  void dispose() {
    _titleCtrl.dispose();
    _photoUrlCtrl.dispose();
    _priceCtrl.dispose();
    _durationCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (widget.artists.isNotEmpty)
          DropdownButtonFormField<String>(
            key: const Key('seeder_artist_dropdown'),
            initialValue: _selectedTechId,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Founding Artist'),
            items: <DropdownMenuItem<String>>[
              for (final a in widget.artists)
                DropdownMenuItem<String>(
                  value: a.userId,
                  child: Text('${a.displayName} (${a.city})'),
                ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _selectedTechId = val);
            },
          ),
        const SizedBox(height: 10),
        if (widget.venues.isNotEmpty)
          DropdownButtonFormField<String>(
            key: const Key('seeder_venue_dropdown'),
            initialValue: _selectedVenueId,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Verified Commercial Studio / Partner Salon',
            ),
            items: <DropdownMenuItem<String>>[
              for (final v in widget.venues)
                DropdownMenuItem<String>(
                  value: v.id,
                  child: Text('${v.name} (${v.city})'),
                ),
            ],
            onChanged: (val) {
              if (val != null) setState(() => _selectedVenueId = val);
            },
          ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('seeder_title_input'),
          controller: _titleCtrl,
          decoration: const InputDecoration(
            labelText: 'Look Title',
            hintText: 'e.g. Sheer Blush BIAB & Micro French',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('seeder_photo_url_input'),
          controller: _photoUrlCtrl,
          decoration: const InputDecoration(labelText: 'HTTPS Photo URL'),
        ),
        const SizedBox(height: 10),
        Row(
          children: <Widget>[
            Expanded(
              child: TextField(
                key: const Key('seeder_price_input'),
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Base Price (ZAR, min R250)',
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                key: const Key('seeder_duration_input'),
                controller: _durationCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Duration (mins)',
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
          initialValue: _styleCategory,
          decoration: const InputDecoration(labelText: 'Style Category'),
          items: const <DropdownMenuItem<String>>[
            DropdownMenuItem(
              value: 'BIAB & Structured Gel',
              child: Text('BIAB & Structured Gel'),
            ),
            DropdownMenuItem(
              value: 'Gel-X & Extensions',
              child: Text('Gel-X & Extensions'),
            ),
            DropdownMenuItem(
              value: 'Acrylic & Sculpted Art',
              child: Text('Acrylic & Sculpted Art'),
            ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _styleCategory = val);
          },
        ),
        if (_inlineError != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _inlineError!,
            key: const Key('seeder_error_text'),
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
                key: const Key('seeder_submit_button'),
                onPressed: () async {
                  final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
                  final duration = int.tryParse(_durationCtrl.text.trim()) ?? 0;
                  if (_titleCtrl.text.trim().length < 4) {
                    setState(() => _inlineError = 'Enter a descriptive look title.');
                    return;
                  }
                  if (price < BrandConfig.minBasePriceZar) {
                    setState(
                      () => _inlineError =
                          'Look price must be at least R${BrandConfig.minBasePriceZar}.',
                    );
                    return;
                  }
                  if (duration < 30 || duration > 300) {
                    setState(
                      () => _inlineError =
                          'Duration must be between 30 and 300 minutes.',
                    );
                    return;
                  }
                  try {
                    await widget.onSeed(
                      techId: _selectedTechId,
                      title: _titleCtrl.text.trim(),
                      photoUrl: _photoUrlCtrl.text.trim(),
                      basePriceZar: price,
                      baseDurationMinutes: duration,
                      venueId: _selectedVenueId,
                      styleCategory: _styleCategory,
                    );
                  } catch (e) {
                    if (mounted) {
                      setState(() => _inlineError = e.toString());
                    }
                  }
                },
                child: const Text('Publish Founding Look'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _EditLookPricingForm extends StatefulWidget {
  const _EditLookPricingForm({
    required this.record,
    required this.onSave,
    required this.onCancel,
  });

  final LookModerationRecord record;
  final Future<void> Function(int priceZar, int durationMinutes, String reason)
      onSave;
  final VoidCallback onCancel;

  @override
  State<_EditLookPricingForm> createState() => _EditLookPricingFormState();
}

class _EditLookPricingFormState extends State<_EditLookPricingForm> {
  late final TextEditingController _priceCtrl;
  late final TextEditingController _durationCtrl;
  final TextEditingController _reasonCtrl = TextEditingController();
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _priceCtrl =
        TextEditingController(text: widget.record.item.basePriceZar.toString());
    _durationCtrl = TextEditingController(
      text: widget.record.item.baseDurationMinutes.toString(),
    );
  }

  @override
  void dispose() {
    _priceCtrl.dispose();
    _durationCtrl.dispose();
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: const Key('look_edit_price_input'),
          controller: _priceCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Base Price (ZAR)'),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('look_edit_duration_input'),
          controller: _durationCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'Duration (minutes)'),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('look_edit_reason_input'),
          controller: _reasonCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Moderation Note',
            hintText: 'Adjusted to meet R250 floor or 35% chair-fee cap.',
          ),
        ),
        if (_inlineError != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _inlineError!,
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
                key: const Key('look_edit_save_button'),
                onPressed: () async {
                  final price = int.tryParse(_priceCtrl.text.trim()) ?? 0;
                  final mins = int.tryParse(_durationCtrl.text.trim()) ?? 0;
                  if (price < BrandConfig.minBasePriceZar) {
                    setState(
                      () => _inlineError =
                          'Base price must meet R${BrandConfig.minBasePriceZar} floor.',
                    );
                    return;
                  }
                  if (mins < 30 || mins > 300) {
                    setState(
                      () => _inlineError =
                          'Duration must be between 30 and 300 minutes.',
                    );
                    return;
                  }
                  try {
                    await widget.onSave(price, mins, _reasonCtrl.text.trim());
                  } catch (e) {
                    if (mounted) {
                      setState(() => _inlineError = e.toString());
                    }
                  }
                },
                child: const Text('Save Changes'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
