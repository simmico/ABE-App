import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../domain/models/calendar_models.dart';
import '../../domain/services/slot_generator_service.dart';

/// Bottom-sheet / modal picker allowing clients to select an open date and
/// duration-aware appointment slot for their chosen Visual Contract.
class ClientSlotPickerSheet extends StatefulWidget {
  const ClientSlotPickerSheet({
    super.key,
    required this.schedule,
    required this.totalServiceDurationMinutes,
    this.baseServiceDurationMinutes,
    this.existingBookings = const <ExistingCalendarBooking>[],
    this.availableVenues = const <String>[],
    this.venueDistancesKm = const <String, double>{},
    this.initialDate,
    this.now,
    this.daysToShow = 7,
    this.slotGenerator = const SlotGeneratorService(),
    required this.onSlotConfirmed,
    this.onSlotAndVenueConfirmed,
    this.onAdjustExtras,
  });

  final TechAvailabilitySchedule schedule;
  final int totalServiceDurationMinutes;
  final int? baseServiceDurationMinutes;
  final List<ExistingCalendarBooking> existingBookings;
  final List<String> availableVenues;
  final Map<String, double> venueDistancesKm;
  final DateTime? initialDate;
  final DateTime? now;
  final int daysToShow;
  final SlotGeneratorService slotGenerator;
  final ValueChanged<AppointmentSlot> onSlotConfirmed;
  final void Function(AppointmentSlot slot, String venueName)?
      onSlotAndVenueConfirmed;
  final VoidCallback? onAdjustExtras;

  @override
  State<ClientSlotPickerSheet> createState() => _ClientSlotPickerSheetState();
}

class _ClientSlotPickerSheetState extends State<ClientSlotPickerSheet> {
  late final List<DateTime> _dates;
  late DateTime _selectedDate;
  AppointmentSlot? _selectedSlot;
  String? _selectedVenue;

  @override
  void initState() {
    super.initState();
    final base = widget.initialDate ?? widget.now ?? DateTime.now();
    final startDay = DateTime(base.year, base.month, base.day);
    _dates = List<DateTime>.generate(
      widget.daysToShow,
      (index) => startDay.add(Duration(days: index)),
    );
    _selectedDate = _dates.first;
    for (final date in _dates) {
      if (_slotsForDate(date).isNotEmpty) {
        _selectedDate = date;
        break;
      }
    }
  }

  List<AppointmentSlot> _slotsForDate(DateTime date, {int? overrideDuration}) {
    return widget.slotGenerator.generateAvailableSlots(
      schedule: widget.schedule,
      date: date,
      totalServiceDurationMinutes:
          overrideDuration ?? widget.totalServiceDurationMinutes,
      existingBookings: widget.existingBookings,
      now: widget.now,
    );
  }

  DateTime? _findNextAvailableDateAfter(DateTime current) {
    for (final date in _dates) {
      if (date.isAfter(current) && _slotsForDate(date).isNotEmpty) {
        return date;
      }
    }
    return null;
  }

