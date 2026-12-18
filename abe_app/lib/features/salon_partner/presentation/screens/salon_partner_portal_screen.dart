import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/firebase_backend_service.dart';
import '../../../legal/presentation/screens/legal_document_screen.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../../wallet/domain/models/wallet_ledger_models.dart';
import '../../../wallet/domain/services/wallet_and_ledger_service.dart';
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

  static int parseMinutes(String hhMm) {
    final parts = hhMm.split(':');
    if (parts.length != 2) return 0;
    final h = int.tryParse(parts[0]) ?? 0;
    final m = int.tryParse(parts[1]) ?? 0;
    return h * 60 + m;
  }

  int get openMinutes => parseMinutes(openTime);
  int get closeMinutes => parseMinutes(closeTime);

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
/// chair capacity, hourly rate, verification status, and bookings.
class SalonWorkspaceState {
  SalonWorkspaceState({
    this.venueId = 'venue_cpt_claremont_02',
    this.salonName = 'Cavendish Lane Nail Bar',
    this.city = 'CPT',
    this.address = '14 Cavendish Street, Claremont, Cape Town',
    this.phone = '+27 21 555 0192',
    this.email = 'owner@cavendishnails.co.za',
    this.totalChairs = 4,
    this.abeAllocatedChairs = 2,
    this.hourlyChairRateCents = 8000,
    this.isVerified = false,
    this.addendumAccepted = true,
    this.receptionCheckInReady = true,
    this.bankDetailsVerified = false,
    this.houseNote = 'Check in at reception; free parking behind the building.',
    this.minimumTier = 'All Verified (Rising+)',
    List<SalonDayHours>? operatingHours,
    List<SalonCalendarBooking>? initialBookings,
  })  : operatingHours = List<SalonDayHours>.from(operatingHours ?? _defaultHours()),
        bookings = List<SalonCalendarBooking>.from(
          initialBookings ?? _seedBookings(),
        );

  String venueId;
  String salonName;
  String city;
  String address;
  String phone;
  String email;
  int totalChairs;
  int abeAllocatedChairs;
  int hourlyChairRateCents;
  bool isVerified;
  bool addendumAccepted;
  bool receptionCheckInReady;
  bool bankDetailsVerified;
  String houseNote;
  String minimumTier;
  List<SalonDayHours> operatingHours;
  final List<SalonCalendarBooking> bookings;
  final List<String> staffLogins = <String>[
    'Salon Owner (owner@cavendishnails.co.za) • Full Access',
    'Reception Desk (desk@cavendishnails.co.za) • Calendar & Walk-Ins',
  ];
  final Set<String> restrictedArtists = <String>{};

  int get hourlyChairRateZar => (hourlyChairRateCents / 100).round();
  int get halfHourChairRateZar => (hourlyChairRateCents / 200).round();

  void syncFromVenue(CommercialVenue venue) {
    venueId = venue.id;
    salonName = venue.name;
    city = venue.city;
    address = venue.address;
    isVerified = venue.isVerified;
    addendumAccepted = venue.addendumAccepted;
    receptionCheckInReady = venue.receptionCheckInReady;
    bankDetailsVerified = venue.bankDetailsVerified;
    if (venue.hourlyChairRateCents > 0) {
      hourlyChairRateCents = venue.hourlyChairRateCents;
    }
    if (venue.chairCount != null && venue.chairCount! > 0) {
      totalChairs = venue.chairCount!;
    }
    if (venue.abeChairAllocation != null) {
      abeAllocatedChairs = venue.abeChairAllocation!.clamp(0, totalChairs);
    }
  }

  SalonWorkspaceState snapshot() {
    return SalonWorkspaceState(
      venueId: venueId,
      salonName: salonName,
      city: city,
      address: address,
      phone: phone,
      email: email,
      totalChairs: totalChairs,
      abeAllocatedChairs: abeAllocatedChairs,
      hourlyChairRateCents: hourlyChairRateCents,
      isVerified: isVerified,
      addendumAccepted: addendumAccepted,
      receptionCheckInReady: receptionCheckInReady,
      bankDetailsVerified: bankDetailsVerified,
      houseNote: houseNote,
      minimumTier: minimumTier,
      operatingHours: List<SalonDayHours>.from(operatingHours),
      initialBookings: List<SalonCalendarBooking>.from(bookings),
    );
  }

