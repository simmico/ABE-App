import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../domain/services/salon_partner_portal_service.dart';

/// Salon Partner "Empty Chair" Portal for independent commercial salons in CPT & JHB.
class SalonPartnerPortalScreen extends StatefulWidget {
  const SalonPartnerPortalScreen({
    super.key,
    required this.portalService,
    this.initialCity = 'ALL',
    this.onBack,
  });

  final SalonPartnerPortalService portalService;
  final String initialCity;
  final VoidCallback? onBack;

  @override
  State<SalonPartnerPortalScreen> createState() =>
      _SalonPartnerPortalScreenState();
}

class _SalonChairEntry {
  _SalonChairEntry({
    required this.id,
    required this.chairLabel,
    required this.timeLabel,
    required this.statusLabel,
    required this.isBlocked,
    this.isAbeBooking = false,
  });

  final String id;
  final String chairLabel;
  final String timeLabel;
  String statusLabel;
  bool isBlocked;
  final bool isAbeBooking;
}

class _SalonPartnerPortalScreenState extends State<SalonPartnerPortalScreen> {
  late String _cityFilter;
  final TextEditingController _salonNameController = TextEditingController();
  final TextEditingController _addressController = TextEditingController(
    text: '88 Main Road, Sea Point, Cape Town',
  );
  final TextEditingController _windowController =
      TextEditingController(text: 'Tue & Wed • 09:00 to 14:00');
  final TextEditingController _feeController =
      TextEditingController(text: '70');
  final TextEditingController _houseNoteController = TextEditingController(
    text: 'Check in at reception; free parking behind the building.',
  );

  String _publishCity = 'CPT';
  String _minimumTechTier = 'All Verified (Rising+)';
  final Set<String> _restrictedTechs = <String>{};
  final List<String> _staffLogins = <String>[
    'Salon Owner (owner@blushnailbar.co.za) • Full Access & Payouts',
    'Reception Desk (desk@blushnailbar.co.za) • Calendar & Walk-Ins Only',
  ];
  final List<_SalonChairEntry> _chairDiary = <_SalonChairEntry>[
    _SalonChairEntry(
      id: 'chair_1',
      chairLabel: 'Chair 1',
      timeLabel: 'Today 10:00',
      statusLabel: 'Private Walk-In (Michelle)',
      isBlocked: true,
    ),
    _SalonChairEntry(
      id: 'chair_2',
      chairLabel: 'Chair 2',
      timeLabel: 'Today 11:00',
      statusLabel: 'ABE Booking • Nadia Jacobs (R70 flat fee)',
      isBlocked: true,
      isAbeBooking: true,
    ),
    _SalonChairEntry(
      id: 'chair_3',
      chairLabel: 'Chair 3',
      timeLabel: 'Today 12:30',
      statusLabel: 'Open for ABE Techs (R70 flat fee)',
      isBlocked: false,
    ),
  ];

  String? _statusMessage;
  bool _isError = false;

  @override
  void initState() {
    super.initState();
    _cityFilter = widget.initialCity.toUpperCase();
    if (_cityFilter == 'JHB') _publishCity = 'JHB';
  }

  @override
  void dispose() {
    _salonNameController.dispose();
    _addressController.dispose();
    _windowController.dispose();
    _feeController.dispose();
    _houseNoteController.dispose();
    super.dispose();
  }

