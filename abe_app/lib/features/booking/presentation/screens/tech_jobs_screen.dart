import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../calendar/domain/models/calendar_models.dart';
import 'client_bookings_screen.dart';

/// Unified Nail Tech Calendar & Appointments tab.
///
/// Combines a 7-day calendar strip, 1-tap full-day or time-window blockouts
/// (synced with the shared slot engine), and the day's confirmed bookings
/// with Session PIN start, live-camera completion, and 3-strike cancellation.
class TechJobsScreen extends StatefulWidget {
  const TechJobsScreen({
    super.key,
    required this.bookings,
    required this.onStartAppointment,
    required this.onCompleteAppointment,
    required this.onTechCancelBooking,
    this.cancellationsLast90Days = 0,
    this.artistCompletedBookingsCount =
        BrandConfig.foundingArtistFreeBookingsLimit,
    this.schedule,
    this.onScheduleChanged,
    this.appBarActions,
  });

  final List<ActiveBookingSummary> bookings;
  final void Function(ActiveBookingSummary booking) onStartAppointment;
  final void Function(ActiveBookingSummary booking) onCompleteAppointment;
  final void Function(ActiveBookingSummary booking) onTechCancelBooking;
  final int cancellationsLast90Days;
  final int artistCompletedBookingsCount;
  final TechAvailabilitySchedule? schedule;
  final ValueChanged<TechAvailabilitySchedule>? onScheduleChanged;
  final List<Widget>? appBarActions;

  @override
  State<TechJobsScreen> createState() => _TechJobsScreenState();
}