  void restoreFromSnapshot(SalonWorkspaceState snap) {
    venueId = snap.venueId;
    salonName = snap.salonName;
    city = snap.city;
    address = snap.address;
    phone = snap.phone;
    email = snap.email;
    totalChairs = snap.totalChairs;
    abeAllocatedChairs = snap.abeAllocatedChairs;
    hourlyChairRateCents = snap.hourlyChairRateCents;
    isVerified = snap.isVerified;
    addendumAccepted = snap.addendumAccepted;
    receptionCheckInReady = snap.receptionCheckInReady;
    bankDetailsVerified = snap.bankDetailsVerified;
    houseNote = snap.houseNote;
    minimumTier = snap.minimumTier;
    operatingHours = List<SalonDayHours>.from(snap.operatingHours);
  }

  SalonDayHours? hoursForDate(DateTime date) {
    final idx = date.weekday - 1;
    if (idx >= 0 && idx < operatingHours.length) {
      return operatingHours[idx];
    }
    return null;
  }

  String? validateWalkInWindow(
    DateTime date,
    int startMinutes,
    int durationMinutes,
  ) {
    final dayHours = hoursForDate(date);
    if (dayHours == null || !dayHours.isOpen) {
      final label = dayHours?.dayLabel ?? 'that day';
      return 'Salon is closed on $label. Choose an open operating day.';
    }
    final endMinutes = startMinutes + durationMinutes;
    if (startMinutes < dayHours.openMinutes ||
        endMinutes > dayHours.closeMinutes) {
      return 'Walk-in must fit within ${dayHours.dayLabel} hours (${dayHours.openTime} - ${dayHours.closeTime}).';
    }
    return null;
  }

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
        chairFeeZar: 120,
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

/// A single appointment (either Glossit booking or Salon Walk-In) on a salon chair.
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