  double _estimatedDistanceKm(String venueName) {
    final explicit = widget.venueDistancesKm[venueName];
    if (explicit != null) return explicit;
    final lower = venueName.toLowerCase();
    if (lower.contains('sea point')) return 2.1;
    if (lower.contains('claremont') || lower.contains('cavendish')) return 7.2;
    if (lower.contains('century')) return 9.4;
    if (lower.contains('rosebank')) return 1.8;
    if (lower.contains('sandton')) return 4.3;
    if (lower.contains('melville')) return 5.1;
    return 3.5;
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

  List<String> _openVenuesForSlot(AppointmentSlot slot) {
    if (widget.availableVenues.isEmpty) return const <String>[];
    if (widget.availableVenues.length == 1) return widget.availableVenues;
    // Simulate per-slot chair availability: afternoon slots rotate backup venues cleanly.
    if (slot.startTime.hour >= 14 && widget.availableVenues.length > 1) {
      return widget.availableVenues.sublist(1);
    }
    return widget.availableVenues;
  }

  @override
  Widget build(BuildContext context) {
    final openSlots = _slotsForDate(_selectedDate);
    final openVenues = _selectedSlot == null
        ? const <String>[]
        : _openVenuesForSlot(_selectedSlot!);

    return Container(
      decoration: const BoxDecoration(
        color: BrandConfig.bgCream,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  decoration: BoxDecoration(
                    color: BrandConfig.borderWarm,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Choose Your Chair Time',
                style: Theme.of(context).textTheme.headlineSmall,
              ),
              const SizedBox(height: 6),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  color: BrandConfig.blushSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Est. ${BrandConfig.formatDuration(widget.totalServiceDurationMinutes)} appointment',
                  style: Theme.of(context).textTheme.labelMedium?.copyWith(
                        color: BrandConfig.roseDark,
                        fontWeight: FontWeight.w700,
                      ),
                ),
              ),
              const SizedBox(height: 16),
              SizedBox(
                height: 86,
                child: ListView.separated(
                  scrollDirection: Axis.horizontal,
                  itemCount: _dates.length,
                  separatorBuilder: (_, _) => const SizedBox(width: 8),
                  itemBuilder: (context, index) {
                    final date = _dates[index];
                    final isSelected = date == _selectedDate;
                    final hasOpen = _slotsForDate(date).isNotEmpty;

                    return GestureDetector(
                      key: Key('date_chip_${TechAvailabilitySchedule.dateKey(date)}'),
                      onTap: () {
                        setState(() {
                          _selectedDate = date;
                          _selectedSlot = null;
                        });
                      },
                      child: Container(
                        width: 68,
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
                              style: Theme.of(context)
                                  .textTheme
                                  .labelSmall
                                  ?.copyWith(
                                    color: isSelected
                                        ? BrandConfig.surfaceCard
                                        : BrandConfig.textMuted,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                            const SizedBox(height: 2),
                            Text(
                              '${date.day} ${_shortMonth(date.month)}',
                              style: Theme.of(context)
                                  .textTheme
                                  .labelMedium
                                  ?.copyWith(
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
                                    : (hasOpen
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
              const SizedBox(height: 18),
              if (openSlots.isEmpty)
                _buildNoSlotsCard(context)
              else
                ConstrainedBox(
                  constraints: const BoxConstraints(maxHeight: 220),
                  child: SingleChildScrollView(
                    child: Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: openSlots.map((slot) {
                        final isSelected = _selectedSlot == slot;
                        return ChoiceChip(
                          key: Key('slot_chip_${slot.formattedStartTime}'),
                          label: Text(slot.formattedStartTime),
                          selected: isSelected,
                          selectedColor: BrandConfig.rosePrimary,
                          backgroundColor: BrandConfig.surfaceCard,
                          labelStyle: TextStyle(
                            fontFamily: BrandConfig.bodyFontFamily,
                            fontWeight: FontWeight.w700,
                            color: isSelected
                                ? BrandConfig.surfaceCard
                                : BrandConfig.espresso,
                          ),
                          onSelected: (_) {
                            setState(() {
                              _selectedSlot = slot;
                              final venues = _openVenuesForSlot(slot);
                              _selectedVenue =
                                  venues.isNotEmpty ? venues.first : null;
                            });
                          },
                        );
                      }).toList(),
                    ),
                  ),
                ),
              if (_selectedSlot != null && openVenues.isNotEmpty) ...<Widget>[
                const SizedBox(height: 16),
                Text(
                  'Open Verified Venues at ${_selectedSlot!.formattedStartTime}',
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: openVenues.map((venue) {
                    final selected = _selectedVenue == venue;
                    final distKm = _estimatedDistanceKm(venue);
                    final distLabel = distKm < 10
                        ? '~${distKm.toStringAsFixed(1)} km'
                        : '~${distKm.round()} km';
                    return ChoiceChip(
                      key: Key('slot_venue_${venue.hashCode}'),
                      avatar: Icon(
                        Icons.storefront_outlined,
                        size: 16,
                        color: selected
                            ? BrandConfig.surfaceCard
                            : BrandConfig.sageSuccess,
                      ),
                      label: Text('$venue ($distLabel)'),
                      selected: selected,
                      selectedColor: BrandConfig.espresso,
                      backgroundColor: BrandConfig.surfaceCard,
                      labelStyle: TextStyle(
                        fontFamily: BrandConfig.bodyFontFamily,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: selected
                            ? BrandConfig.surfaceCard
                            : BrandConfig.espresso,
                      ),
                      onSelected: (_) => setState(() => _selectedVenue = venue),
                    );
                  }).toList(growable: false),
                ),
              ],
              const SizedBox(height: 18),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  key: const Key('confirm_slot_button'),
                  onPressed: _selectedSlot == null
                      ? null
                      : () {
                          final slot = _selectedSlot!;
                          if (widget.onSlotAndVenueConfirmed != null &&
                              _selectedVenue != null) {
                            widget.onSlotAndVenueConfirmed!(
                              slot,
                              _selectedVenue!,
                            );
                          }
                          widget.onSlotConfirmed(slot);
                        },
                  child: Text(
                    _selectedSlot == null
                        ? 'Select a Time Slot'
                        : 'Confirm ${_selectedSlot!.formattedRange}',
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNoSlotsCard(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final nextDate = _findNextAvailableDateAfter(_selectedDate);
    final bool hasExtras = widget.baseServiceDurationMinutes != null &&
        widget.totalServiceDurationMinutes > widget.baseServiceDurationMinutes!;
    final List<AppointmentSlot> baseOnlySlots = hasExtras
        ? _slotsForDate(
            _selectedDate,
            overrideDuration: widget.baseServiceDurationMinutes,
          )
        : const <AppointmentSlot>[];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'No ${BrandConfig.formatDuration(widget.totalServiceDurationMinutes)} openings left on ${_shortWeekday(_selectedDate.weekday)}, ${_selectedDate.day} ${_shortMonth(_selectedDate.month)}.',
            textAlign: TextAlign.center,
            style: textTheme.bodyMedium?.copyWith(
              color: BrandConfig.espresso,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (nextDate != null) ...<Widget>[
            const SizedBox(height: 10),
            OutlinedButton.icon(
              key: const Key('slot_jump_next_available_date'),
              onPressed: () {
                setState(() {
                  _selectedDate = nextDate;
                  _selectedSlot = null;
                });
              },
              icon: const Icon(Icons.event_available_outlined, size: 18),
              label: Text(
                'Next available: ${_shortWeekday(nextDate.weekday)}, ${nextDate.day} ${_shortMonth(nextDate.month)}',
              ),
            ),
          ],
          if (baseOnlySlots.isNotEmpty) ...<Widget>[
            const SizedBox(height: 10),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: BrandConfig.blushSoft,
                borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: <Widget>[
                  Text(
                    'Need it sooner? Removing your optional extras opens up ${baseOnlySlots.length} shorter ${baseOnlySlots.length == 1 ? 'slot' : 'slots'} on this day.',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.espresso,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (widget.onAdjustExtras != null) ...<Widget>[
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        key: const Key('slot_adjust_extras_button'),
                        onPressed: widget.onAdjustExtras,
                        child: const Text('Adjust optional extras'),
                      ),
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