class _TechJobsScreenState extends State<TechJobsScreen> {
  late DateTime _selectedDate;
  late DateTime _stripStartDate;
  final Set<String> _blockedFullDays = <String>{};
  final Map<String, List<String>> _blockedTimeWindowsByDay =
      <String, List<String>>{};

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedDate = DateTime(now.year, now.month, now.day);
    _stripStartDate = _selectedDate;
    _hydrateFromSchedule(widget.schedule);
  }

  @override
  void didUpdateWidget(covariant TechJobsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.schedule != widget.schedule) {
      _hydrateFromSchedule(widget.schedule);
    }
  }

  void _hydrateFromSchedule(TechAvailabilitySchedule? schedule) {
    _blockedFullDays.clear();
    _blockedTimeWindowsByDay.clear();
    if (schedule == null) return;
    for (final entry in schedule.blockedWindowsByDate.entries) {
      final dateKey = entry.key;
      for (final range in entry.value) {
        if (range.startMinutes == 0 && range.endMinutes == 1440) {
          _blockedFullDays.add(dateKey);
        } else {
          _blockedTimeWindowsByDay
              .putIfAbsent(dateKey, () => <String>[])
              .add(range.formatRange());
        }
      }
    }
  }

  static int? _parseMinutesOfDay(String hhmm) {
    final parts = hhmm.trim().split(':');
    if (parts.length != 2) return null;
    final h = int.tryParse(parts[0]);
    final m = int.tryParse(parts[1]);
    if (h == null || m == null) return null;
    return h * 60 + m;
  }

  void _emitScheduleChange() {
    final callback = widget.onScheduleChanged;
    if (callback == null) return;
    final nextMap = <String, List<TimeRange>>{};
    for (final dateKey in _blockedFullDays) {
      nextMap[dateKey] = <TimeRange>[
        TimeRange(startMinutes: 0, endMinutes: 1440),
      ];
    }
    for (final entry in _blockedTimeWindowsByDay.entries) {
      if (_blockedFullDays.contains(entry.key)) continue;
      final ranges = <TimeRange>[];
      for (final window in entry.value) {
        final parts = window.split(' - ');
        if (parts.length != 2) continue;
        final start = _parseMinutesOfDay(parts[0]);
        final end = _parseMinutesOfDay(parts[1]);
        if (start != null && end != null && start < end) {
          ranges.add(TimeRange(startMinutes: start, endMinutes: end));
        }
      }
      if (ranges.isNotEmpty) {
        nextMap[entry.key] = ranges;
      }
    }
    final techId = widget.schedule?.techId ??
        (widget.bookings.isNotEmpty
            ? widget.bookings.first.techId
            : 'tech_local');
    final baseSchedule =
        widget.schedule ?? TechAvailabilitySchedule.defaultStudio(techId: techId);
    callback(baseSchedule.copyWith(blockedWindowsByDate: nextMap));
  }

  static bool _isSameDay(DateTime a, DateTime b) {
    return a.year == b.year && a.month == b.month && a.day == b.day;
  }

  static DateTime? _bookingLocalDate(ActiveBookingSummary booking) {
    if (booking.scheduledAtUtc != null) {
      return booking.scheduledAtUtc!.toLocal();
    }
    final match = RegExp(r'^(\d{4})-(\d{2})-(\d{2})')
        .firstMatch(booking.scheduledLabel.trim());
    if (match != null) {
      final y = int.tryParse(match.group(1)!);
      final m = int.tryParse(match.group(2)!);
      final d = int.tryParse(match.group(3)!);
      if (y != null && m != null && d != null) {
        return DateTime(y, m, d);
      }
    }
    return null;
  }

  static bool _bookingMatchesDate(
    ActiveBookingSummary booking,
    DateTime targetDate,
  ) {
    final local = _bookingLocalDate(booking);
    if (local == null) {
      return _isSameDay(targetDate, DateTime.now());
    }
    return _isSameDay(local, targetDate);
  }

  static String _dateKey(DateTime date) {
    return TechAvailabilitySchedule.dateKey(date);
  }

  bool get _isSelectedToday {
    final now = DateTime.now();
    return _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;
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

  void _openBlockTimeWindowSheet() {
    String startLabel = '13:00';
    String endLabel = '14:00';
    const timeOptions = <String>[
      '08:00',
      '09:00',
      '10:00',
      '11:00',
      '12:00',
      '13:00',
      '14:00',
      '15:00',
      '16:00',
      '17:00',
      '18:00',
      '19:00',
    ];

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BrandConfig.bgCream,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (context, setSheetState) {
            final startMinutes = _parseMinutesOfDay(startLabel) ?? 0;
            final endMinutes = _parseMinutesOfDay(endLabel) ?? 0;
            final isValidRange = startMinutes < endMinutes;

            return SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    Text(
                      'Block a Time Window',
                      style: Theme.of(sheetContext).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Clients will not be offered any slots that overlap this window (including longer bookings with extras).',
                      style: Theme.of(sheetContext)
                          .textTheme
                          .bodySmall
                          ?.copyWith(color: BrandConfig.textMuted),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            key: const Key('block_window_start_dropdown'),
                            initialValue: startLabel,
                            decoration: const InputDecoration(labelText: 'From'),
                            items: timeOptions
                                .map(
                                  (t) => DropdownMenuItem<String>(
                                    value: t,
                                    child: Text(t),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setSheetState(() => startLabel = v);
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            key: const Key('block_window_end_dropdown'),
                            initialValue: endLabel,
                            decoration: const InputDecoration(labelText: 'To'),
                            items: timeOptions
                                .map(
                                  (t) => DropdownMenuItem<String>(
                                    value: t,
                                    child: Text(t),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) {
                                setSheetState(() => endLabel = v);
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    if (!isValidRange) ...<Widget>[
                      const SizedBox(height: 10),
                      Text(
                        'End time must be after start time.',
                        key: const Key('block_window_error'),
                        style: Theme.of(sheetContext)
                            .textTheme
                            .bodySmall
                            ?.copyWith(
                              color: BrandConfig.errorTerracotta,
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ],
                    const SizedBox(height: 18),
                    ElevatedButton(
                      key: const Key('save_blockout_button'),
                      onPressed: isValidRange
                          ? () {
                              final key = _dateKey(_selectedDate);
                              setState(() {
                                final list =
                                    _blockedTimeWindowsByDay.putIfAbsent(
                                  key,
                                  () => <String>[],
                                );
                                final label = '$startLabel - $endLabel';
                                if (!list.contains(label)) {
                                  list.add(label);
                                }
                              });
                              _emitScheduleChange();
                              Navigator.of(sheetContext).pop();
                            }
                          : null,
                      child: const Text('Save Blockout'),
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

  Future<void> _confirmTechCancel(ActiveBookingSummary booking) async {
    final int used = widget.cancellationsLast90Days;
    final bool overLimit = used >= 3;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return AlertDialog(
          backgroundColor: BrandConfig.surfaceCard,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
          ),
          title: const Text('Cancel this booking?'),
          content: Text(
            overLimit
                ? 'You have already used all 3 free cancellations in the last 90 days. Cancelling again may affect your artist tier and account standing.'
                : 'Are you sure you want to cancel ${booking.clientName}\'s appointment? You have used $used of 3 free cancellations in the last 90 days.',
          ),
          actions: <Widget>[
            TextButton(
              onPressed: () => Navigator.of(dialogContext).pop(false),
              child: const Text('Keep Booking'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.of(dialogContext).pop(true),
              child: const Text('Yes, Cancel'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      widget.onTechCancelBooking(booking);
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final selectedKey = _dateKey(_selectedDate);
    final bool isDayBlocked = _blockedFullDays.contains(selectedKey);
    final List<String> blockedWindows =
        _blockedTimeWindowsByDay[selectedKey] ?? const <String>[];
    final List<ActiveBookingSummary> dayBookings = widget.bookings
        .where((b) => _bookingMatchesDate(b, _selectedDate))
        .toList(growable: false);
    final stripDates = List<DateTime>.generate(
      30,
      (index) => _stripStartDate.add(Duration(days: index)),
    );

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        title: const Text('Calendar'),
        actions: widget.appBarActions,
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 28),
          children: <Widget>[
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: <Widget>[
                Text(
                  '${_shortMonth(_selectedDate.month)} ${_selectedDate.year}',
                  style: textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                OutlinedButton.icon(
                  key: const Key('tech_cal_pick_date_button'),
                  onPressed: _pickAnyDate,
                  icon: const Icon(Icons.calendar_today_outlined, size: 16),
                  label: const Text('Pick Date'),
                ),
              ],
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 82,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: stripDates.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final date = stripDates[index];
                  final key = _dateKey(date);
                  final isSelected = key == selectedKey;
                  final isBlocked = _blockedFullDays.contains(key);
                  final hasBooking =
                      widget.bookings.any((b) => _bookingMatchesDate(b, date));

                  return GestureDetector(
                    key: Key('tech_cal_day_$index'),
                    onTap: () => setState(() => _selectedDate = date),
                    child: Container(
                      width: 66,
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
                                  : isBlocked
                                      ? BrandConfig.errorTerracotta
                                      : hasBooking
                                          ? BrandConfig.sageSuccess
                                          : BrandConfig.borderWarm,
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
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: <Widget>[
                FilterChip(
                  key: const Key('tech_cal_block_full_day'),
                  label: Text(isDayBlocked ? 'Day Blocked' : 'Block Full Day'),
                  selected: isDayBlocked,
                  selectedColor: BrandConfig.errorSoft,
                  onSelected: (selected) {
                    setState(() {
                      if (selected) {
                        _blockedFullDays.add(selectedKey);
                      } else {
                        _blockedFullDays.remove(selectedKey);
                      }
                    });
                    _emitScheduleChange();
                  },
                ),
                ActionChip(
                  key: const Key('tech_cal_block_window'),
                  avatar: const Icon(Icons.schedule_outlined, size: 16),
                  label: const Text('Block Time Window'),
                  onPressed: _openBlockTimeWindowSheet,
                ),
              ],
            ),
            if (blockedWindows.isNotEmpty) ...<Widget>[
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 6,
                children: blockedWindows.map((window) {
                  return InputChip(
                    label: Text('Blocked: $window'),
                    onDeleted: () {
                      setState(() {
                        _blockedTimeWindowsByDay[selectedKey]?.remove(window);
                      });
                      _emitScheduleChange();
                    },
                  );
                }).toList(),
              ),
            ],
            const SizedBox(height: 18),
            Text(
              _isSelectedToday
                  ? "Today's Bookings"
                  : 'Bookings for ${_shortWeekday(_selectedDate.weekday)}, ${_selectedDate.day} ${_shortMonth(_selectedDate.month)}',
              style: textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            if (isDayBlocked)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Text(
                  'You have blocked this full day. Clients cannot book you on this date.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: BrandConfig.textMuted,
                  ),
                ),
              )
            else if (dayBookings.isEmpty)
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: BrandConfig.surfaceCard,
                  borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
                  border: Border.all(color: BrandConfig.borderWarm),
                ),
                child: Text(
                  'No bookings scheduled for this day yet.',
                  textAlign: TextAlign.center,
                  style: textTheme.bodyMedium?.copyWith(
                    color: BrandConfig.textMuted,
                  ),
                ),
              )
            else
              for (final booking in dayBookings) ...<Widget>[
                _TechJobCard(
                  booking: booking,
                  artistCompletedBookingsCount:
                      widget.artistCompletedBookingsCount,
                  onStart: () => widget.onStartAppointment(booking),
                  onComplete: () => widget.onCompleteAppointment(booking),
                  onTechCancel: () => _confirmTechCancel(booking),
                ),
                const SizedBox(height: 14),
              ],
          ],
        ),
      ),
    );
  }
}

class _TechJobCard extends StatelessWidget {
  const _TechJobCard({
    required this.booking,
    required this.artistCompletedBookingsCount,
    required this.onStart,
    required this.onComplete,
    required this.onTechCancel,
  });

  final ActiveBookingSummary booking;
  final int artistCompletedBookingsCount;
  final VoidCallback onStart;
  final VoidCallback onComplete;
  final VoidCallback onTechCancel;

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bool isFoundingZeroFee = artistCompletedBookingsCount <
        BrandConfig.foundingArtistFreeBookingsLimit;
    final int platformFeeZar = isFoundingZeroFee
        ? 0
        : (booking.totalPriceZar * BrandConfig.platformFeeRate).round();
    final int chairFeeZar = booking.isPartnerChair ? booking.chairFeeZar : 0;
    final int netEarningsZar =
        (booking.totalPriceZar - platformFeeZar - chairFeeZar)
            .clamp(0, booking.totalPriceZar);
    final bool isConfirmed = booking.stage == BookingLifecycleStage.confirmed;
    final bool isInProgress = booking.stage == BookingLifecycleStage.inProgress;
    final bool isCompleted = booking.stage == BookingLifecycleStage.completed;

    return Container(
      key: Key('tech_job_card_${booking.bookingId}'),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 6,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: isCompleted
                      ? BrandConfig.sageSoft
                      : BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
                ),
                child: Text(
                  booking.stage.label,
                  style: textTheme.labelMedium?.copyWith(
                    color: isCompleted
                        ? BrandConfig.sageSuccess
                        : BrandConfig.roseDark,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
              Text(
                'Net R$netEarningsZar',
                style: textTheme.titleSmall?.copyWith(
                  color: BrandConfig.sageSuccess,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            booking.lookTitle,
            style: textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          Text(
            'Client: ${booking.clientName} • ${booking.scheduledLabel}',
            style: textTheme.bodySmall?.copyWith(
              color: BrandConfig.textMuted,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            '${booking.venueName} • ${BrandConfig.formatDuration(booking.durationMinutes)}',
            style: textTheme.bodySmall?.copyWith(color: BrandConfig.espresso),
          ),
          const SizedBox(height: 10),
          Container(
            key: Key('tech_job_ledger_${booking.bookingId}'),
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: BrandConfig.bgCream,
              borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
              border: Border.all(color: BrandConfig.borderWarm),
            ),
            child: Column(
              children: <Widget>[
                _ledgerRow(
                  textTheme,
                  label: 'Gross',
                  value: 'R${booking.totalPriceZar}',
                ),
                const SizedBox(height: 4),
                _ledgerRow(
                  textTheme,
                  label: isFoundingZeroFee
                      ? 'Platform Fee (0% Founding)'
                      : 'Platform Fee (15%)',
                  value: platformFeeZar == 0 ? 'R0' : '-R$platformFeeZar',
                ),
                if (booking.isPartnerChair) ...<Widget>[
                  const SizedBox(height: 4),
                  _ledgerRow(
                    textTheme,
                    label: 'Salon Chair Fee',
                    value: chairFeeZar == 0 ? 'R0' : '-R$chairFeeZar',
                  ),
                ],
                const Divider(height: 12, color: BrandConfig.borderWarm),
                _ledgerRow(
                  textTheme,
                  label: 'Artist Net',
                  value: 'R$netEarningsZar',
                  isBold: true,
                ),
              ],
            ),
          ),
          if (booking.isPartnerChair && isConfirmed) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: BrandConfig.champagneSoft,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: BrandConfig.champagne),
              ),
              child: Text(
                'Partner Chair Prep: Arrive 15 mins early to set up your kit.'
                '${booking.salonHouseNote != null ? ' House note: ${booking.salonHouseNote}' : ''}',
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                  fontSize: 12,
                ),
              ),
            ),
          ],
          const SizedBox(height: 14),
          if (isConfirmed) ...<Widget>[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: Key('tech_start_job_${booking.bookingId}'),
                onPressed: onStart,
                icon: const Icon(Icons.lock_open_rounded, size: 18),
                label: const Text('Start Appointment'),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: onTechCancel,
                icon: const Icon(Icons.event_busy_outlined, size: 18),
                label: const Text('Cancel Booking'),
              ),
            ),
          ] else if (isInProgress) ...<Widget>[
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                key: Key('tech_complete_job_${booking.bookingId}'),
                onPressed: onComplete,
                icon: const Icon(Icons.camera_alt_outlined, size: 18),
                label: const Text('Complete Booking'),
              ),
            ),
          ] else if (booking.statusNote != null) ...<Widget>[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandConfig.bgCream,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: BrandConfig.borderWarm),
              ),
              child: Text(
                booking.statusNote!,
                style: textTheme.bodySmall?.copyWith(
                  color: BrandConfig.espresso,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _ledgerRow(
    TextTheme textTheme, {
    required String label,
    required String value,
    bool isBold = false,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Expanded(
          child: Text(
            label,
            style: textTheme.bodySmall?.copyWith(
              color: isBold ? BrandConfig.espresso : BrandConfig.textMuted,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ),
        Text(
          value,
          style: textTheme.bodySmall?.copyWith(
            color: isBold ? BrandConfig.sageSuccess : BrandConfig.espresso,
            fontWeight: FontWeight.w700,
          ),
        ),
      ],
    );
  }
}