  SalonCalendarBooking copyWith({
    int? chairNumber,
    int? startMinutes,
    int? durationMinutes,
    String? clientName,
  }) {
    return SalonCalendarBooking(
      id: id,
      dateKey: dateKey,
      chairNumber: chairNumber ?? this.chairNumber,
      startMinutes: startMinutes ?? this.startMinutes,
      durationMinutes: durationMinutes ?? this.durationMinutes,
      clientName: clientName ?? this.clientName,
      artistName: artistName,
      isAbeBooking: isAbeBooking,
      chairFeeZar: chairFeeZar,
    );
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
/// chair-by-chair availability synced with Glossit artist bookings, and smart
/// walk-in booking for In-House Staff or walk-in guests.
class SalonPartnerPortalScreen extends StatefulWidget {
  const SalonPartnerPortalScreen({
    super.key,
    required this.portalService,
    this.workspace,
    this.liveVenue,
    this.initialCity = 'CPT',
    this.onBack,
    this.appBarActions,
  });

  final SalonPartnerPortalService portalService;
  final SalonWorkspaceState? workspace;
  final CommercialVenue? liveVenue;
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
    if (widget.liveVenue != null) {
      _workspace.syncFromVenue(widget.liveVenue!);
    }
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _stripStartDate = _selectedDate;
  }

  @override
  void didUpdateWidget(covariant SalonPartnerPortalScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.liveVenue != null && widget.liveVenue != oldWidget.liveVenue) {
      _workspace.syncFromVenue(widget.liveVenue!);
    }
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

  Future<void> _openWalkInSheet({SalonCalendarBooking? existing}) async {
    final clientController =
        TextEditingController(text: existing?.clientName ?? '');
    int startMinutes = existing?.startMinutes ?? 11 * 60;
    int durationMinutes = existing?.durationMinutes ?? 60;
    String? errorText;

    final startTimeOptions = List<int>.generate(
      32,
      (i) => (6 * 60) + (i * 30),
    );
    const durationOptions = <int>[30, 45, 60, 90, 120];
    if (!startTimeOptions.contains(startMinutes)) {
      startTimeOptions.add(startMinutes);
      startTimeOptions.sort();
    }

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
                  Text(
                    existing == null
                        ? 'Add Walk-In Booking'
                        : 'Edit Walk-In Booking',
                    style: textTheme.headlineSmall,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '${_shortWeekday(_selectedDate.weekday)}, ${_selectedDate.day} ${_shortMonth(_selectedDate.month)} • Automatically checks operating hours & chair capacity',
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
                          decoration:
                              const InputDecoration(labelText: 'Start Time'),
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
                          decoration:
                              const InputDecoration(labelText: 'Duration'),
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
                      key: const Key('salon_walkin_error_text'),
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
                      final hoursError = _workspace.validateWalkInWindow(
                        _selectedDate,
                        startMinutes,
                        durationMinutes,
                      );
                      if (hoursError != null) {
                        setSheetState(() => errorText = hoursError);
                        return;
                      }

                      final dayKey = SalonWorkspaceState.dateKey(_selectedDate);
                      final endMinutes = startMinutes + durationMinutes;
                      final dayBookings = _workspace.bookings
                          .where(
                            (b) =>
                                b.dateKey == dayKey &&
                                (existing == null || b.id != existing.id),
                          )
                          .toList();

                      int? openChair;
                      if (existing != null &&
                          existing.chairNumber <= _workspace.totalChairs) {
                        final preferredBusy = dayBookings.any(
                          (b) =>
                              b.chairNumber == existing.chairNumber &&
                              b.overlaps(startMinutes, endMinutes),
                        );
                        if (!preferredBusy) {
                          openChair = existing.chairNumber;
                        }
                      }
                      if (openChair == null) {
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
                        if (existing != null) {
                          final idx = _workspace.bookings
                              .indexWhere((b) => b.id == existing.id);
                          if (idx >= 0) {
                            _workspace.bookings[idx] = existing.copyWith(
                              chairNumber: openChair!,
                              startMinutes: startMinutes,
                              durationMinutes: durationMinutes,
                              clientName: guestName,
                            );
                          }
                        } else {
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
                        }
                      });
                      Navigator.of(sheetContext).pop();
                    },
                    child: Text(
                      existing == null ? 'Confirm Walk-In' : 'Save Walk-In',
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Future<void> _confirmDeleteWalkIn(SalonCalendarBooking booking) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: BrandConfig.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          ),
          title: const Text('Remove Walk-In?'),
          content: Text(
            'Remove ${booking.clientName} (${booking.timeRangeLabel}) from Chair ${booking.chairNumber}?',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep'),
            ),
            ElevatedButton(
              key: const Key('salon_walkin_delete_confirm_button'),
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Remove'),
            ),
          ],
        );
      },
    );
    if (confirmed != true || !mounted) return;
    setState(() {
      _workspace.bookings.removeWhere((b) => b.id == booking.id);
    });
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final selectedKey = SalonWorkspaceState.dateKey(_selectedDate);
    final selectedDayHours = _workspace.hoursForDate(_selectedDate);
    final bool isSelectedDayOpen = selectedDayHours?.isOpen ?? true;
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
                        '${_workspace.totalChairs} total chairs • ${_workspace.abeAllocatedChairs} allocated to Glossit • R${_workspace.halfHourChairRateZar}/30 min',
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
            if (!isSelectedDayOpen) ...<Widget>[
              const SizedBox(height: 12),
              Container(
                key: const Key('salon_closed_day_banner'),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandConfig.champagneSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
                  border: Border.all(color: BrandConfig.champagne),
                ),
                child: Row(
                  children: <Widget>[
                    const Icon(
                      Icons.event_busy_outlined,
                      size: 18,
                      color: BrandConfig.espresso,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Closed on ${selectedDayHours?.dayLabel ?? 'this day'}. Update Operating Hours or select an open day to add walk-ins.',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.espresso,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: const Key('salon_add_walkin_button'),
                onPressed: () => _openWalkInSheet(),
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
                      )
                    else if (!booking.isAbeBooking) ...<Widget>[
                      IconButton(
                        key: Key('salon_walkin_edit_${booking.id}'),
                        tooltip: 'Edit walk-in',
                        icon: const Icon(Icons.edit_outlined, size: 18),
                        onPressed: () => _openWalkInSheet(existing: booking),
                      ),
                      IconButton(
                        key: Key('salon_walkin_delete_${booking.id}'),
                        tooltip: 'Remove walk-in',
                        icon: const Icon(
                          Icons.delete_outline_rounded,
                          size: 18,
                          color: BrandConfig.errorTerracotta,
                        ),
                        onPressed: () => _confirmDeleteWalkIn(booking),
                      ),
                    ],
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
    this.walletService,
    this.salonVenueId,
    this.liveVenue,
    this.appBarActions,
  });

  final SalonWorkspaceState workspace;
  final WalletAndLedgerService? walletService;
  final String? salonVenueId;
  final CommercialVenue? liveVenue;
  final List<Widget>? appBarActions;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final effectiveVenueId = salonVenueId ?? liveVenue?.id ?? workspace.venueId;
    final ledgerEntries = walletService == null
        ? const <FinancialLedgerEntry>[]
        : walletService!.ledgerEntries
            .where(
              (e) =>
                  e.userId == effectiveVenueId &&
                  e.entryType == LedgerEntryType.salonChairFeeCredit,
            )
            .toList()
            .reversed
            .toList();

    final abeBookings =
        workspace.bookings.where((b) => b.isAbeBooking).toList();
    final double totalZar = ledgerEntries.isNotEmpty
        ? ledgerEntries.fold<double>(0, (sum, e) => sum + e.amountZar)
        : abeBookings.fold<double>(0, (sum, b) => sum + b.chairFeeZar);
    final double pendingPayoutZar = walletService != null
        ? walletService!.getSalonPendingPayoutCents(effectiveVenueId) / 100.0
        : totalZar;

    final int hourlyRateZar = liveVenue != null && liveVenue!.hourlyChairRateCents > 0
        ? liveVenue!.emptyChairFeeZar
        : workspace.hourlyChairRateZar;
    final bool bankVerified =
        liveVenue?.bankDetailsVerified ?? workspace.bankDetailsVerified;
    final bool addendumAccepted =
        liveVenue?.addendumAccepted ?? workspace.addendumAccepted;
    final bool receptionReady =
        liveVenue?.receptionCheckInReady ?? workspace.receptionCheckInReady;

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
                    'Chair Fee Revenue',
                    style: textTheme.labelMedium?.copyWith(
                      color: BrandConfig.textMuted,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'R${totalZar.toStringAsFixed(2)}',
                    key: const Key('salon_total_revenue_value'),
                    style: textTheme.displayLarge?.copyWith(
                      fontFamily: BrandConfig.bodyFontFamily,
                      fontSize: 34,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Chair-use rate: R${(hourlyRateZar / 2).round()} per 30 min (max ${BrandConfig.maxChairFeePercent}% of look price) • 100% direct upsell retention',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                    ),
                  ),
                  const Divider(height: 22, color: BrandConfig.borderWarm),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(
                              'Pending Thursday Peach EFT',
                              style: textTheme.bodySmall?.copyWith(
                                color: BrandConfig.textMuted,
                              ),
                            ),
                            Text(
                              'R${pendingPayoutZar.toStringAsFixed(2)}',
                              key: const Key('salon_pending_payout_value'),
                              style: textTheme.titleMedium?.copyWith(
                                color: BrandConfig.sageSuccess,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: bankVerified
                              ? BrandConfig.sageSoft
                              : BrandConfig.champagneSoft,
                          borderRadius:
                              BorderRadius.circular(BrandConfig.pillRadius),
                          border: Border.all(
                            color: bankVerified
                                ? BrandConfig.sageSuccess
                                : BrandConfig.champagne,
                          ),
                        ),
                        child: Text(
                          bankVerified ? 'Bank & FICA Verified' : 'FICA Pending',
                          style: textTheme.labelSmall?.copyWith(
                            color: bankVerified
                                ? BrandConfig.sageSuccess
                                : BrandConfig.espresso,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Addendum: ${addendumAccepted ? 'Signed' : 'Pending'} • Reception Check-In: ${receptionReady ? 'Ready' : 'Pending'}',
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
            if (ledgerEntries.isNotEmpty)
              for (final entry in ledgerEntries) ...<Widget>[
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
                              entry.bookingId != null &&
                                      entry.bookingId!.isNotEmpty
                                  ? 'Booking ${entry.bookingId}'
                                  : entry.entryType.label,
                              style: textTheme.titleSmall?.copyWith(
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              entry.description,
                              style: textTheme.bodySmall?.copyWith(
                                color: BrandConfig.textMuted,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '+R${entry.amountZar.toStringAsFixed(2)}',
                        style: textTheme.titleSmall?.copyWith(
                          color: BrandConfig.sageSuccess,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
              ]
            else if (abeBookings.isEmpty)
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
/// Hours, Chair Capacity & Glossit Allocation).
class SalonSettingsScreen extends StatefulWidget {
  const SalonSettingsScreen({
    super.key,
    required this.workspace,
    required this.onWorkspaceChanged,
    required this.onOpenAuth,
    this.portalService,
    this.liveVenue,
    this.onPersistVenue,
    this.appBarActions,
  });

  final SalonWorkspaceState workspace;
  final VoidCallback onWorkspaceChanged;
  final VoidCallback onOpenAuth;
  final SalonPartnerPortalService? portalService;
  final CommercialVenue? liveVenue;
  final Future<FirebaseWriteResult> Function(CommercialVenue venue)?
      onPersistVenue;
  final List<Widget>? appBarActions;

  @override
  State<SalonSettingsScreen> createState() => _SalonSettingsScreenState();
}

class _SalonSettingsScreenState extends State<SalonSettingsScreen> {
  late final SalonPartnerPortalService _portalService;

  @override
  void initState() {
    super.initState();
    _portalService = widget.portalService ?? SalonPartnerPortalService();
    if (widget.liveVenue != null) {
      widget.workspace.syncFromVenue(widget.liveVenue!);
    }
  }

  @override
  void didUpdateWidget(covariant SalonSettingsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.liveVenue != null && widget.liveVenue != oldWidget.liveVenue) {
      widget.workspace.syncFromVenue(widget.liveVenue!);
    }
  }

  Future<bool> _persistWorkspaceUpdate(SalonWorkspaceState previous) async {
    final ws = widget.workspace;
    _portalService.syncVenueSlots(
      venueId: ws.venueId,
      venueName: ws.salonName,
      city: ws.city,
      address: ws.address,
      hourlyChairRateCents: ws.hourlyChairRateCents,
      windowLabel: ws.hoursSummary,
    );

    final persist = widget.onPersistVenue;
    if (persist == null) {
      setState(() {});
      widget.onWorkspaceChanged();
      return true;
    }

    final baseVenue = widget.liveVenue ??
        CommercialVenue(
          id: ws.venueId,
          name: previous.salonName,
          city: previous.city,
          suburb: previous.city == 'JHB' ? 'Bryanston' : 'Claremont',
          address: previous.address,
          type: CommercialVenueType.partnerSalon,
          isVerified: previous.isVerified,
          hourlyChairRateCents: previous.hourlyChairRateCents,
          addendumAccepted: previous.addendumAccepted,
          receptionCheckInReady: previous.receptionCheckInReady,
          bankDetailsVerified: previous.bankDetailsVerified,
          operatingHours: previous.hoursSummary,
          chairCount: previous.totalChairs,
          abeChairAllocation: previous.abeAllocatedChairs,
        );

    final updatedVenue = _portalService.buildWhitelistedVenueUpdate(
      baseVenue: baseVenue,
      name: ws.salonName,
      city: ws.city,
      address: ws.address,
      hourlyChairRateCents: ws.hourlyChairRateCents,
      operatingHours: ws.hoursSummary,
      chairCount: ws.totalChairs,
      abeChairAllocation: ws.abeAllocatedChairs,
    );

    final result = await persist(updatedVenue);
    if (!result.success) {
      ws.restoreFromSnapshot(previous);
      if (mounted) {
        setState(() {});
      }
      return false;
    }

    if (mounted) {
      setState(() {});
    }
    widget.onWorkspaceChanged();
    return true;
  }

  void _openSalonDetailsPage() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => _SalonDetailsEditPage(
          workspace: widget.workspace,
          onSaveAndPersist: _persistWorkspaceUpdate,
        ),
      ),
    );
  }

  void _openOperatingHoursPage() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => _SalonHoursEditPage(
          workspace: widget.workspace,
          onSaveAndPersist: _persistWorkspaceUpdate,
        ),
      ),
    );
  }

  void _openChairSettingsPage() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (context) => _SalonChairsEditPage(
          workspace: widget.workspace,
          portalService: _portalService,
          onSaveAndPersist: _persistWorkspaceUpdate,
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
            const SizedBox(height: 14),
            Container(
              key: const Key('salon_payout_addendum_card'),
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
                    'Payouts & Compliance',
                    style: textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Thursday Peach EFT: ${ws.bankDetailsVerified ? 'Bank & FICA Verified' : 'FICA Verification Pending'}',
                    style: textTheme.bodySmall?.copyWith(
                      color: ws.bankDetailsVerified
                          ? BrandConfig.sageSuccess
                          : BrandConfig.textMuted,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    '1-Page Addendum: ${ws.addendumAccepted ? 'Signed' : 'Pending'} • Reception Check-In: ${ws.receptionCheckInReady ? 'Ready' : 'Pending'}',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.textMuted,
                    ),
                  ),
                  const SizedBox(height: 6),
                  TextButton.icon(
                    key: const Key('salon_portal_view_addendum_link'),
                    onPressed: () {
                      Navigator.of(context).push<void>(
                        MaterialPageRoute<void>(
                          builder: (_) => const LegalDocumentScreen(
                            documentType: LegalDocumentType.partnerSalonAddendum,
                          ),
                        ),
                      );
                    },
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.zero,
                      minimumSize: const Size(0, 32),
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      foregroundColor: BrandConfig.roseDark,
                    ),
                    icon: const Icon(Icons.description_outlined, size: 16),
                    label: const Text('View 1-Page Partner Salon Addendum'),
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
                        '${ws.totalChairs} total chairs • ${ws.abeAllocatedChairs} for Glossit • R${ws.halfHourChairRateZar}/30 min',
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
    required this.onSaveAndPersist,
  });

  final SalonWorkspaceState workspace;
  final Future<bool> Function(SalonWorkspaceState previous) onSaveAndPersist;

  @override
  State<_SalonDetailsEditPage> createState() => _SalonDetailsEditPageState();
}

