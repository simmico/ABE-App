import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../domain/services/salon_partner_portal_service.dart';

/// Daily operating hours for a Partner Salon.
class SalonDayHours {
  const SalonDayHours({
    required this.dayLabel,
    required this.isOpen,
    required this.openTime,
    required this.closeTime,
  });

  final String dayLabel;
  final bool isOpen;
  final String openTime;
  final String closeTime;

  SalonDayHours copyWith({
    bool? isOpen,
    String? openTime,
    String? closeTime,
  }) {
    return SalonDayHours(
      dayLabel: dayLabel,
      isOpen: isOpen ?? this.isOpen,
      openTime: openTime ?? this.openTime,
      closeTime: closeTime ?? this.closeTime,
    );
  }
}

/// Shared state model for a Partner Salon's details, operating hours,
/// chair capacity, settings, and bookings.
class SalonWorkspaceState {
  SalonWorkspaceState({
    this.salonName = 'Cavendish Lane Nail Bar',
    this.city = 'CPT',
    this.address = '14 Cavendish Street, Claremont, Cape Town',
    this.phone = '+27 21 555 0192',
    this.email = 'owner@cavendishnails.co.za',
    this.totalChairs = 4,
    this.abeAllocatedChairs = 2,
    this.flatChairFeeZar = 70,
    this.houseNote = 'Check in at reception; free parking behind the building.',
    this.minimumTier = 'All Verified (Rising+)',
    List<SalonDayHours>? operatingHours,
    List<SalonCalendarBooking>? initialBookings,
  })  : operatingHours = operatingHours ?? _defaultHours(),
        bookings = initialBookings ?? _seedBookings();

  String salonName;
  String city;
  String address;
  String phone;
  String email;
  int totalChairs;
  int abeAllocatedChairs;
  int flatChairFeeZar;
  String houseNote;
  String minimumTier;
  List<SalonDayHours> operatingHours;
  final List<SalonCalendarBooking> bookings;
  final List<String> staffLogins = <String>[
    'Salon Owner (owner@cavendishnails.co.za) • Full Access',
    'Reception Desk (desk@cavendishnails.co.za) • Calendar & Walk-Ins',
  ];
  final Set<String> restrictedArtists = <String>{};

  static List<SalonDayHours> _defaultHours() {
    return const <SalonDayHours>[
      SalonDayHours(dayLabel: 'Monday', isOpen: true, openTime: '08:30', closeTime: '17:30'),
      SalonDayHours(dayLabel: 'Tuesday', isOpen: true, openTime: '08:30', closeTime: '17:30'),
      SalonDayHours(dayLabel: 'Wednesday', isOpen: true, openTime: '08:30', closeTime: '17:30'),
      SalonDayHours(dayLabel: 'Thursday', isOpen: true, openTime: '08:30', closeTime: '18:00'),
      SalonDayHours(dayLabel: 'Friday', isOpen: true, openTime: '08:30', closeTime: '18:00'),
      SalonDayHours(dayLabel: 'Saturday', isOpen: true, openTime: '09:00', closeTime: '16:00'),
      SalonDayHours(dayLabel: 'Sunday', isOpen: false, openTime: '09:00', closeTime: '14:00'),
    ];
  }

  String get hoursSummary {
    final openDays = operatingHours.where((d) => d.isOpen).length;
    if (openDays == 0) return 'Closed all week';
    final first = operatingHours.firstWhere((d) => d.isOpen);
    return '$openDays days/week • ${first.openTime} - ${first.closeTime}';
  }

  static String dateKey(DateTime date) {
    final m = date.month.toString().padLeft(2, '0');
    final d = date.day.toString().padLeft(2, '0');
    return '${date.year}-$m-$d';
  }

