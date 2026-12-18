import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/firebase_backend_service.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../booking/domain/models/booking_modifier.dart';
import '../../../legal/presentation/screens/legal_document_screen.dart';
import '../../../venue/domain/models/commercial_venue.dart';

/// Top-level workspace roles supported by the Glossit application shell.
enum AbeAppRole {
  client('Client', 'Browse nearby nail artists, book verified venues, and manage wallet'),
  tech('Nail Artist', 'Manage calendar, looks, earnings, and profile'),
  salonPartner('Partner Salon', 'Free live chair diary, staff logins, and Empty Chair revenue'),
  admin('Operations & Admin', 'Artists, salons, disputes, payouts, and UAC');

  const AbeAppRole(this.label, this.subtitle);

  final String label;
  final String subtitle;
}

/// Client & Account Profile screen with personal details, saved cards,
/// preferred city/location settings, and account actions.
class AccountProfileScreen extends StatefulWidget {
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
    this.onUpdateProfile,
    this.onUpdateProfileDetails,
    this.onUpdateTechSettings,
    this.onAccountDeleted,
    this.initialPhone,
    this.initialBio = '',
    this.initialPreferredVenueIds,
    this.initialDefaultExtras,
    this.initialBookingRemindersEnabled = true,
    this.onBookingRemindersChanged,
    this.verifiedVenues,
    this.salonVenue,
    this.onSubmitLocationMoveRequest,
    this.appBarActions,
  });

  final String userFullName;
  final String userEmail;
  final String activeCityFilter;
  final AbeAppRole activeRole;
  final bool previewMode;
  final ValueChanged<String> onCityChanged;
  final ValueChanged<AbeAppRole> onRoleSelected;
  final VoidCallback onOpenAuth;
  final void Function(String fullName, String email)? onUpdateProfile;
  final void Function({
    required String fullName,
    required String email,
    required String phone,
    required String bio,
  })? onUpdateProfileDetails;
  final void Function({
    required List<String> preferredVenueIds,
    required List<TechExtraOption> defaultExtras,
    required String bio,
  })? onUpdateTechSettings;
  final VoidCallback? onAccountDeleted;
  final String? initialPhone;
  final String initialBio;
  final List<String>? initialPreferredVenueIds;
  final List<TechExtraOption>? initialDefaultExtras;
  final bool initialBookingRemindersEnabled;
  final ValueChanged<bool>? onBookingRemindersChanged;
  final List<CommercialVenue>? verifiedVenues;
  final CommercialVenue? salonVenue;
  final Future<bool> Function({
    required String toVenueId,
    required String toVenueName,
    required String city,
    String? reason,
  })? onSubmitLocationMoveRequest;
  final List<Widget>? appBarActions;

  @override
  State<AccountProfileScreen> createState() => _AccountProfileScreenState();
}

class _AccountProfileScreenState extends State<AccountProfileScreen> {
  late bool _bookingRemindersEnabled;
  bool _autoDetectCity = false;
  late String _phoneNumber;
  late String _bio;
  final Set<String> _preferredVenueIds = <String>{};
  late List<_EditableExtra> _globalExtras;

  String get _effectiveCity =>
      widget.activeCityFilter.toUpperCase() == 'JHB' ? 'JHB' : 'CPT';

  static const Map<String, List<({String id, String name})>> _fallbackVenueSpecs =
      <String, List<({String id, String name})>>{
    'CPT': <({String id, String name})>[
      (id: 'venue_cpt_seapoint_01', name: 'Atelier Rose Studio, Sea Point'),
      (id: 'venue_cpt_claremont_02', name: 'Cavendish Lane Nail Bar, Claremont'),
      (id: 'venue_cpt_century_03', name: 'Canal Walk Partner Salon, Century City'),
      (id: 'venue_cpt_gardens_04', name: 'Kloof Botanica Nail Bar, Gardens'),
      (id: 'venue_cpt_greenpoint_05', name: 'Somerset Silk Studio, Green Point'),
    ],
    'JHB': <({String id, String name})>[
      (id: 'venue_jhb_rosebank_01', name: 'House of Alabaster, Rosebank'),
      (id: 'venue_jhb_sandton_02', name: 'Sandton Square Studio, Sandton'),
      (id: 'venue_jhb_melville_03', name: '7th Street Beauty Collective, Melville'),
      (id: 'venue_jhb_parkhurst_04', name: '4th Avenue Gloss Lounge, Parkhurst'),
      (id: 'venue_jhb_fourways_05', name: 'Pineslopes Beauty Collective, Fourways'),
    ],
  };

  List<({String id, String name})> _venueOptionsForCity(String cityCode) {
    final code = cityCode.toUpperCase() == 'JHB' ? 'JHB' : 'CPT';
    final live = (widget.verifiedVenues ?? const <CommercialVenue>[])
        .where((v) => v.isVerified && v.city == code)
        .map((v) => (id: v.id, name: v.name))
        .toList();
    if (live.isNotEmpty) return live;
    return _fallbackVenueSpecs[code] ?? _fallbackVenueSpecs['CPT']!;
  }