class _SalonDetailsEditPageState extends State<_SalonDetailsEditPage> {
  late final TextEditingController _nameController;
  late final TextEditingController _addressController;
  late final TextEditingController _phoneController;
  late final TextEditingController _emailController;
  late String _city;
  bool _isSaving = false;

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

  Future<void> _save() async {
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

    final previous = widget.workspace.snapshot();
    setState(() => _isSaving = true);
    if (!widget.workspace.isVerified) {
      widget.workspace.salonName = name;
      widget.workspace.address = address;
      widget.workspace.city = _city;
    }
    widget.workspace.phone = phone;
    widget.workspace.email = email.isEmpty ? widget.workspace.email : email;

    final ok = await widget.onSaveAndPersist(previous);
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save salon details right now. Changes reverted.'),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Salon details saved.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isVerified = widget.workspace.isVerified;
    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(title: const Text('Salon Details')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
          children: <Widget>[
            if (isVerified) ...<Widget>[
              Container(
                key: const Key('salon_verified_locked_banner'),
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: BrandConfig.champagneSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.champagne),
                ),
                child: Text(
                  'This salon is verified. Name, street address, and city are locked for client safety. Contact Glossit Admin to request identity changes.',
                  style: textTheme.bodySmall?.copyWith(
                    color: BrandConfig.espresso,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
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
                    enabled: !isVerified,
                    decoration: const InputDecoration(labelText: 'Salon Name'),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    key: const Key('salon_edit_address_input'),
                    controller: _addressController,
                    enabled: !isVerified,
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
                        onSelected: isVerified
                            ? null
                            : (_) => setState(() => _city = 'CPT'),
                      ),
                      ChoiceChip(
                        label: const Text('Johannesburg'),
                        selected: _city == 'JHB',
                        onSelected: isVerified
                            ? null
                            : (_) => setState(() => _city = 'JHB'),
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
                    onPressed: _isSaving ? null : _save,
                    child: Text(_isSaving ? 'Saving...' : 'Save Changes'),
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
    required this.onSaveAndPersist,
  });

  final SalonWorkspaceState workspace;
  final Future<bool> Function(SalonWorkspaceState previous) onSaveAndPersist;

  @override
  State<_SalonHoursEditPage> createState() => _SalonHoursEditPageState();
}

class _SalonHoursEditPageState extends State<_SalonHoursEditPage> {
  static const List<String> _times = <String>[
    '06:00',
    '06:30',
    '07:00',
    '07:30',
    '08:00',
    '08:30',
    '09:00',
    '09:30',
    '10:00',
    '10:30',
    '11:00',
    '11:30',
    '12:00',
    '12:30',
    '13:00',
    '13:30',
    '14:00',
    '14:30',
    '15:00',
    '15:30',
    '16:00',
    '16:30',
    '17:00',
    '17:30',
    '18:00',
    '18:30',
    '19:00',
    '19:30',
    '20:00',
    '20:30',
    '21:00',
    '21:30',
    '22:00',
  ];

  late List<SalonDayHours> _draftHours;
  String? _validationError;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _draftHours = List<SalonDayHours>.from(widget.workspace.operatingHours);
  }

  Future<void> _save() async {
    for (final day in _draftHours) {
      if (day.isOpen && day.openMinutes >= day.closeMinutes) {
        setState(() {
          _validationError =
              '${day.dayLabel}: opening time (${day.openTime}) must be earlier than closing time (${day.closeTime}).';
        });
        return;
      }
    }

    final previous = widget.workspace.snapshot();
    setState(() {
      _validationError = null;
      _isSaving = true;
    });
    widget.workspace.operatingHours = _draftHours;

    final ok = await widget.onSaveAndPersist(previous);
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save operating hours right now. Changes reverted.'),
        ),
      );
      return;
    }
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
                              _validationError = null;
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
                              key: Key('salon_hours_open_$i'),
                              initialValue: _times.contains(_draftHours[i].openTime)
                                  ? _draftHours[i].openTime
                                  : _times.first,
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
                                    _validationError = null;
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
                              key: Key('salon_hours_close_$i'),
                              initialValue:
                                  _times.contains(_draftHours[i].closeTime)
                                      ? _draftHours[i].closeTime
                                      : _times.last,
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
                                    _validationError = null;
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
            if (_validationError != null) ...<Widget>[
              const SizedBox(height: 6),
              Text(
                _validationError!,
                key: const Key('salon_hours_error_text'),
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.errorTerracotta,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
            const SizedBox(height: 10),
            ElevatedButton(
              key: const Key('salon_save_hours_button'),
              onPressed: _isSaving ? null : _save,
              child: Text(_isSaving ? 'Saving...' : 'Save Operating Hours'),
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
    required this.portalService,
    required this.onSaveAndPersist,
  });

  final SalonWorkspaceState workspace;
  final SalonPartnerPortalService portalService;
  final Future<bool> Function(SalonWorkspaceState previous) onSaveAndPersist;

  @override
  State<_SalonChairsEditPage> createState() => _SalonChairsEditPageState();
}

class _SalonChairsEditPageState extends State<_SalonChairsEditPage> {
  late int _totalChairs;
  late int _abeChairs;
  late final TextEditingController _rateController;
  late final TextEditingController _houseNoteController;
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    _totalChairs = widget.workspace.totalChairs;
    _abeChairs = widget.workspace.abeAllocatedChairs;
    _rateController = TextEditingController(
      text: '${widget.workspace.halfHourChairRateZar}',
    );
    _houseNoteController =
        TextEditingController(text: widget.workspace.houseNote);
  }