  static List<SalonCalendarBooking> _seedBookings() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final todayKey = dateKey(today);
    return <SalonCalendarBooking>[
      SalonCalendarBooking(
        id: 'sb_01',
        dateKey: todayKey,
        chairNumber: 1,
        startMinutes: 10 * 60,
        durationMinutes: 90,
        clientName: 'Zara Naidoo',
        artistName: 'Nadia Jacobs',
        isAbeBooking: true,
        chairFeeZar: 70,
      ),
      SalonCalendarBooking(
        id: 'sb_02',
        dateKey: todayKey,
        chairNumber: 2,
        startMinutes: 11 * 60,
        durationMinutes: 60,
        clientName: 'Michelle V.',
        artistName: 'In-House Staff',
        isAbeBooking: false,
        chairFeeZar: 0,
      ),
    ];
  }
}

/// A single appointment (either ABE booking or Salon Walk-In) on a salon chair.
class SalonCalendarBooking {
  const SalonCalendarBooking({
    required this.id,
    required this.dateKey,
    required this.chairNumber,
    required this.startMinutes,
    required this.durationMinutes,
    required this.clientName,
    required this.artistName,
    required this.isAbeBooking,
    required this.chairFeeZar,
  });

  final String id;
  final String dateKey;
  final int chairNumber;
  final int startMinutes;
  final int durationMinutes;
  final String clientName;
  final String artistName;
  final bool isAbeBooking;
  final int chairFeeZar;

  int get endMinutes => startMinutes + durationMinutes;

  bool overlaps(int otherStart, int otherEnd) {
    return startMinutes < otherEnd && otherStart < endMinutes;
  }

  static String formatMinutes(int totalMinutes) {
    final h = (totalMinutes ~/ 60).toString().padLeft(2, '0');
    final m = (totalMinutes % 60).toString().padLeft(2, '0');
    return '$h:$m';
  }

  String get timeRangeLabel =>
      '${formatMinutes(startMinutes)} - ${formatMinutes(endMinutes)}';
}

/// Integrated Partner Salon Calendar (Tab 1).
///
/// Shows a scrollable 30-day strip + full date picker (jump weeks/months ahead),
/// chair-by-chair availability synced with ABE artist bookings, and smart
/// walk-in booking for either In-House Staff or a free ABE artist.
class SalonPartnerPortalScreen extends StatefulWidget {
  const SalonPartnerPortalScreen({
    super.key,
    required this.portalService,
    this.workspace,
    this.initialCity = 'CPT',
    this.onBack,
    this.appBarActions,
  });

  final SalonPartnerPortalService portalService;
  final SalonWorkspaceState? workspace;
  final String initialCity;
  final VoidCallback? onBack;
  final List<Widget>? appBarActions;

  @override
  State<SalonPartnerPortalScreen> createState() =>
      _SalonPartnerPortalScreenState();
}

class _SalonPartnerPortalScreenState extends State<SalonPartnerPortalScreen> {
  late final SalonWorkspaceState _workspace;
  late DateTime _selectedDate;
  late DateTime _stripStartDate;

  @override
  void initState() {
    super.initState();
    _workspace = widget.workspace ?? SalonWorkspaceState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _stripStartDate = _selectedDate;
  }

  static String _shortWeekday(int weekday) {
    const names = <int, String>{
      DateTime.monday: 'Mon',
      DateTime.tuesday: 'Tue',
      DateTime.wednesday: 'Wed',
      DateTime.thursday: 'Thu',
      DateTime.friday: 'Fri',
      DateTime.saturday: 'Sat',
      DateTime.sunday: 'Sun',
    };
    return names[weekday] ?? '';
  }

  static String _shortMonth(int month) {
    const names = <int, String>{
      1: 'Jan',
      2: 'Feb',
      3: 'Mar',
      4: 'Apr',
      5: 'May',
      6: 'Jun',
      7: 'Jul',
      8: 'Aug',
      9: 'Sep',
      10: 'Oct',
      11: 'Nov',
      12: 'Dec',
    };
    return names[month] ?? '';
  }