  Future<void> _showAddWalkInDialog() async {
    final clientController = TextEditingController();
    final timeController = TextEditingController(text: 'Today 14:00');
    String selectedChair = 'Chair 3';

    final added = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: BrandConfig.surfaceCard,
              title: const Text('Log Walk-In / Private Client'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  const Text(
                    'Free private diary. Logging a walk-in locks this chair immediately so ABE cannot double-book it.',
                    style: TextStyle(fontSize: 12, color: BrandConfig.textMuted),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('salon_walkin_client_input'),
                    controller: clientController,
                    decoration: const InputDecoration(
                      labelText: 'Client Name',
                      hintText: 'e.g. Sarah M.',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: timeController,
                    decoration: const InputDecoration(
                      labelText: 'Time Slot',
                    ),
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 6,
                    children: <String>['Chair 1', 'Chair 2', 'Chair 3']
                        .map(
                          (chair) => ChoiceChip(
                            label: Text(chair),
                            selected: selectedChair == chair,
                            onSelected: (_) =>
                                setDialogState(() => selectedChair = chair),
                          ),
                        )
                        .toList(),
                  ),
                ],
              ),
              actions: <Widget>[
                TextButton(
                  onPressed: () => Navigator.of(dialogContext).pop(false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  key: const Key('salon_walkin_save_button'),
                  onPressed: () => Navigator.of(dialogContext).pop(true),
                  child: const Text('Lock Chair'),
                ),
              ],
            );
          },
        );
      },
    );

    if (added == true && mounted) {
      final cleanClient = InputSanitiser.sanitiseText(
        clientController.text,
        maxLength: 60,
      );
      setState(() {
        _chairDiary.insert(
          0,
          _SalonChairEntry(
            id: 'walkin_${DateTime.now().millisecondsSinceEpoch}',
            chairLabel: selectedChair,
            timeLabel: timeController.text.trim().isEmpty
                ? 'Today 14:00'
                : timeController.text.trim(),
            statusLabel:
                'Private Walk-In (${cleanClient.isEmpty ? 'Walk-In Guest' : cleanClient})',
            isBlocked: true,
          ),
        );
        _isError = false;
        _statusMessage =
            '$selectedChair locked for private walk-in. Synced across all staff logins.';
      });
    }

    clientController.dispose();
    timeController.dispose();
  }

  Future<void> _showInviteStaffDialog() async {
    final emailController = TextEditingController();
    final invited = await showDialog<String>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: BrandConfig.surfaceCard,
          title: const Text('Invite Staff Calendar Login'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              const Text(
                'Staff log in with their own account to view and manage the live chair diary without seeing salon payouts or bank details.',
                style: TextStyle(fontSize: 12, color: BrandConfig.textMuted),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: emailController,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                  labelText: 'Staff Email',
                  hintText: 'reception@yoursalon.co.za',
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
              onPressed: () {
                final clean = InputSanitiser.sanitiseText(
                  emailController.text,
                  maxLength: 120,
                );
                if (clean.contains('@')) {
                  Navigator.of(dialogContext).pop(clean);
                }
              },
              child: const Text('Send Invite'),
            ),
          ],
        );
      },
    );

    emailController.dispose();

    if (invited != null && mounted) {
      setState(() {
        _staffLogins.add('$invited • Calendar & Walk-Ins Only');
        _isError = false;
        _statusMessage =
            'Invited $invited to your synced salon chair calendar.';
      });
    }
  }

  void _handlePublishChair() {
    final name = InputSanitiser.sanitiseText(
      _salonNameController.text,
      maxLength: 120,
    );
    final address = InputSanitiser.sanitiseText(
      _addressController.text,
      maxLength: 200,
    );
    final fee = int.tryParse(_feeController.text.trim()) ?? 0;
    if (name.isEmpty || address.isEmpty || fee <= 0) {
      setState(() {
        _isError = true;
        _statusMessage =
            'Enter a commercial salon name, street address, and positive chair fee.';
      });
      return;
    }

    final city = _publishCity == 'JHB' ? 'JHB' : 'CPT';
    final seq = DateTime.now().millisecondsSinceEpoch;
    try {
      widget.portalService.publishEmptyChairSlot(
        slotId: 'chair_${city.toLowerCase()}_$seq',
        venueId: 'venue_${city.toLowerCase()}_$seq',
        venueName: name,
        city: city,
        suburb: city == 'CPT' ? 'Sea Point' : 'Rosebank',
        address: address,
        chairFeeZar: fee,
        windowLabel: _windowController.text.trim(),
      );
      _salonNameController.clear();
      setState(() {
        _isError = false;
        _statusMessage = 'Published Empty Chair slot for $name ($city).';
      });
    } catch (e) {
      setState(() {
        _isError = true;
        _statusMessage =
            'Only verified commercial salon addresses are accepted.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final slots = widget.portalService.getSlotsForCity(_cityFilter);

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                key: const Key('salon_portal_back_button'),
                tooltip: 'Back',
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Salon Diary & Empty Chairs'),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            _buildFreeSyncedChairDiaryCard(textTheme),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                border: Border.all(color: BrandConfig.champagne),
                boxShadow: BrandConfig.softCardShadow,
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Guaranteed Chair Revenue',
                          style: textTheme.bodySmall,
                        ),
                        const SizedBox(height: 4),
                        Text(
                          'R${widget.portalService.totalGuaranteedChairRevenueZar}',
                          key: const Key('salon_guaranteed_revenue_value'),
                          style: textTheme.displaySmall?.copyWith(
                            fontFamily: BrandConfig.bodyFontFamily,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 5,
                    ),
                    decoration: BoxDecoration(
                      color: BrandConfig.sageSoft,
                      borderRadius:
                          BorderRadius.circular(BrandConfig.pillRadius),
                    ),
                    child: Text(
                      'Verified Commercial Venues',
                      style: textTheme.labelMedium?.copyWith(
                        color: BrandConfig.espresso,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final city in const <String>['ALL', 'CPT', 'JHB'])
                  ChoiceChip(
                    key: Key('salon_city_filter_$city'),
                    label: Text(city),
                    selected: _cityFilter == city,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() => _cityFilter = city),
                  ),
              ],
            ),
            if (_statusMessage != null) ...<Widget>[
              const SizedBox(height: 12),
              Semantics(
                liveRegion: true,
                child: Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: _isError
                        ? BrandConfig.errorSoft
                        : BrandConfig.sageSoft,
                    borderRadius:
                        BorderRadius.circular(BrandConfig.inputRadius),
                    border: Border.all(
                      color: _isError
                          ? BrandConfig.errorTerracotta
                          : BrandConfig.sageSuccess,
                    ),
                  ),
                  child: Text(
                    _statusMessage!,
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.espresso,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
            ],
            const SizedBox(height: 16),
            Text('List an Off-Peak Empty Chair', style: textTheme.headlineMedium),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              children: <Widget>[
                for (final city in const <String>['CPT', 'JHB'])
                  ChoiceChip(
                    key: Key('salon_publish_city_$city'),
                    label: Text('$city Salon'),
                    selected: _publishCity == city,
                    materialTapTargetSize: MaterialTapTargetSize.padded,
                    onSelected: (_) => setState(() => _publishCity = city),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('salon_name_input'),
              controller: _salonNameController,
              decoration: const InputDecoration(
                labelText: 'Commercial Salon Name',
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              key: const Key('salon_address_input'),
              controller: _addressController,
              decoration: const InputDecoration(
                labelText: 'Commercial Street Address (CPT / JHB)',
              ),
            ),
            const SizedBox(height: 10),
            LayoutBuilder(
              builder: (context, constraints) {
                final windowField = TextField(
                  controller: _windowController,
                  decoration: const InputDecoration(
                    labelText: 'Quiet Window',
                  ),
                );
                final feeField = TextField(
                  controller: _feeController,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Chair Fee (ZAR)',
                  ),
                );
                if (constraints.maxWidth < 420) {
                  return Column(
                    children: <Widget>[
                      windowField,
                      const SizedBox(height: 10),
                      feeField,
                    ],
                  );
                }
                return Row(
                  children: <Widget>[
                    Expanded(flex: 2, child: windowField),
                    const SizedBox(width: 8),
                    Expanded(child: feeField),
                  ],
                );
              },
            ),
            const SizedBox(height: 10),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                key: const Key('salon_publish_chair_button'),
                onPressed: _handlePublishChair,
                child: Text('Publish Empty Chair Slot ($_publishCity)'),
              ),
            ),
            const SizedBox(height: 18),
            Text('Active Partner Chair Slots', style: textTheme.headlineMedium),
            const SizedBox(height: 10),
            if (slots.isEmpty)
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Text(
                  'No partner chair slots listed for this city yet.',
                  style: textTheme.bodyMedium,
                ),
              ),
            for (final slot in slots)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${slot.venueName} (${slot.city})',
                            style: textTheme.titleSmall,
                          ),
                          Text(
                            '${slot.windowLabel} • R${slot.chairFeeZar} chair fee • '
                            '${widget.portalService.bookingsCountForSlot(slot.slotId)} bookings',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    Semantics(
                      label: 'Availability for ${slot.venueName}',
                      toggled: slot.isAvailable,
                      child: Switch(
                        key: Key('salon_slot_switch_${slot.slotId}'),
                        value: slot.isAvailable,
                        onChanged: (next) {
                          widget.portalService.toggleSlotAvailability(
                            slot.slotId,
                            isAvailable: next,
                          );
                          setState(() {});
                        },
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 18),
            _buildHouseRulesAndStaffCard(textTheme),
          ],
        ),
      ),
    );
  }

  Widget _buildFreeSyncedChairDiaryCard(TextTheme textTheme) {
    return Container(
      key: const Key('salon_live_chair_diary_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'Free Live Chair Diary',
                      style: textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Log your own walk-ins for free or tap Block Chair to prevent double-bookings.',
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              OutlinedButton.icon(
                key: const Key('salon_add_walkin_button'),
                onPressed: _showAddWalkInDialog,
                icon: const Icon(Icons.add_rounded, size: 16),
                label: const Text('Walk-In'),
              ),
            ],
          ),
          const SizedBox(height: 12),
          for (final entry in _chairDiary)
            Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              decoration: BoxDecoration(
                color: entry.isBlocked
                    ? BrandConfig.bgCream
                    : BrandConfig.sageSoft,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Row(
                children: <Widget>[
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '${entry.chairLabel} • ${entry.timeLabel}',
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          entry.statusLabel,
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (!entry.isAbeBooking)
                    TextButton(
                      key: Key('salon_block_toggle_${entry.id}'),
                      onPressed: () {
                        setState(() {
                          entry.isBlocked = !entry.isBlocked;
                          entry.statusLabel = entry.isBlocked
                              ? 'Blocked by Salon (Hidden from ABE)'
                              : 'Open for ABE Techs (R70 flat fee)';
                        });
                      },
                      child: Text(
                        entry.isBlocked ? 'Open Chair' : 'Block Chair',
                      ),
                    ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHouseRulesAndStaffCard(TextTheme textTheme) {
    const recentExternalTechs = <String>[
      'Nadia Jacobs (Certified Pro)',
      'Amina Abrahams (Verified Tech)',
    ];

    return Container(
      key: const Key('salon_house_rules_card'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text('House Rules & Synced Staff Logins', style: textTheme.titleLarge),
          const SizedBox(height: 8),
          Text(
            'Minimum ABE Tech Tier Allowed',
            style: textTheme.labelLarge,
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <String>[
              'All Verified (Rising+)',
              'Verified & Certified Pro Only',
            ].map((tier) {
              return ChoiceChip(
                label: Text(tier),
                selected: _minimumTechTier == tier,
                onSelected: (_) => setState(() => _minimumTechTier = tier),
              );
            }).toList(),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _houseNoteController,
            decoration: const InputDecoration(
              labelText: 'Salon House Note (Shown to Visiting Techs)',
              hintText: 'Parking, reception check-in, Wi-Fi note...',
            ),
          ),
          const Divider(height: 24, color: BrandConfig.borderWarm),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: <Widget>[
              Text('Synced Staff Accounts', style: textTheme.labelLarge),
              TextButton.icon(
                key: const Key('salon_invite_staff_button'),
                onPressed: _showInviteStaffDialog,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 16),
                label: const Text('Invite Staff'),
              ),
            ],
          ),
          for (final staff in _staffLogins)
            Padding(
              padding: const EdgeInsets.only(bottom: 4),
              child: Text(
                '• $staff',
                style: textTheme.bodySmall?.copyWith(color: BrandConfig.espresso),
              ),
            ),
          const Divider(height: 24, color: BrandConfig.borderWarm),
          Text('Visiting Tech Access (1-Tap Restrict)', style: textTheme.labelLarge),
          const SizedBox(height: 6),
          for (final tech in recentExternalTechs)
            Row(
              children: <Widget>[
                Expanded(
                  child: Text(
                    tech,
                    style: textTheme.bodySmall?.copyWith(
                      color: _restrictedTechs.contains(tech)
                          ? BrandConfig.errorTerracotta
                          : BrandConfig.espresso,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  onPressed: () {
                    setState(() {
                      if (_restrictedTechs.contains(tech)) {
                        _restrictedTechs.remove(tech);
                      } else {
                        _restrictedTechs.add(tech);
                      }
                    });
                  },
                  child: Text(
                    _restrictedTechs.contains(tech) ? 'Allow Again' : 'Restrict',
                  ),
                ),
              ],
            ),
        ],
      ),
    );
  }
}