  Set<String> get _activeCitySelectedVenueIds {
    final options = _venueOptionsForCity(_effectiveCity);
    final cityIds = options.map((v) => v.id).toSet();
    final valid = _preferredVenueIds.where(cityIds.contains).toSet();
    if (valid.isEmpty && options.isNotEmpty) {
      return <String>{options.first.id};
    }
    return valid;
  }

  List<_EditableExtra> _buildInitialExtras() {
    final hydrated = widget.initialDefaultExtras;
    if (hydrated != null && hydrated.isNotEmpty) {
      return hydrated
          .map(
            (e) => _EditableExtra(
              id: e.id,
              name: e.name,
              priceZar: e.additionalPriceZar,
              durationMinutes: e.additionalDurationMinutes,
              enabled: true,
            ),
          )
          .toList();
    }
    return BookingModifier.standardPresets()
        .map(
          (m) => _EditableExtra(
            id: m.id,
            name: m.name,
            priceZar: m.priceZar,
            durationMinutes: m.durationMinutes,
            enabled: true,
          ),
        )
        .toList();
  }

  void _initPreferredVenues(String cityCode) {
    _preferredVenueIds.clear();
    final options = _venueOptionsForCity(cityCode);
    final seeded = widget.initialPreferredVenueIds;
    if (seeded != null && seeded.isNotEmpty) {
      for (final raw in seeded.take(TechProfile.maxPreferredVenues)) {
        final match = options.where((o) => o.id == raw || o.name == raw);
        if (match.isNotEmpty) {
          _preferredVenueIds.add(match.first.id);
        } else if (raw.trim().isNotEmpty) {
          _preferredVenueIds.add(raw.trim());
        }
      }
    }
    _syncPreferredSalonsToCity(cityCode);
  }

  @override
  void initState() {
    super.initState();
    _bookingRemindersEnabled = widget.initialBookingRemindersEnabled;
    final cleanPhone = widget.initialPhone?.trim();
    _phoneNumber = cleanPhone ?? '';
    _bio = widget.initialBio;
    _globalExtras = _buildInitialExtras();
    _initPreferredVenues(_effectiveCity);
  }