  Future<void> _pickAnyDate() async {
    final now = DateTime.now();
    final first = DateTime(now.year, now.month, now.day);
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate.isBefore(first) ? first : _selectedDate,
      firstDate: first,
      lastDate: first.add(const Duration(days: 180)),
    );
    if (picked != null) {
      setState(() {
        _selectedDate = DateTime(picked.year, picked.month, picked.day);
        _stripStartDate = _selectedDate;
      });
    }
  }

  Future<void> _openAddWalkInSheet() async {
    final clientController = TextEditingController();
    int startMinutes = 11 * 60;
    int durationMinutes = 60;
    String? errorText;

    const startTimeOptions = <int>[
      9 * 60,
      10 * 60,
      11 * 60,
      12 * 60,
      13 * 60,
      14 * 60,
      15 * 60,
      16 * 60,
    ];
    const durationOptions = <int>[45, 60, 90, 120];

    await showModalBottomSheet<void>(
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
            return Padding(
              padding: EdgeInsets.fromLTRB(
                20,
                18,
                20,
                MediaQuery.of(sheetContext).viewInsets.bottom + 24,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text('Add Walk-In Booking', style: textTheme.headlineSmall),
                  const SizedBox(height: 4),
                  Text(
                    '${_shortWeekday(_selectedDate.weekday)}, ${_selectedDate.day} ${_shortMonth(_selectedDate.month)} • Automatically checks open chair capacity',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    key: const Key('salon_walkin_client_input'),
                    controller: clientController,
                    decoration: const InputDecoration(
                      labelText: 'Guest Name',
                      hintText: 'e.g. Sarah',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: startMinutes,
                          decoration: const InputDecoration(labelText: 'Start Time'),
                          items: startTimeOptions
                              .map(
                                (m) => DropdownMenuItem<int>(
                                  value: m,
                                  child: Text(
                                    SalonCalendarBooking.formatMinutes(m),
                                  ),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setSheetState(() {
                                startMinutes = v;
                                errorText = null;
                              });
                            }
                          },
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: DropdownButtonFormField<int>(
                          initialValue: durationMinutes,
                          decoration: const InputDecoration(labelText: 'Duration'),
                          items: durationOptions
                              .map(
                                (d) => DropdownMenuItem<int>(
                                  value: d,
                                  child: Text(BrandConfig.formatDuration(d)),
                                ),
                              )
                              .toList(),
                          onChanged: (v) {
                            if (v != null) {
                              setSheetState(() {
                                durationMinutes = v;
                                errorText = null;
                              });
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                  if (errorText != null) ...<Widget>[
                    const SizedBox(height: 10),
                    Text(
                      errorText!,
                      style: textTheme.bodySmall?.copyWith(
                        color: BrandConfig.errorTerracotta,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),
                  ElevatedButton(
                    key: const Key('salon_walkin_save_button'),
                    onPressed: () {
                      final dayKey = SalonWorkspaceState.dateKey(_selectedDate);
                      final endMinutes = startMinutes + durationMinutes;
                      final dayBookings = _workspace.bookings
                          .where((b) => b.dateKey == dayKey)
                          .toList();

                      int? openChair;
                      for (int chair = 1;
                          chair <= _workspace.totalChairs;
                          chair++) {
                        final chairBusy = dayBookings.any(
                          (b) =>
                              b.chairNumber == chair &&
                              b.overlaps(startMinutes, endMinutes),
                        );
                        if (!chairBusy) {
                          openChair = chair;
                          break;
                        }
                      }

                      if (openChair == null) {
                        setSheetState(() {
                          errorText =
                              'All ${_workspace.totalChairs} chairs are booked at ${SalonCalendarBooking.formatMinutes(startMinutes)}. Try another time.';
                        });
                        return;
                      }

                      final guestName = clientController.text.trim().isEmpty
                          ? 'Walk-In Guest'
                          : clientController.text.trim();
                      setState(() {
                        _workspace.bookings.add(
                          SalonCalendarBooking(
                            id: 'sb_${DateTime.now().microsecondsSinceEpoch}',
                            dateKey: dayKey,
                            chairNumber: openChair!,
                            startMinutes: startMinutes,
                            durationMinutes: durationMinutes,
                            clientName: guestName,
                            artistName: 'Walk-In',
                            isAbeBooking: false,
                            chairFeeZar: 0,
                          ),
                        );
                      });
                      Navigator.of(sheetContext).pop();
                    },
                    child: const Text('Confirm Walk-In'),
                  ),
                ],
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
    final selectedKey = SalonWorkspaceState.dateKey(_selectedDate);
    final dayBookings = _workspace.bookings
        .where((b) => b.dateKey == selectedKey)
        .toList()
      ..sort((a, b) => a.startMinutes.compareTo(b.startMinutes));
    final stripDates = List<DateTime>.generate(
      30,
      (i) => _stripStartDate.add(Duration(days: i)),
    );

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        leading: widget.onBack != null
            ? IconButton(
                icon: const Icon(Icons.arrow_back_rounded),
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Salon Calendar'),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
          children: <Widget>[
            Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(
                        _workspace.salonName,
                        style: textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${_workspace.totalChairs} total chairs • ${_workspace.abeAllocatedChairs} allocated to Glossit',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('salon_pick_date_button'),
                  onPressed: _pickAnyDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: Text(
                    '${_selectedDate.day} ${_shortMonth(_selectedDate.month)}',
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            SizedBox(
              height: 80,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: stripDates.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final date = stripDates[index];
                  final key = SalonWorkspaceState.dateKey(date);
                  final isSelected = key == selectedKey;
                  final hasBooking =
                      _workspace.bookings.any((b) => b.dateKey == key);

                  return GestureDetector(
                    key: Key('salon_date_chip_$index'),
                    onTap: () => setState(() => _selectedDate = date),
                    child: Container(
                      width: 64,
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? BrandConfig.rosePrimary
                            : BrandConfig.surfaceCard,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(
                          color: isSelected
                              ? BrandConfig.rosePrimary
                              : BrandConfig.borderWarm,
                        ),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: <Widget>[
                          Text(
                            _shortWeekday(date.weekday),
                            style: textTheme.labelSmall?.copyWith(
                              color: isSelected
                                  ? BrandConfig.surfaceCard
                                  : BrandConfig.textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            '${date.day} ${_shortMonth(date.month)}',
                            style: textTheme.labelMedium?.copyWith(
                              color: isSelected
                                  ? BrandConfig.surfaceCard
                                  : BrandConfig.espresso,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Container(
                            width: 6,
                            height: 6,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: isSelected
                                  ? BrandConfig.surfaceCard
                                  : (hasBooking
                                      ? BrandConfig.sageSuccess
                                      : BrandConfig.borderWarm),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('salon_add_walkin_button'),
                onPressed: _openAddWalkInSheet,
                icon: const Icon(Icons.person_add_alt_1_outlined, size: 18),
                label: const Text('Add Walk-In Booking'),
              ),
            ),
            const SizedBox(height: 18),
            Text(
              'Chair Schedule (${_shortWeekday(_selectedDate.weekday)}, ${_selectedDate.day} ${_shortMonth(_selectedDate.month)})',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            for (int chair = 1; chair <= _workspace.totalChairs; chair++) ...<Widget>[
              _buildChairCard(
                textTheme,
                chairNumber: chair,
                isAbeAllocated: chair <= _workspace.abeAllocatedChairs,
                bookings: dayBookings
                    .where((b) => b.chairNumber == chair)
                    .toList(),
              ),
              const SizedBox(height: 12),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildChairCard(
    TextTheme textTheme, {
    required int chairNumber,
    required bool isAbeAllocated,
    required List<SalonCalendarBooking> bookings,
  }) {
    return Container(
      key: Key('salon_chair_card_$chairNumber'),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Row(
            children: <Widget>[
              Text(
                'Chair $chairNumber',
                style: textTheme.titleMedium?.copyWith(
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isAbeAllocated
                      ? BrandConfig.blushSoft
                      : BrandConfig.bgCream,
                  borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Text(
                  isAbeAllocated ? 'Open to Glossit & Walk-Ins' : 'Salon Walk-Ins Only',
                  style: textTheme.labelSmall?.copyWith(
                    color: isAbeAllocated
                        ? BrandConfig.roseDark
                        : BrandConfig.textMuted,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (bookings.isEmpty)
            Text(
              'Available all day',
              style: textTheme.bodySmall?.copyWith(color: BrandConfig.textMuted),
            )
          else
            for (final booking in bookings) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: booking.isAbeBooking
                      ? BrandConfig.blushSoft
                      : BrandConfig.champagneSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                  border: Border.all(
                    color: booking.isAbeBooking
                        ? BrandConfig.rosePrimary
                        : BrandConfig.champagne,
                  ),
                ),
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            '${booking.timeRangeLabel} • ${booking.artistName}',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Guest: ${booking.clientName} (${BrandConfig.formatDuration(booking.durationMinutes)})',
                            style: textTheme.bodySmall?.copyWith(
                              color: BrandConfig.textMuted,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (booking.isAbeBooking && booking.chairFeeZar > 0)
                      Text(
                        '+R${booking.chairFeeZar}',
                        style: textTheme.labelLarge?.copyWith(
                          color: BrandConfig.sageSuccess,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                  ],
                ),
              ),
            ],
        ],
      ),
    );
  }
}

/// Partner Salon Chair Earnings screen (Tab 2).
class SalonEarningsScreen extends StatelessWidget {
  const SalonEarningsScreen({
    super.key,
    required this.workspace,
    this.appBarActions,
  });

  final SalonWorkspaceState workspace;
  final List<Widget>? appBarActions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final abeBookings =
        workspace.bookings.where((b) => b.isAbeBooking).toList();
    final int earnedFromLive =
        abeBookings.fold<int>(0, (sum, b) => sum + b.chairFeeZar);
    final int thisMonthTotal = earnedFromLive + 980;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Salon Earnings'),
        actions: appBarActions,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            Container(
              padding: const EdgeInsets.all(20),
              decoration: BoxDecoration(
                color: BrandConfig.surfaceCard,
                borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
                border: Border.all(color: BrandConfig.borderWarm),
                boxShadow: BrandConfig.softCardShadow,
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    'Chair Fee Revenue (This Month)',
                    style: textTheme.labelMedium?.copyWith(
                      color: BrandConfig.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'R$thisMonthTotal',
                    style: textTheme.displayLarge?.copyWith(
                      fontFamily: BrandConfig.bodyFontFamily,
                      fontSize: 34,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Flat chair fee: R${workspace.flatChairFeeZar} per Glossit booking • Paid weekly on Thursdays',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text('Recent Glossit Chair Bookings', style: textTheme.titleLarge),
            const SizedBox(height: 10),
            if (abeBookings.isEmpty)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Text(
                  'Chair fees from Glossit bookings at your salon will appear here.',
                  style: textTheme.bodyMedium,
                ),
              )
            else
              for (final booking in abeBookings) ...<Widget>[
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
                      const Icon(
                        Icons.event_seat_outlined,
                        color: BrandConfig.sageSuccess,
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              '${booking.artistName} • Chair ${booking.chairNumber}',
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              '${booking.dateKey} • ${booking.timeRangeLabel}',
                              style: textTheme.bodySmall?.copyWith(
                                color: BrandConfig.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '+R${booking.chairFeeZar}',
                        style: textTheme.titleSmall?.copyWith(
                          color: BrandConfig.sageSuccess,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
          ],
        ),
      ),
    );
  }
}

/// Partner Salon Profile & Settings screen (Tab 3).
///
/// Menu-driven profile matching Client & Tech: each section opens its own
/// dedicated edit page with an explicit Save button (Salon Details, Operating
/// Hours, Chair Capacity & ABE Allocation).
class SalonSettingsScreen extends StatefulWidget {
  const SalonSettingsScreen({
    super.key,
    required this.workspace,
    required this.onWorkspaceChanged,
    required this.onOpenAuth,
    this.appBarActions,
  });

  final SalonWorkspaceState workspace;
  final VoidCallback onWorkspaceChanged;
  final VoidCallback onOpenAuth;
  final List<Widget>? appBarActions;

  @override
  State<SalonSettingsScreen> createState() => _SalonSettingsScreenState();
}

class _SalonSettingsScreenState extends State<SalonSettingsScreen> {
  void _openSalonDetailsPage() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => _SalonDetailsEditPage(
          workspace: widget.workspace,
          onSaved: () {
            setState(() {});
            widget.onWorkspaceChanged();
          },
        ),
      ),
    );
  }

  void _openOperatingHoursPage() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => _SalonHoursEditPage(
          workspace: widget.workspace,
          onSaved: () {
            setState(() {});
            widget.onWorkspaceChanged();
          },
        ),
      ),
    );
  }

  void _openChairSettingsPage() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => _SalonChairsEditPage(
          workspace: widget.workspace,
          onSaved: () {
            setState(() {});
            widget.onWorkspaceChanged();
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final ws = widget.workspace;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Salon Profile'),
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
                    radius: 26,
                    backgroundColor: BrandConfig.blushSoft,
                    child: const Icon(
                      Icons.storefront_outlined,
                      color: BrandConfig.roseDark,
                      size: 26,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(ws.salonName, style: textTheme.titleLarge),
                        const SizedBox(height: 2),
                        Text(
                          ws.address,
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          ws.phone,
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
            Text('Salon Management', style: textTheme.titleLarge),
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
                    ListTile(
                      key: const Key('salon_menu_details'),
                      leading: const Icon(
                        Icons.store_outlined,
                        color: BrandConfig.roseDark,
                      ),
                      title: Text(
                        'Salon Details',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        'Name, location, phone, email & account',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: BrandConfig.textMuted,
                      ),
                      onTap: _openSalonDetailsPage,
                    ),
                    const Divider(height: 1, color: BrandConfig.borderWarm),
                    ListTile(
                      key: const Key('salon_menu_hours'),
                      leading: const Icon(
                        Icons.schedule_outlined,
                        color: BrandConfig.roseDark,
                      ),
                      title: Text(
                        'Operating Hours',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        ws.hoursSummary,
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: BrandConfig.textMuted,
                      ),
                      onTap: _openOperatingHoursPage,
                    ),
                    const Divider(height: 1, color: BrandConfig.borderWarm),
                    ListTile(
                      key: const Key('salon_menu_chairs'),
                      leading: const Icon(
                        Icons.event_seat_outlined,
                        color: BrandConfig.roseDark,
                      ),
                      title: Text(
                        'Chairs & Glossit Allocation',
                        style: textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      subtitle: Text(
                        '${ws.totalChairs} total chairs • ${ws.abeAllocatedChairs} for Glossit • R${ws.flatChairFeeZar} fee',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.textMuted,
                        ),
                      ),
                      trailing: const Icon(
                        Icons.chevron_right_rounded,
                        color: BrandConfig.textMuted,
                      ),
                      onTap: _openChairSettingsPage,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            OutlinedButton.icon(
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

class _SalonDetailsEditPage extends StatefulWidget {
  const _SalonDetailsEditPage({
    required this.workspace,
    required this.onSaved,
  });

  final SalonWorkspaceState workspace;
  final VoidCallback onSaved;

  @override
  State<_SalonDetailsEditPage> createState() => _SalonDetailsEditPageState();
}

class _SalonDetailsEditPageState extends State<_SalonDetailsEditPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _addressController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late String _city;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.workspace.salonName);
    _addressController = TextEditingController(text: widget.workspace.address);
    _phoneController = TextEditingController(text: widget.workspace.phone);
    _emailController = TextEditingController(text: widget.workspace.email);
    _city = widget.workspace.city == 'JHB' ? 'JHB' : 'CPT';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _addressController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    super.dispose();
  }

  void _save() {
    final name = _nameController.text.trim();
    final address = _addressController.text.trim();
    final phone = _phoneController.text.trim();
    final email = _emailController.text.trim();
    if (name.isEmpty || address.isEmpty || phone.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Salon name, location, and phone number are required.'),
        ),
      );
      return;
    }
    widget.workspace.salonName = name;
    widget.workspace.address = address;
    widget.workspace.phone = phone;
    widget.workspace.email = email.isEmpty ? widget.workspace.email : email;
    widget.workspace.city = _city;
    widget.onSaved();
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Salon details saved.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(title: const Text('Salon Details')),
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
                  Text('Business & Contact Info', style: textTheme.titleMedium),
                  const SizedBox(height: 14),
                  TextField(
                    key: const Key('salon_edit_name_input'),
                    controller: _nameController,
                    decoration: const InputDecoration(labelText: 'Salon Name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('salon_edit_address_input'),
                    controller: _addressController,
                    decoration: const InputDecoration(
                      labelText: 'Street Address / Location',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      ChoiceChip(
                        label: const Text('Cape Town'),
                        selected: _city == 'CPT',
                        onSelected: (_) => setState(() => _city = 'CPT'),
                      ),
                      ChoiceChip(
                        label: const Text('Johannesburg'),
                        selected: _city == 'JHB',
                        onSelected: (_) => setState(() => _city = 'JHB'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('salon_edit_phone_input'),
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(labelText: 'Phone Number'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('salon_edit_email_input'),
                    controller: _emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Contact Email'),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    key: const Key('salon_save_details_button'),
                    onPressed: _save,
                    child: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalonHoursEditPage extends StatefulWidget {
  const _SalonHoursEditPage({
    required this.workspace,
    required this.onSaved,
  });

  final SalonWorkspaceState workspace;
  final VoidCallback onSaved;

  @override
  State<_SalonHoursEditPage> createState() => _SalonHoursEditPageState();
}

class _SalonHoursEditPageState extends State<_SalonHoursEditPage> {
  static const List<String> _times = <String>[
    '07:00',
    '07:30',
    '08:00',
    '08:30',
    '09:00',
    '09:30',
    '10:00',
    '13:00',
    '14:00',
    '15:00',
    '16:00',
    '17:00',
    '17:30',
    '18:00',
    '19:00',
    '20:00',
  ];

  late List<SalonDayHours> _draftHours;

  @override
  void initState() {
    super.initState();
    _draftHours = List<SalonDayHours>.from(widget.workspace.operatingHours);
  }

  void _save() {
    widget.workspace.operatingHours = _draftHours;
    widget.onSaved();
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Operating hours saved.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(title: const Text('Operating Hours')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: <Widget>[
            for (int i = 0; i < _draftHours.length; i++) ...<Widget>[
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Column(
                  children: <Widget>[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        Text(
                          _draftHours[i].dayLabel,
                          style: textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        Switch.adaptive(
                          activeTrackColor: BrandConfig.roseDark,
                          value: _draftHours[i].isOpen,
                          onChanged: (open) {
                            setState(() {
                              _draftHours[i] =
                                  _draftHours[i].copyWith(isOpen: open);
                            });
                          },
                        ),
                      ],
                    ),
                    if (_draftHours[i].isOpen) ...<Widget>[
                      const SizedBox(height: 8),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _draftHours[i].openTime,
                              decoration:
                                  const InputDecoration(labelText: 'Opens'),
                              items: _times
                                  .map(
                                    (t) => DropdownMenuItem<String>(
                                      value: t,
                                      child: Text(t),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() {
                                    _draftHours[i] =
                                        _draftHours[i].copyWith(openTime: v);
                                  });
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              initialValue: _draftHours[i].closeTime,
                              decoration:
                                  const InputDecoration(labelText: 'Closes'),
                              items: _times
                                  .map(
                                    (t) => DropdownMenuItem<String>(
                                      value: t,
                                      child: Text(t),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setState(() {
                                    _draftHours[i] =
                                        _draftHours[i].copyWith(closeTime: v);
                                  });
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ] else
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                          'Closed',
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 10),
            ElevatedButton(
              key: const Key('salon_save_hours_button'),
              onPressed: _save,
              child: const Text('Save Operating Hours'),
            ),
          ],
        ),
      ),
    );
  }
}

class _SalonChairsEditPage extends StatefulWidget {
  const _SalonChairsEditPage({
    required this.workspace,
    required this.onSaved,
  });

  final SalonWorkspaceState workspace;
  final VoidCallback onSaved;

  @override
  State<_SalonChairsEditPage> createState() => _SalonChairsEditPageState();
}

class _SalonChairsEditPageState extends State<_SalonChairsEditPage> {
  late int _totalChairs;
  late int _abeChairs;
  late final TextEditingController _feeController;
  late final TextEditingController _houseNoteController;

  @override
  void initState() {
    super.initState();
    _totalChairs = widget.workspace.totalChairs;
    _abeChairs = widget.workspace.abeAllocatedChairs;
    _feeController =
        TextEditingController(text: '${widget.workspace.flatChairFeeZar}');
    _houseNoteController =
        TextEditingController(text: widget.workspace.houseNote);
  }

  @override
  void dispose() {
    _feeController.dispose();
    _houseNoteController.dispose();
    super.dispose();
  }

  void _save() {
    final parsedFee = int.tryParse(_feeController.text.trim()) ??
        widget.workspace.flatChairFeeZar;
    widget.workspace.totalChairs = _totalChairs;
    widget.workspace.abeAllocatedChairs = _abeChairs;
    widget.workspace.flatChairFeeZar = parsedFee < 0 ? 0 : parsedFee;
    widget.workspace.houseNote = _houseNoteController.text.trim();
    widget.onSaved();
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Chair settings saved.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(title: const Text('Chairs & Glossit Allocation')),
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
                  Text(
                    'Chair Capacity',
                    style: textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 12),
                  _stepperRow(
                    textTheme,
                    label: 'Total Chairs in Salon',
                    value: _totalChairs,
                    onDecrement: () => setState(() {
                      _totalChairs = (_totalChairs - 1).clamp(1, 20);
                      if (_abeChairs > _totalChairs) _abeChairs = _totalChairs;
                    }),
                    onIncrement: () => setState(() {
                      _totalChairs = (_totalChairs + 1).clamp(1, 20);
                    }),
                    decKey: const Key('salon_total_chairs_dec'),
                    incKey: const Key('salon_total_chairs_inc'),
                  ),
                  const Divider(height: 20, color: BrandConfig.borderWarm),
                  _stepperRow(
                    textTheme,
                    label: 'Chairs Allocated to Glossit',
                    value: _abeChairs,
                    onDecrement: () => setState(() {
                      _abeChairs = (_abeChairs - 1).clamp(0, _totalChairs);
                    }),
                    onIncrement: () => setState(() {
                      _abeChairs = (_abeChairs + 1).clamp(0, _totalChairs);
                    }),
                    decKey: const Key('salon_abe_chairs_dec'),
                    incKey: const Key('salon_abe_chairs_inc'),
                  ),
                  const Divider(height: 24, color: BrandConfig.borderWarm),
                  TextField(
                    key: const Key('salon_chair_fee_input'),
                    controller: _feeController,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'Flat Chair Fee per Glossit Booking',
                      prefixText: 'R ',
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('salon_house_note_input'),
                    controller: _houseNoteController,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Arrival Note for Visiting Artists',
                      hintText: 'Parking, reception check-in, Wi-Fi, etc.',
                    ),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    key: const Key('salon_save_chairs_button'),
                    onPressed: _save,
                    child: const Text('Save Changes'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _stepperRow(
    TextTheme textTheme, {
    required String label,
    required int value,
    required VoidCallback onDecrement,
    required VoidCallback onIncrement,
    required Key decKey,
    required Key incKey,
  }) {
    return Row(
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
          ),
        ),
        IconButton(
          key: decKey,
          onPressed: onDecrement,
          icon: const Icon(Icons.remove_circle_outline_rounded),
        ),
        Text(
          '$value',
          style: textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        IconButton(
          key: incKey,
          onPressed: onIncrement,
          icon: const Icon(Icons.add_circle_outline_rounded),
        ),
      ],
    );
  }
}