  @override
  void dispose() {
    _rateController.dispose();
    _houseNoteController.dispose();
    super.dispose();
  }

  int get _previewHourlyCents {
    final parsedHalfHourZar = int.tryParse(_rateController.text.trim()) ??
        widget.workspace.halfHourChairRateZar;
    return (parsedHalfHourZar * 200).clamp(0, BrandConfig.maxHourlyChairRateCents);
  }

  Future<void> _save() async {
    final parsedHalfHourZar = int.tryParse(_rateController.text.trim());
    if (parsedHalfHourZar == null ||
        parsedHalfHourZar < 0 ||
        parsedHalfHourZar * 200 > BrandConfig.maxHourlyChairRateCents) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Enter a valid chair rate between R0 and R${BrandConfig.maxHourlyChairRateCents ~/ 200} per 30 min.',
          ),
        ),
      );
      return;
    }

    final previous = widget.workspace.snapshot();
    setState(() => _isSaving = true);
    widget.workspace.totalChairs = _totalChairs;
    widget.workspace.abeAllocatedChairs = _abeChairs;
    if (!widget.workspace.isVerified) {
      widget.workspace.hourlyChairRateCents = parsedHalfHourZar * 200;
    }
    widget.workspace.houseNote = _houseNoteController.text.trim();

    final ok = await widget.onSaveAndPersist(previous);
    if (!mounted) return;
    setState(() => _isSaving = false);

    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not save chair settings right now. Changes reverted.'),
        ),
      );
      return;
    }
    Navigator.of(context).pop();
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Chair settings saved.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final isVerified = widget.workspace.isVerified;
    final previewCents = _previewHourlyCents;
    final fee90Cents = widget.portalService.calculateProRatedChairFeeCents(
      hourlyChairRateCents: previewCents,
      durationMinutes: 90,
    );
    final minLook90Zar = widget.portalService.minimumCompliantLookPriceZar(
      hourlyChairRateCents: previewCents,
      durationMinutes: 90,
    );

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
                    controller: _rateController,
                    enabled: !isVerified,
                    keyboardType: TextInputType.number,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                      labelText: 'Chair-Use Rate (ZAR per 30 min)',
                      prefixText: 'R ',
                      suffixText: '/30 min',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Container(
                    key: const Key('salon_chair_cap_preview'),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: BrandConfig.blushSoft,
                      borderRadius:
                          BorderRadius.circular(BrandConfig.inputRadius),
                      border: Border.all(color: BrandConfig.borderWarm),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          isVerified
                              ? 'Verified chair rate is locked (contact Glossit Admin to request changes).'
                              : 'Recommended guide: R30 - R48 per 30 min (e.g. 90-min slot = 3 blocks).',
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.espresso,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '90-min slot fee: R${(fee90Cents / 100).toStringAsFixed(0)} • 35% cap requires looks >= R$minLook90Zar • Host salons keep 100% of direct upsells.',
                          style: textTheme.bodySmall?.copyWith(
                            color: BrandConfig.textMuted,
                          ),
                        ),
                      ],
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
                    onPressed: _isSaving ? null : _save,
                    child: Text(_isSaving ? 'Saving...' : 'Save Changes'),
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