  @override
  void didUpdateWidget(covariant AccountProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.activeCityFilter != widget.activeCityFilter ||
        oldWidget.verifiedVenues != widget.verifiedVenues) {
      _syncPreferredSalonsToCity(_effectiveCity);
    }
    if (oldWidget.initialBookingRemindersEnabled !=
        widget.initialBookingRemindersEnabled) {
      _bookingRemindersEnabled = widget.initialBookingRemindersEnabled;
    }
    if (oldWidget.initialPhone != widget.initialPhone) {
      _phoneNumber = widget.initialPhone?.trim() ?? '';
    }
    if (oldWidget.initialBio != widget.initialBio) {
      _bio = widget.initialBio;
    }
    if (oldWidget.initialPreferredVenueIds != widget.initialPreferredVenueIds) {
      _initPreferredVenues(_effectiveCity);
    }
    if (oldWidget.initialDefaultExtras != widget.initialDefaultExtras) {
      _globalExtras = _buildInitialExtras();
    }
  }

  void _syncPreferredSalonsToCity(String cityCode) {
    final options = _venueOptionsForCity(cityCode);
    final cityIds = options.map((v) => v.id).toSet();
    _preferredVenueIds.removeWhere((id) => !cityIds.contains(id));
    if (_preferredVenueIds.isEmpty && options.isNotEmpty) {
      _preferredVenueIds.add(options.first.id);
    }
  }

  void _emitTechSettings() {
    final callback = widget.onUpdateTechSettings;
    if (callback == null) return;
    final extras = _globalExtras
        .where((extra) => extra.enabled)
        .take(15)
        .map(
          (extra) => TechExtraOption(
            id: extra.id,
            name: extra.name,
            additionalPriceZar: extra.priceZar,
            additionalDurationMinutes: extra.durationMinutes,
          ),
        )
        .toList();
    callback(
      preferredVenueIds: _activeCitySelectedVenueIds
          .take(TechProfile.maxPreferredVenues)
          .toList(),
      defaultExtras: extras,
      bio: _bio,
    );
  }

  Future<void> _openLocationMoveRequestDialog() async {
    final callback = widget.onSubmitLocationMoveRequest;
    if (callback == null) return;

    final submission = await showDialog<
        ({String toVenueId, String toVenueName, String city, String? reason})>(
      context: context,
      builder: (_) => _LocationMoveRequestDialog(
        initialCity: _effectiveCity,
        venueOptionsForCity: _venueOptionsForCity,
      ),
    );
    if (submission == null || !mounted) return;
    final ok = await callback(
      toVenueId: submission.toVenueId,
      toVenueName: submission.toVenueName,
      city: submission.city,
      reason: submission.reason,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Location move request submitted to Glossit Support for review.'
              : 'Could not submit location move request right now.',
        ),
      ),
    );
  }

  void _openPreferredSalonsSheet() {
    final cityVenues = _venueOptionsForCity(_effectiveCity);
    final cityName = (BrandConfig.cityDisplayNames[_effectiveCity] ?? _effectiveCity)
        .replaceAll(RegExp(r'\s*\([^)]*\)'), '');

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final selectedIds = _activeCitySelectedVenueIds;
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Preferred Salons in $cityName (Max 5)',
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Showing verified salons in $cityName. Change your Preferred City to switch regions, or request a location move below.',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final venue in cityVenues)
                      CheckboxListTile(
                        key: Key('preferred_salon_checkbox_${venue.id}'),
                        contentPadding: EdgeInsets.zero,
                        activeColor: BrandConfig.roseDark,
                        title: Text(venue.name, style: textTheme.bodyMedium),
                        value: selectedIds.contains(venue.id),
                        onChanged: (checked) {
                          setState(() {
                            _syncPreferredSalonsToCity(_effectiveCity);
                            if (checked == true) {
                              if (_preferredVenueIds.length <
                                  TechProfile.maxPreferredVenues) {
                                _preferredVenueIds.add(venue.id);
                              }
                            } else if (_preferredVenueIds.length > 1) {
                              _preferredVenueIds.remove(venue.id);
                            }
                          });
                          setSheetState(() {});
                          _emitTechSettings();
                        },
                      ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      key: const Key('profile_request_location_move_button'),
                      onPressed: () {
                        Navigator.of(sheetContext).pop();
                        if (widget.onSubmitLocationMoveRequest != null) {
                          _openLocationMoveRequestDialog();
                        } else {
                          ScaffoldMessenger.of(this.context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Location move request submitted to Glossit Support for review.',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.location_on_outlined, size: 18),
                      label: const Text('Request Location Move'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _openAddOrEditExtraDialog({
    int? editIndex,
    required VoidCallback onSaved,
  }) async {
    final existing = editIndex != null ? _globalExtras[editIndex] : null;
    final nameController = TextEditingController(text: existing?.name ?? '');
    final priceController = TextEditingController(
      text: existing != null ? '${existing.priceZar}' : '60',
    );
    final durationController = TextEditingController(
      text: existing != null ? '${existing.durationMinutes}' : '15',
    );

    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: BrandConfig.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          ),
          title: Text(existing == null ? 'Add Optional Extra' : 'Edit Extra'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              TextField(
                key: const Key('extra_name_input'),
                controller: nameController,
                decoration: const InputDecoration(
                  labelText: 'Extra Name',
                  hintText: 'e.g. Chrome Finish',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('extra_price_input'),
                controller: priceController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Price (ZAR)',
                  prefixText: 'R ',
                ),
              ),
              const SizedBox(height: 10),
              TextField(
                key: const Key('extra_duration_input'),
                controller: durationController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Duration (mins)',
                  suffixText: 'mins',
                ),
              ),
            ],
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('extra_save_button'),
              onPressed: () {
                final name = nameController.text.trim();
                final price = int.tryParse(priceController.text.trim()) ?? 0;
                final mins = int.tryParse(durationController.text.trim()) ?? 0;
                if (name.isEmpty || price < 0 || mins < 0) return;
                setState(() {
                  if (editIndex != null) {
                    _globalExtras[editIndex] = _EditableExtra(
                      id: _globalExtras[editIndex].id,
                      name: name,
                      priceZar: price,
                      durationMinutes: mins,
                      enabled: _globalExtras[editIndex].enabled,
                    );
                  } else {
                    final slug = name
                        .toLowerCase()
                        .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
                        .replaceAll(RegExp(r'^_+|_+$'), '');
                    final newId =
                        'mod_${slug.isEmpty ? DateTime.now().millisecondsSinceEpoch : slug}';
                    _globalExtras.add(
                      _EditableExtra(
                        id: newId,
                        name: name,
                        priceZar: price,
                        durationMinutes: mins,
                        enabled: true,
                      ),
                    );
                  }
                });
                _emitTechSettings();
                onSaved();
                Navigator.of(dialogContext).pop();
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
  }

  void _openGlobalExtrasSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'My Optional Extras',
                            style: textTheme.headlineSmall,
                          ),
                        ),
                        TextButton.icon(
                          key: const Key('profile_add_extra_button'),
                          onPressed: () => _openAddOrEditExtraDialog(
                            onSaved: () => setSheetState(() {}),
                          ),
                          icon: const Icon(Icons.add_rounded, size: 18),
                          label: const Text('Add Extra'),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add your own extras and set the price and duration for each. Enabled extras appear on all your bookings.',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (int i = 0; i < _globalExtras.length; i++) ...<Widget>[
                      Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        decoration: BoxDecoration(
                          color: BrandConfig.surfaceCard,
                          borderRadius:
                              BorderRadius.circular(BrandConfig.inputRadius),
                          border: Border.all(color: BrandConfig.borderWarm),
                        ),
                        child: Row(
                          children: <Widget>[
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: <Widget>[
                                  Text(
                                    _globalExtras[i].name,
                                    style: textTheme.titleSmall?.copyWith(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Text(
                                    '+R${_globalExtras[i].priceZar} • +${BrandConfig.formatDuration(_globalExtras[i].durationMinutes)}',
                                    style: textTheme.bodySmall?.copyWith(
                                      color: BrandConfig.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Edit extra',
                              icon: const Icon(Icons.edit_outlined, size: 18),
                              onPressed: () => _openAddOrEditExtraDialog(
                                editIndex: i,
                                onSaved: () => setSheetState(() {}),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Remove extra',
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 18,
                                color: BrandConfig.errorTerracotta,
                              ),
                              onPressed: () {
                                setState(() => _globalExtras.removeAt(i));
                                setSheetState(() {});
                                _emitTechSettings();
                              },
                            ),
                            Switch.adaptive(
                              key: Key('extra_switch_${_globalExtras[i].id}'),
                              activeTrackColor: BrandConfig.roseDark,
                              value: _globalExtras[i].enabled,
                              onChanged: (enabled) {
                                setState(() {
                                  _globalExtras[i] =
                                      _globalExtras[i].copyWith(enabled: enabled);
                                });
                                setSheetState(() {});
                                _emitTechSettings();
                              },
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 8),
                    ElevatedButton(
                      onPressed: () => Navigator.of(sheetContext).pop(),
                      child: const Text('Done'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _openPersonalDetailsPage() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (pageContext) => _PersonalDetailsPage(
          initialName: widget.userFullName,
          initialEmail: widget.userEmail,
          initialPhone: _phoneNumber,
          initialBio: _bio,
          showBioField: widget.activeRole == AbeAppRole.tech,
          onSave: ({
            required String fullName,
            required String email,
            required String phone,
            required String bio,
          }) {
            setState(() {
              _phoneNumber = phone;
              _bio = bio;
            });
            widget.onUpdateProfile?.call(fullName, email);
            widget.onUpdateProfileDetails?.call(
              fullName: fullName,
              email: email,
              phone: phone,
              bio: bio,
            );
            if (widget.activeRole == AbeAppRole.tech) {
              _emitTechSettings();
            }
          },
          onAccountDeleted: widget.onAccountDeleted ?? widget.onOpenAuth,
        ),
      ),
    );
  }

  void _openSavedCardsSheet() {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Payment Methods', style: textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  'Payments are processed securely via Peach Payments (Growth Plan). No card numbers are stored locally on your device.',
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.textMuted,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: BrandConfig.surfaceCard,
                    borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                    border: Border.all(color: BrandConfig.borderWarm),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(
                        Icons.lock_outline_rounded,
                        color: BrandConfig.sageSuccess,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Peach Payments Tokenised Checkout',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Card, Instant EFT, Apple Pay, Google Pay, and Capitec Pay are selected securely at checkout.',
                              style: textTheme.bodySmall?.copyWith(
                                color: BrandConfig.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  String get _salonStatusSubtitle {
    final venue = widget.salonVenue;
    if (venue == null) {
      return 'Thursday Peach EFT • 1-page Addendum';
    }
    final bankLabel = venue.bankDetailsVerified ? 'FICA/Bank Verified' : 'Bank Verification Pending';
    final addendumLabel = venue.addendumAccepted ? 'Addendum Signed' : 'Addendum Pending';
    return '$bankLabel • $addendumLabel';
  }

  void _openSalonPayoutAndAddendumSheet() {
    final venue = widget.salonVenue;
    final bool bankVerified = venue?.bankDetailsVerified ?? false;
    final bool addendumAccepted = venue?.addendumAccepted ?? false;
    final bool receptionReady = venue?.receptionCheckInReady ?? false;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Text('Payout & Addendum Status', style: textTheme.headlineSmall),
                const SizedBox(height: 8),
                Text(
                  'Empty Chair fees settle via Peach Payments Growth Plan weekly Thursday realtime-eft batches. Host salons retain 100% of direct upsells.',
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.textMuted,
                  ),
                ),
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: BrandConfig.surfaceCard,
                    borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                    border: Border.all(color: BrandConfig.borderWarm),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      _salonStatusRow(
                        textTheme,
                        label: 'Thursday Peach EFT Payouts',
                        value: bankVerified ? 'FICA & Bank Verified' : 'Pending FICA & Bank Check',
                        positive: bankVerified,
                      ),
                      const Divider(height: 18, color: BrandConfig.borderWarm),
                      _salonStatusRow(
                        textTheme,
                        label: '1-Page Partner Salon Addendum',
                        value: addendumAccepted ? 'Signed & Accepted' : 'Pending Signature',
                        positive: addendumAccepted,
                      ),
                      const Divider(height: 18, color: BrandConfig.borderWarm),
                      _salonStatusRow(
                        textTheme,
                        label: 'Reception Check-In Readiness',
                        value: receptionReady ? 'Ready' : 'Pending Confirmation',
                        positive: receptionReady,
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  key: const Key('salon_view_addendum_link'),
                  onPressed: () {
                    final navigator = Navigator.of(context);
                    Navigator.of(sheetContext).pop();
                    navigator.push<void>(
                      MaterialPageRoute<void>(
                        builder: (_) => const LegalDocumentScreen(
                          documentType: LegalDocumentType.partnerSalonAddendum,
                        ),
                      ),
                    );
                  },
                  style: TextButton.styleFrom(
                    foregroundColor: BrandConfig.roseDark,
                  ),
                  icon: const Icon(Icons.description_outlined, size: 18),
                  label: const Text('Read 1-Page Partner Salon Addendum'),
                ),
                const SizedBox(height: 8),
                OutlinedButton(
                  onPressed: () => Navigator.of(sheetContext).pop(),
                  child: const Text('Done'),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _salonStatusRow(
    TextTheme textTheme, {
    required String label,
    required String value,
    required bool positive,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          value,
          style: textTheme.labelMedium?.copyWith(
            color: positive ? BrandConfig.sageSuccess : BrandConfig.champagne,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }

  void _openCitySettingsSheet() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return StatefulBuilder(
          builder: (context, setSheetState) {
            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text('Preferred City', style: textTheme.headlineSmall),
                    const SizedBox(height: 6),
                    Text(
                      'Choose the city you usually book in. You can switch anytime when travelling.',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                    const SizedBox(height: 14),
                    SwitchListTile.adaptive(
                      contentPadding: EdgeInsets.zero,
                      activeTrackColor: BrandConfig.roseDark,
                      title: const Text('Auto-switch city using location'),
                      subtitle: const Text(
                        'Automatically update nearby artists when you travel between cities.',
                      ),
                      value: _autoDetectCity,
                      onChanged: (value) {
                        setState(() => _autoDetectCity = value);
                        setSheetState(() {});
                      },
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        for (final city in const <String>['CPT', 'JHB'])
                          ChoiceChip(
                            key: Key('profile_city_$city'),
                            label: Text(
                              (BrandConfig.cityDisplayNames[city] ?? city)
                                  .replaceAll(RegExp(r'\s*\([^)]*\)'), ''),
                            ),
                            selected: _effectiveCity == city,
                            onSelected: (_) {
                              setState(() => _syncPreferredSalonsToCity(city));
                              widget.onCityChanged(city);
                              Navigator.of(sheetContext).pop();
                            },
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final String cityLabel =
        (BrandConfig.cityDisplayNames[_effectiveCity] ?? _effectiveCity)
            .replaceAll(RegExp(r'\s*\([^)]*\)'), '');
    final int selectedSalonCount = _activeCitySelectedVenueIds.length;
    final int activeExtrasCount =
        _globalExtras.where((extra) => extra.enabled).length;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('My Profile'),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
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
                      widget.userFullName.isNotEmpty
                          ? widget.userFullName[0].toUpperCase()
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
                        Text(widget.userFullName, style: textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          widget.userEmail,
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          _phoneNumber.isNotEmpty
                              ? _phoneNumber
                              : 'Add mobile number in Personal Details',
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 20),
            Text('Account & Settings', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            Container(
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
                boxShadow: BrandConfig.softCardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: <Widget>[
                    _ProfileMenuTile(
                      key: const Key('profile_menu_details'),
                      icon: Icons.person_outline_rounded,
                      title: 'Personal Details',
                      subtitle: 'Name, email, phone, password & account',
                      onTap: _openPersonalDetailsPage,
                    ),
                    const Divider(height: 1, color: BrandConfig.borderWarm),
                    if (widget.activeRole == AbeAppRole.tech) ...<Widget>[
                      _ProfileMenuTile(
                        key: const Key('profile_menu_preferred_salons'),
                        icon: Icons.storefront_outlined,
                        title: 'Preferred Salons',
                        subtitle:
                            '$selectedSalonCount of 5 in $cityLabel • Location move',
                        onTap: _openPreferredSalonsSheet,
                      ),
                      const Divider(height: 1, color: BrandConfig.borderWarm),
                      _ProfileMenuTile(
                        key: const Key('profile_menu_global_extras'),
                        icon: Icons.tune_rounded,
                        title: 'My Optional Extras',
                        subtitle: '$activeExtrasCount active across all looks',
                        onTap: _openGlobalExtrasSheet,
                      ),
                      const Divider(height: 1, color: BrandConfig.borderWarm),
                    ] else if (widget.activeRole == AbeAppRole.salonPartner) ...<Widget>[
                      _ProfileMenuTile(
                        key: const Key('profile_menu_salon_payout_addendum'),
                        icon: Icons.account_balance_outlined,
                        title: 'Payout & Addendum Status',
                        subtitle: _salonStatusSubtitle,
                        onTap: _openSalonPayoutAndAddendumSheet,
                      ),
                      const Divider(height: 1, color: BrandConfig.borderWarm),
                    ] else if (widget.activeRole == AbeAppRole.client) ...<Widget>[
                      _ProfileMenuTile(
                        key: const Key('profile_menu_cards'),
                        icon: Icons.credit_card_outlined,
                        title: 'Saved Cards',
                        subtitle: 'Peach Payments tokenised checkout',
                        onTap: _openSavedCardsSheet,
                      ),
                      const Divider(height: 1, color: BrandConfig.borderWarm),
                    ],
                    _ProfileMenuTile(
                      key: const Key('profile_menu_city'),
                      icon: Icons.location_city_outlined,
                      title: 'Preferred City',
                      subtitle: cityLabel,
                      onTap: _openCitySettingsSheet,
                    ),
                    const Divider(height: 1, color: BrandConfig.borderWarm),
                    SwitchListTile.adaptive(
                      key: const Key('profile_notifications_switch'),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 4,
                      ),
                      activeTrackColor: BrandConfig.roseDark,
                      secondary: const Icon(
                        Icons.notifications_none_rounded,
                        color: BrandConfig.roseDark,
                      ),
                      title: Text(
                        'Booking Reminders',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Session PIN and appointment alerts',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                        ),
                      ),
                      value: _bookingRemindersEnabled,
                      onChanged: (value) {
                        setState(() => _bookingRemindersEnabled = value);
                        widget.onBookingRemindersChanged?.call(value);
                      },
                    ),
                    const Divider(height: 1, color: BrandConfig.borderWarm),
                    _ProfileMenuTile(
                      key: const Key('profile_menu_privacy_policy'),
                      icon: Icons.privacy_tip_outlined,
                      title: 'Privacy Policy (POPIA)',
                      subtitle: 'How we protect your personal information',
                      onTap: () {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const LegalDocumentScreen(
                              documentType: LegalDocumentType.privacyPolicy,
                            ),
                          ),
                        );
                      },
                    ),
                    const Divider(height: 1, color: BrandConfig.borderWarm),
                    _ProfileMenuTile(
                      key: const Key('profile_menu_terms_of_service'),
                      icon: Icons.description_outlined,
                      title: 'Terms of Service',
                      subtitle: 'Bookings, venues, wallet & cancellations',
                      onTap: () {
                        Navigator.of(context).push<void>(
                          MaterialPageRoute<void>(
                            builder: (_) => const LegalDocumentScreen(
                              documentType: LegalDocumentType.termsOfService,
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
              key: const Key('profile_open_auth_button'),
              onPressed: widget.onOpenAuth,
              icon: const Icon(Icons.logout_rounded, size: 18),
              label: const Text('Sign Out / Switch Account'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Temporary testing tab to switch between Client, Nail Tech, Partner Salon,
/// and Admin views. Remove before production launch.
class DevRoleSwitcherScreen extends StatelessWidget {
  const DevRoleSwitcherScreen({
    super.key,
    required this.activeRole,
    required this.previewMode,
    required this.onRoleSelected,
    this.useDemoFallback = true,
    this.onDemoFallbackChanged,
  });

  final AbeAppRole activeRole;
  final bool previewMode;
  final ValueChanged<AbeAppRole> onRoleSelected;
  final bool useDemoFallback;
  final ValueChanged<bool>? onDemoFallbackChanged;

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
        title: const Text('Switch View (Testing)'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            Container(
              key: const Key('dev_role_switcher_banner'),
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: BrandConfig.champagneSoft,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.champagne),
              ),
              child: Row(
                children: <Widget>[
                  const Icon(
                    Icons.science_outlined,
                    color: BrandConfig.espresso,
                    size: 18,
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Temporary testing tab to preview each role. This tab will be removed before launch.',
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
            for (final role in visibleRoles) ...<Widget>[
              _RoleCard(
                role: role,
                isSelected: activeRole == role,
                onTap: () => onRoleSelected(role),
              ),
              const SizedBox(height: 10),
            ],
            if (onDemoFallbackChanged != null) ...<Widget>[
              const SizedBox(height: 6),
              Container(
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                clipBehavior: Clip.antiAlias,
                child: Material(
                  type: MaterialType.transparency,
                  child: SwitchListTile(
                    key: const Key('dev_demo_fallback_switch'),
                    activeThumbColor: BrandConfig.roseDark,
                    title: Text(
                      'Demo Seed Fallback',
                      style: textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    subtitle: Text(
                      useDemoFallback
                          ? 'Shows demo looks, studios, and bookings when Firestore is empty.'
                          : 'Live Firestore only (hides demo seed data).',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                    value: useDemoFallback,
                    onChanged: onDemoFallbackChanged,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _ProfileMenuTile extends StatelessWidget {
  const _ProfileMenuTile({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  final IconData icon;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: BrandConfig.roseDark),
      title: Text(
        title,
        style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
      ),
      subtitle: Text(
        subtitle,
        style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
      ),
      trailing: const Icon(
        Icons.chevron_right_rounded,
        color: BrandConfig.textMuted,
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

class _EditableExtra {
  const _EditableExtra({
    required this.id,
    required this.name,
    required this.priceZar,
    required this.durationMinutes,
    required this.enabled,
  });

  final String id;
  final String name;
  final int priceZar;
  final int durationMinutes;
  final bool enabled;

  _EditableExtra copyWith({
    String? id,
    String? name,
    int? priceZar,
    int? durationMinutes,
    bool? enabled,
  }) {
    return _EditableExtra(
      id: id ?? this.id,
      name: name ?? this.name,
      priceZar: priceZar ?? this.priceZar,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      enabled: enabled ?? this.enabled,
    );
  }
}

class _PersonalDetailsPage extends StatefulWidget {
  const _PersonalDetailsPage({
    required this.initialName,
    required this.initialEmail,
    required this.initialPhone,
    required this.initialBio,
    required this.showBioField,
    required this.onSave,
    required this.onAccountDeleted,
  });

  final String initialName;
  final String initialEmail;
  final String initialPhone;
  final String initialBio;
  final bool showBioField;
  final void Function({
    required String fullName,
    required String email,
    required String phone,
    required String bio,
  }) onSave;
  final VoidCallback onAccountDeleted;

  @override
  State<_PersonalDetailsPage> createState() => _PersonalDetailsPageState();
}

class _PersonalDetailsPageState extends State<_PersonalDetailsPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _emailController;
  late final TextEditingController _phoneController;
  late final TextEditingController _bioController;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialName);
    _emailController = TextEditingController(text: widget.initialEmail);
    _phoneController = TextEditingController(text: widget.initialPhone);
    _bioController = TextEditingController(text: widget.initialBio);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _bioController.dispose();
    super.dispose();
  }

  void _handleSave() {
    final fullName = _nameController.text.trim();
    final email = _emailController.text.trim();
    final phone = _phoneController.text.trim();
    final bio = _bioController.text.trim();
    if (fullName.isEmpty || email.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter your full name and email address.'),
        ),
      );
      return;
    }
    widget.onSave(
      fullName: fullName,
      email: email,
      phone: phone,
      bio: bio,
    );
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Personal details updated.')),
    );
  }

  Future<void> _handlePasswordReset() async {
    final email = _emailController.text.trim();
    final err = await FirebaseBackendService.instance.sendPasswordResetEmail(
      email,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          err ?? 'Password reset link sent to $email.',
        ),
      ),
    );
  }

  Future<String?> _promptPasswordForReauth() {
    return showDialog<String>(
      context: context,
      builder: (_) => const _PasswordReauthDialog(),
    );
  }

  Future<void> _confirmDeleteAccount() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: BrandConfig.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          ),
          title: const Text('Delete Account?'),
          content: Text(
            'This will permanently delete your ${BrandConfig.appName} profile and login details. This action cannot be undone.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Cancel'),
            ),
            ElevatedButton(
              key: const Key('confirm_delete_account_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Delete Permanently'),
            ),
          ],
        );
      },
    );

    if (confirmed != true || !mounted) return;

    var result = await FirebaseBackendService.instance.deleteCurrentAccount();
    if (!mounted) return;

    if (result.requiresRecentLogin) {
      final password = await _promptPasswordForReauth();
      if (password == null || password.isEmpty || !mounted) return;
      result = await FirebaseBackendService.instance.deleteCurrentAccount(
        passwordForReauth: password,
      );
      if (!mounted) return;
    }

    if (result.success) {
      Navigator.of(context).pop();
      widget.onAccountDeleted();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Your account has been permanently deleted.'),
        ),
      );
    } else {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            result.errorMessage ?? 'Could not delete your account right now.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        title: const Text('Personal Details'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
                boxShadow: BrandConfig.softCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('Basic Information', style: textTheme.titleMedium),
                  const SizedBox(height: 14),
                  TextField(
                    key: const Key('profile_edit_name_input'),
                    controller: _nameController,
                    decoration: const InputDecoration(labelText: 'Full Name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('profile_edit_email_input'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email Address'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('profile_edit_phone_input'),
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Phone Number',
                      hintText: 'e.g. +27 82 000 0000',
                    ),
                  ),
                  if (widget.showBioField) ...<Widget>[
                    const SizedBox(height: 12),
                    TextField(
                      key: const Key('profile_edit_bio_input'),
                      controller: _bioController,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Short Bio',
                        hintText: 'Tell clients about your style and specialties',
                      ),
                    ),
                  ],
                  const SizedBox(height: 18),
                  ElevatedButton(
                    key: const Key('profile_save_details_button'),
                    onPressed: _handleSave,
                    child: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Container(
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
                boxShadow: BrandConfig.softCardShadow,
              ),
              clipBehavior: Clip.antiAlias,
              child: Material(
                type: MaterialType.transparency,
                child: Column(
                  children: <Widget>[
                    ListTile(
                      key: const Key('profile_change_password_tile'),
                      leading: const Icon(
                        Icons.lock_reset_rounded,
                        color: BrandConfig.roseDark,
                      ),
                      title: Text(
                        'Change Password',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Send a password reset link to your email',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: BrandConfig.textMuted,
                      ),
                      onTap: _handlePasswordReset,
                    ),
                    const Divider(height: 1, color: BrandConfig.borderWarm),
                    ListTile(
                      key: const Key('profile_delete_account_tile'),
                      leading: const Icon(
                        Icons.delete_outline_rounded,
                        color: BrandConfig.errorTerracotta,
                      ),
                      title: Text(
                        'Delete Account',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                          color: BrandConfig.errorTerracotta,
                        ),
                      ),
                      subtitle: Text(
                        'Permanently close your Glossit account',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: BrandConfig.textMuted,
                      ),
                      onTap: _confirmDeleteAccount,
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _LocationMoveRequestDialog extends StatefulWidget {
  const _LocationMoveRequestDialog({
    required this.initialCity,
    required this.venueOptionsForCity,
  });

  final String initialCity;
  final List<({String id, String name})> Function(String cityCode)
      venueOptionsForCity;

  @override
  State<_LocationMoveRequestDialog> createState() =>
      _LocationMoveRequestDialogState();
}

class _LocationMoveRequestDialogState
    extends State<_LocationMoveRequestDialog> {
  late final TextEditingController _reasonController;
  late String _selectedCity;
  late List<({String id, String name})> _options;
  late String _selectedVenueId;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _reasonController = TextEditingController();
    _selectedCity = widget.initialCity;
    _options = widget.venueOptionsForCity(_selectedCity);
    _selectedVenueId = _options.first.id;
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: BrandConfig.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
      ),
      title: const Text('Request Location Move'),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            const Text(
              'Choose the verified commercial studio or partner salon you want to move to.',
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final city in const <String>['CPT', 'JHB'])
                  ChoiceChip(
                    label: Text(city),
                    selected: _selectedCity == city,
                    onSelected: (_) {
                      setState(() {
                        _selectedCity = city;
                        _options = widget.venueOptionsForCity(city);
                        _selectedVenueId = _options.first.id;
                      });
                    },
                  ),
              ],
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              key: const Key('location_move_venue_dropdown'),
              initialValue: _selectedVenueId,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Target Commercial Venue',
              ),
              items: <DropdownMenuItem<String>>[
                for (final v in _options)
                  DropdownMenuItem<String>(
                    value: v.id,
                    child: Text(
                      v.name,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
              onChanged: (value) {
                if (value != null) {
                  setState(() => _selectedVenueId = value);
                }
              },
            ),
            const SizedBox(height: 12),
            TextField(
              key: const Key('location_move_reason_input'),
              controller: _reasonController,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Reason (optional)',
                hintText: 'Moving closer to existing studio clientele',
              ),
            ),
            if (_inlineError != null) ...<Widget>[
              const SizedBox(height: 10),
              Text(
                _inlineError!,
                style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: BrandConfig.errorTerracotta,
                      fontWeight: FontWeight.w700,
                    ),
              ),
            ],
          ],
        ),
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          key: const Key('submit_location_move_dialog_button'),
          onPressed: () {
            final reason = _reasonController.text.trim();
            final lowerReason = reason.toLowerCase();
            const forbidden = <String>[
              'house call',
              'housecall',
              'home visit',
              'residential',
              'private home',
              'mobile tech',
            ];
            if (forbidden.any(lowerReason.contains)) {
              setState(() {
                _inlineError =
                    'Strict Venue-Only Policy: only commercial studios and partner salons are permitted.';
              });
              return;
            }
            final chosen = _options.firstWhere(
              (o) => o.id == _selectedVenueId,
              orElse: () => _options.first,
            );
            Navigator.of(context).pop((
              toVenueId: chosen.id,
              toVenueName: chosen.name,
              city: _selectedCity,
              reason: reason.isEmpty ? null : reason,
            ));
          },
          child: const Text('Submit Request'),
        ),
      ],
    );
  }
}

class _PasswordReauthDialog extends StatefulWidget {
  const _PasswordReauthDialog();

  @override
  State<_PasswordReauthDialog> createState() => _PasswordReauthDialogState();
}

class _PasswordReauthDialogState extends State<_PasswordReauthDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      backgroundColor: BrandConfig.surfaceCard,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
      ),
      title: const Text('Confirm Your Password'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'For your security, please re-enter your password to permanently delete your account.',
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('delete_account_reauth_password_input'),
            controller: _controller,
            obscureText: true,
            decoration: const InputDecoration(
              labelText: 'Password',
            ),
          ),
        ],
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text('Cancel'),
        ),
        ElevatedButton(
          onPressed: () =>
              Navigator.of(context).pop(_controller.text.trim()),
          child: const Text('Confirm & Delete'),
        ),
      ],
    );
  }
}
