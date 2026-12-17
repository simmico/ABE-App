import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../calendar/domain/models/calendar_models.dart';
import '../../../calendar/presentation/widgets/client_slot_picker_sheet.dart';
import '../../../portfolio/domain/models/visual_contract_item.dart';
import '../../domain/models/booking_modifier.dart';
import '../../domain/models/booking_venue_models.dart';
import '../../domain/services/booking_calculator_service.dart';

/// Look Detail & Dynamic Modifier Booking Screen.
///
/// Displays the selected [VisualContractItem], verified commercial salon details,
/// tactile modifier toggles and per-nail steppers (*Soak-Off / Removal*,
/// *Extra Length*, *Single Nail Repair*), promo/courtesy voucher validation,
/// and an animated sticky bottom bar showing live **Total Price (`R...`)**
/// and **Total Duration (`... mins`)**.
class VisualContractDetailScreen extends StatefulWidget {
  const VisualContractDetailScreen({
    super.key,
    required this.contract,
    this.artistLooks,
    this.allArtistLooks,
    this.activeFilterLabel,
    this.onActiveContractChanged,
    this.calculatorService = const BookingCalculatorService(),
    this.customModifiers,
    this.techSchedule,
    this.approvedVenues = const <String>[],
    this.chairFeeCents = 0,
    this.partnerChairSlot,
    this.artistCompletedBookingsCount = 3,
    this.onConfirmBooking,
    this.onConfirmBookingWithSlot,
    this.onBack,
  });

  final VisualContractItem contract;
  final List<VisualContractItem>? artistLooks;
  final List<VisualContractItem>? allArtistLooks;
  final String? activeFilterLabel;
  final ValueChanged<VisualContractItem>? onActiveContractChanged;
  final BookingCalculatorService calculatorService;
  final List<BookingModifier>? customModifiers;
  final TechAvailabilitySchedule? techSchedule;
  final List<String> approvedVenues;
  final int chairFeeCents;
  final PartnerSalonChairSlot? partnerChairSlot;
  final int artistCompletedBookingsCount;
  final void Function(BookingPriceQuote quote)? onConfirmBooking;
  final void Function(
    BookingPriceQuote quote,
    AppointmentSlot slot,
    String venueName,
  )? onConfirmBookingWithSlot;
  final VoidCallback? onBack;

  @override
  State<VisualContractDetailScreen> createState() =>
      _VisualContractDetailScreenState();
}

class _VisualContractDetailScreenState
    extends State<VisualContractDetailScreen> {
  late List<BookingModifier> _modifiers;
  final Map<String, int> _selectedQuantities = <String, int>{};
  late PageController _lookPageController;
  bool _isFilterCleared = false;
  int _activeLookIndex = 0;

  List<VisualContractItem> get _filteredLooks {
    final provided = widget.artistLooks;
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    return <VisualContractItem>[widget.contract];
  }

  List<VisualContractItem> get _unfilteredLooks {
    final provided = widget.allArtistLooks;
    if (provided != null && provided.isNotEmpty) {
      return provided;
    }
    return _filteredLooks;
  }

  List<VisualContractItem> get _visibleLooks =>
      _isFilterCleared ? _unfilteredLooks : _filteredLooks;

  VisualContractItem get _activeContract {
    final looks = _visibleLooks;
    return looks[_activeLookIndex.clamp(0, looks.length - 1)];
  }

  @override
  void initState() {
    super.initState();
    final initialLooks = _visibleLooks;
    final foundIdx = initialLooks.indexWhere((l) => l.id == widget.contract.id);
    _activeLookIndex = foundIdx >= 0 ? foundIdx : 0;
    _lookPageController = PageController(
      initialPage: _activeLookIndex,
      viewportFraction: initialLooks.length > 1 ? 0.90 : 1.0,
    );
    _modifiers = widget.customModifiers ??
        widget.calculatorService.resolveModifiersForContract(_activeContract);
  }

  @override
  void dispose() {
    _lookPageController.dispose();
    super.dispose();
  }

  void _pruneSelectedQuantities() {
    final validById = <String, BookingModifier>{
      for (final mod in _modifiers) mod.id: mod,
    };
    _selectedQuantities.removeWhere((id, qty) => !validById.containsKey(id) || qty <= 0);
    for (final entry in _selectedQuantities.entries.toList()) {
      final mod = validById[entry.key]!;
      _selectedQuantities[entry.key] = entry.value.clamp(0, mod.maxQuantity);
    }
  }

  void _onLookSwiped(int newIndex) {
    setState(() {
      _activeLookIndex = newIndex;
      _modifiers = widget.customModifiers ??
          widget.calculatorService.resolveModifiersForContract(_activeContract);
      _pruneSelectedQuantities();
    });
    widget.onActiveContractChanged?.call(_activeContract);
  }

  void _clearActiveFilter() {
    final currentId = _activeContract.id;
    final fullLooks = _unfilteredLooks;
    final newIndex = fullLooks.indexWhere((l) => l.id == currentId);
    final resolvedIndex = newIndex >= 0 ? newIndex : 0;
    _lookPageController.dispose();
    setState(() {
      _isFilterCleared = true;
      _activeLookIndex = resolvedIndex;
      _lookPageController = PageController(
        initialPage: resolvedIndex,
        viewportFraction: fullLooks.length > 1 ? 0.90 : 1.0,
      );
      _modifiers = widget.customModifiers ??
          widget.calculatorService.resolveModifiersForContract(_activeContract);
      _pruneSelectedQuantities();
    });
    widget.onActiveContractChanged?.call(_activeContract);
  }

  BookingPriceQuote get _currentQuote {
    return widget.calculatorService.calculateQuote(
      contract: _activeContract,
      modifiers: _modifiers,
      selectedQuantities: _selectedQuantities,
      chairFeeCents: widget.chairFeeCents,
      partnerChairSlot: widget.partnerChairSlot,
      artistCompletedBookingsCount: widget.artistCompletedBookingsCount,
    );
  }

  void _toggleModifier(BookingModifier modifier) {
    setState(() {
      final current = _selectedQuantities[modifier.id] ?? 0;
      if (current > 0) {
        _selectedQuantities[modifier.id] = 0;
      } else {
        _selectedQuantities[modifier.id] = 1;
      }
    });
  }

  void _adjustModifierQuantity(BookingModifier modifier, int delta) {
    setState(() {
      final current = _selectedQuantities[modifier.id] ?? 0;
      final next = (current + delta).clamp(0, modifier.maxQuantity);
      _selectedQuantities[modifier.id] = next;
    });
  }

  void _handleConfirmTap(BookingPriceQuote quote) {
    widget.onActiveContractChanged?.call(_activeContract);
    if (widget.techSchedule != null && widget.onConfirmBookingWithSlot != null) {
      final venues = widget.approvedVenues.isNotEmpty
          ? widget.approvedVenues
          : <String>[_activeContract.venueName];
      showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        backgroundColor: Colors.transparent,
        builder: (sheetContext) {
          return ClientSlotPickerSheet(
            schedule: widget.techSchedule!,
            totalServiceDurationMinutes: quote.totalDurationMinutes,
            baseServiceDurationMinutes: _activeContract.baseDurationMinutes,
            availableVenues: venues,
            onAdjustExtras: () => Navigator.of(sheetContext).pop(),
            onSlotConfirmed: (_) {},
            onSlotAndVenueConfirmed: (slot, venueName) {
              Navigator.of(sheetContext).pop();
              widget.onConfirmBookingWithSlot!(quote, slot, venueName);
            },
          );
        },
      );
      return;
    }

    if (widget.onConfirmBooking != null) {
      widget.onConfirmBooking!(quote);
      return;
    }

    showModalBottomSheet<void>(
      context: context,
      backgroundColor: BrandConfig.surfaceCard,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) {
        final textTheme = Theme.of(sheetContext).textTheme;
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Container(
                      width: 36,
                      height: 36,
                      decoration: const BoxDecoration(
                        color: BrandConfig.blushSoft,
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(
                        Icons.verified_outlined,
                        color: BrandConfig.sageSuccess,
                        size: 20,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Booking Summary',
                        style: textTheme.headlineMedium,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(
                  '${_activeContract.title} with ${_activeContract.techDisplayName}',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 16),
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: BrandConfig.bgCream,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: BrandConfig.borderWarm),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: <Widget>[
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          const Text(
                            'Total Price',
                            style: TextStyle(
                              fontFamily: BrandConfig.bodyFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: BrandConfig.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            quote.formattedTotalPayable,
                            key: const Key('modal_confirmed_total_price'),
                            style: const TextStyle(
                              fontFamily: BrandConfig.bodyFontFamily,
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: BrandConfig.espresso,
                            ),
                          ),
                        ],
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: <Widget>[
                          const Text(
                            'Estimated Duration',
                            style: TextStyle(
                              fontFamily: BrandConfig.bodyFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: BrandConfig.textMuted,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            BrandConfig.formatDuration(
                              quote.totalDurationMinutes,
                            ),
                            key: const Key('modal_confirmed_total_duration'),
                            style: const TextStyle(
                              fontFamily: BrandConfig.bodyFontFamily,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                              color: BrandConfig.espresso,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Your 4-digit session PIN will be ready in My Bookings once your time slot is confirmed.',
                  style: textTheme.bodyMedium?.copyWith(fontSize: 13),
                ),
                const SizedBox(height: 20),
                ElevatedButton(
                  key: const Key('modal_done_button'),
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

  @override
  Widget build(BuildContext context) {
    final quote = _currentQuote;
    final textTheme = Theme.of(context).textTheme;

    return Scaffold(
      backgroundColor: BrandConfig.bgCream,
      appBar: AppBar(
        leading: widget.onBack != null
            ? IconButton(
                key: const Key('booking_detail_back_button'),
                icon: const Icon(Icons.arrow_back),
                tooltip: 'Back to Discovery Feed',
                onPressed: widget.onBack,
              )
            : null,
        title: const Text('Book This Look'),
      ),
      body: SafeArea(
        bottom: false,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 8, 20, 32),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildContractHeroHeader(textTheme),
              const SizedBox(height: 22),
              _buildModifiersSection(textTheme),
              const SizedBox(height: 22),
              _buildPriceBreakdownCard(textTheme, quote),
            ],
          ),
        ),
      ),
      bottomNavigationBar: _buildStickyBottomBar(quote),
    );
  }

  Widget _buildContractHeroHeader(TextTheme textTheme) {
    final item = _activeContract;
    final looks = _visibleLooks;
    final bool hasMultipleLooks = looks.length > 1;
    final isCertifiedPro = item.techTierBadge == TechTierBadge.certifiedPro;
    final bool showFilterBanner = widget.activeFilterLabel != null &&
        !_isFilterCleared &&
        _unfilteredLooks.length > _filteredLooks.length;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        if (showFilterBanner) ...<Widget>[
          Container(
            key: const Key('detail_active_filter_banner'),
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: BrandConfig.blushSoft,
              borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
              border: Border.all(color: BrandConfig.rosePrimary),
            ),
            child: Row(
              children: <Widget>[
                const Icon(
                  Icons.filter_list_rounded,
                  size: 18,
                  color: BrandConfig.roseDark,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Currently showing filtered by ${widget.activeFilterLabel}',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.espresso,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                TextButton(
                  key: const Key('detail_clear_filter_button'),
                  onPressed: _clearActiveFilter,
                  child: Text('Show all (${_unfilteredLooks.length})'),
                ),
              ],
            ),
          ),
        ],
        Container(
          decoration: BoxDecoration(
            color: BrandConfig.surfaceCard,
            borderRadius: BorderRadius.circular(BrandConfig.largeCardRadius),
            border: Border.all(color: BrandConfig.borderWarm),
            boxShadow: BrandConfig.softCardShadow,
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              SizedBox(
                height: 224,
                child: Stack(
                  fit: StackFit.expand,
                  children: <Widget>[
                    PageView.builder(
                      key: const Key('detail_looks_pager'),
                      controller: _lookPageController,
                      padEnds: false,
                      itemCount: looks.length,
                      onPageChanged: _onLookSwiped,
                      itemBuilder: (context, idx) {
                        final look = looks[idx];
                        final isLast = idx == looks.length - 1;
                        return Padding(
                          padding: EdgeInsets.only(
                            right: hasMultipleLooks && !isLast ? 8 : 0,
                          ),
                          child: Container(
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: idx.isEven
                                    ? const <Color>[
                                        BrandConfig.blushSoft,
                                        Color(0xFFEED5D9),
                                        Color(0xFFE5C8C0),
                                      ]
                                    : const <Color>[
                                        Color(0xFFF3E4E0),
                                        Color(0xFFE9D2D6),
                                        Color(0xFFE2C7BE),
                                      ],
                              ),
                            ),
                            child: Stack(
                              fit: StackFit.expand,
                              children: <Widget>[
                                Center(
                                  child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: <Widget>[
                                      Container(
                                        width: 64,
                                        height: 64,
                                        decoration: BoxDecoration(
                                          color: const Color(0xE6FFFFFF),
                                          shape: BoxShape.circle,
                                          border: Border.all(
                                            color: BrandConfig.borderWarm,
                                          ),
                                        ),
                                        child: const Icon(
                                          Icons.spa_outlined,
                                          color: BrandConfig.roseDark,
                                          size: 32,
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Text(
                                        look.styleCategory,
                                        style: const TextStyle(
                                          fontFamily: BrandConfig.bodyFontFamily,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: BrandConfig.espresso,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                if (BrandConfig.localSampleAssetForUrl(
                                        look.photoUrl) !=
                                    null)
                                  Positioned.fill(
                                    child: Image.asset(
                                      BrandConfig.localSampleAssetForUrl(
                                          look.photoUrl)!,
                                      fit: BoxFit.cover,
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox.shrink(),
                                    ),
                                  )
                                else if (look.photoUrl.trim().startsWith('http'))
                                  Positioned.fill(
                                    child: Image.network(
                                      look.photoUrl.trim(),
                                      fit: BoxFit.cover,
                                      loadingBuilder:
                                          (context, child, loadingProgress) {
                                        if (loadingProgress == null) {
                                          return child;
                                        }
                                        return const SizedBox.shrink();
                                      },
                                      errorBuilder: (_, _, _) =>
                                          const SizedBox.shrink(),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    Positioned(
                      top: 14,
                      left: 14,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: isCertifiedPro
                                ? BrandConfig.espresso
                                : BrandConfig.surfaceCard,
                            borderRadius:
                                BorderRadius.circular(BrandConfig.pillRadius),
                            border: Border.all(
                              color: isCertifiedPro
                                  ? BrandConfig.champagne
                                  : BrandConfig.borderWarm,
                            ),
                          ),
                          child: Text(
                            item.techTierBadge.label,
                            style: TextStyle(
                              fontFamily: BrandConfig.bodyFontFamily,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                              color: isCertifiedPro
                                  ? BrandConfig.surfaceCard
                                  : BrandConfig.espresso,
                            ),
                          ),
                        ),
                      ),
                    ),
                    Positioned(
                      top: 14,
                      right: 14,
                      child: IgnorePointer(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: BrandConfig.surfaceCard,
                            borderRadius:
                                BorderRadius.circular(BrandConfig.pillRadius),
                            border: Border.all(color: BrandConfig.borderWarm),
                          ),
                          child: Text(
                            BrandConfig.cityDisplayNames[item.city] ??
                                item.city,
                            style: const TextStyle(
                              fontFamily: BrandConfig.bodyFontFamily,
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: BrandConfig.espresso,
                            ),
                          ),
                        ),
                      ),
                    ),
                    if (hasMultipleLooks)
                      Positioned(
                        right: 14,
                        bottom: 12,
                        child: IgnorePointer(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xD92B2123),
                              borderRadius:
                                  BorderRadius.circular(BrandConfig.pillRadius),
                            ),
                            child: Text(
                              'Look ${_activeLookIndex + 1} of ${looks.length}',
                              key: const Key('detail_look_counter'),
                              style: const TextStyle(
                                fontFamily: BrandConfig.bodyFontFamily,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: Colors.white,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              if (hasMultipleLooks)
                Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: <Widget>[
                      for (int i = 0; i < looks.length; i++)
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          margin: const EdgeInsets.symmetric(horizontal: 3),
                          width: i == _activeLookIndex ? 16 : 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: i == _activeLookIndex
                                ? BrandConfig.roseDark
                                : BrandConfig.borderWarm,
                            borderRadius: BorderRadius.circular(999),
                          ),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                Text(
                  item.title,
                  style: textTheme.displaySmall,
                ),
                const SizedBox(height: 8),
                Row(
                  children: <Widget>[
                    const Icon(
                      Icons.person_outline,
                      size: 16,
                      color: BrandConfig.roseDark,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Nail Technician: ${item.techDisplayName}',
                        style: const TextStyle(
                          fontFamily: BrandConfig.bodyFontFamily,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                          color: BrandConfig.espresso,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 10,
                  runSpacing: 8,
                  children: <Widget>[
                    _InfoPill(
                      icon: Icons.payments_outlined,
                      label: item.formattedBasePrice,
                    ),
                    _InfoPill(
                      icon: Icons.schedule_outlined,
                      label:
                          'Est. time: ${BrandConfig.formatDuration(item.baseDurationMinutes)}',
                    ),
                  ],
                ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildModifiersSection(TextTheme textTheme) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Text(
          'Optional Extras',
          style: textTheme.headlineMedium,
        ),
        const SizedBox(height: 4),
        Text(
          'These are extras offered by ${_activeContract.techDisplayName}.',
          style: textTheme.bodyMedium,
        ),
        const SizedBox(height: 14),
        if (_modifiers.isEmpty)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: BrandConfig.surfaceCard,
              borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
              border: Border.all(color: BrandConfig.borderWarm),
            ),
            child: Text(
              'No optional extras are listed for this look.',
              style: textTheme.bodyMedium,
            ),
          )
        else
          for (final modifier in _modifiers) ...<Widget>[
            _buildModifierCard(modifier),
            const SizedBox(height: 12),
          ],
      ],
    );
  }

  Widget _buildModifierCard(BookingModifier modifier) {
    final quantity = _selectedQuantities[modifier.id] ?? 0;
    final isSelected = quantity > 0;
    final isPerNail = modifier.type == BookingModifierType.perNailCount;

    final cardContent = Material(
      color: Colors.transparent,
      child: InkWell(
        key: Key('modifier_row_${modifier.id}'),
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        onTap: () => _toggleModifier(modifier),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isSelected
                ? BrandConfig.blushSoft
                : BrandConfig.surfaceCard,
            borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
            border: Border.all(
              color: isSelected
                  ? BrandConfig.roseDark
                  : const Color(0xFFA89592),
              width: isSelected ? 1.5 : 1.0,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                      Wrap(
                        spacing: 8,
                        runSpacing: 6,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: <Widget>[
                          Text(
                            modifier.name,
                            style: const TextStyle(
                              fontFamily: BrandConfig.bodyFontFamily,
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                              color: BrandConfig.espresso,
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 9,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: isSelected
                                  ? BrandConfig.espresso
                                  : BrandConfig.bgCream,
                              borderRadius: BorderRadius.circular(
                                BrandConfig.pillRadius,
                              ),
                            ),
                            child: Text(
                              modifier.formattedSummary,
                              style: TextStyle(
                                fontFamily: BrandConfig.bodyFontFamily,
                                fontSize: 11,
                                fontWeight: FontWeight.w700,
                                color: isSelected
                                    ? BrandConfig.surfaceCard
                                    : BrandConfig.espresso,
                              ),
                            ),
                          ),
                        ],
                      ),
                      if (modifier.subtitle.isNotEmpty) ...<Widget>[
                        const SizedBox(height: 4),
                        Text(
                          modifier.subtitle,
                          style: const TextStyle(
                            fontFamily: BrandConfig.bodyFontFamily,
                            fontSize: 13,
                            color: BrandConfig.textMuted,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                if (isPerNail)
                  _buildPerNailStepper(modifier, quantity)
                else
                  _buildToggleIndicator(isSelected),
              ],
            ),
          ),
        ),
      );
    if (isPerNail) {
      return cardContent;
    }
    return Semantics(
      button: true,
      toggled: isSelected,
      excludeSemantics: true,
      label:
          '${modifier.name}, ${modifier.formattedSummary}, ${isSelected ? 'selected' : 'not selected'}',
      child: cardContent,
    );
  }

  Widget _buildToggleIndicator(bool isSelected) {
    return Container(
      width: 44,
      height: 44,
      alignment: Alignment.center,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        width: 28,
        height: 28,
        decoration: BoxDecoration(
          color: isSelected ? BrandConfig.roseDark : BrandConfig.surfaceCard,
          shape: BoxShape.circle,
          border: Border.all(
            color:
                isSelected ? BrandConfig.roseDark : const Color(0xFFA89592),
            width: 1.5,
          ),
        ),
        child: Icon(
          isSelected ? Icons.check : Icons.add,
          size: 16,
          color: isSelected ? BrandConfig.surfaceCard : BrandConfig.espresso,
        ),
      ),
    );
  }

  Widget _buildPerNailStepper(BookingModifier modifier, int quantity) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        IconButton(
          key: Key('modifier_decrement_${modifier.id}'),
          onPressed: quantity > 0
              ? () => _adjustModifierQuantity(modifier, -1)
              : null,
          tooltip: 'Decrease ${modifier.name} count',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.remove_circle_outline),
          color: BrandConfig.espresso,
        ),
        Container(
          constraints: const BoxConstraints(minWidth: 28),
          alignment: Alignment.center,
          child: Text(
            '$quantity',
            key: Key('modifier_quantity_${modifier.id}'),
            style: const TextStyle(
              fontFamily: BrandConfig.bodyFontFamily,
              fontSize: 15,
              fontWeight: FontWeight.w700,
              color: BrandConfig.espresso,
            ),
          ),
        ),
        IconButton(
          key: Key('modifier_increment_${modifier.id}'),
          onPressed: quantity < modifier.maxQuantity
              ? () => _adjustModifierQuantity(modifier, 1)
              : null,
          tooltip: 'Increase ${modifier.name} count',
          constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
          icon: const Icon(Icons.add_circle_outline),
          color: BrandConfig.roseDark,
        ),
      ],
    );
  }

  Widget _buildPriceBreakdownCard(
    TextTheme textTheme,
    BookingPriceQuote quote,
  ) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: BrandConfig.surfaceCard,
        borderRadius: BorderRadius.circular(BrandConfig.cardRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Text(
            'Price Breakdown',
            style: textTheme.titleMedium,
          ),
          const SizedBox(height: 12),
          _BreakdownRow(
            label:
                '${_activeContract.title} (${BrandConfig.formatDuration(_activeContract.baseDurationMinutes)})',
            value: 'R${quote.basePriceZar}',
          ),
          for (final item in quote.selectedLineItems) ...<Widget>[
            const SizedBox(height: 8),
            _BreakdownRow(
              label: item.quantity > 1
                  ? '${item.modifier.name} x${item.quantity} (+${BrandConfig.formatDuration(item.lineDurationMinutes)})'
                  : '${item.modifier.name} (+${BrandConfig.formatDuration(item.lineDurationMinutes)})',
              value: '+R${item.linePriceZar}',
            ),
          ],
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Divider(),
          ),
          _BreakdownRow(
            label: 'Estimated duration',
            value: BrandConfig.formatDuration(quote.totalDurationMinutes),
            isBold: true,
          ),
          const SizedBox(height: 6),
          _BreakdownRow(
            label: 'Total price',
            value: quote.formattedTotalPayable,
            isBold: true,
          ),
        ],
      ),
    );
  }

  Widget _buildStickyBottomBar(BookingPriceQuote quote) {
    return Container(
      decoration: const BoxDecoration(
        color: BrandConfig.surfaceCard,
        border: Border(
          top: BorderSide(color: BrandConfig.borderWarm, width: 1),
        ),
        boxShadow: BrandConfig.softCardShadow,
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 14),
          child: Row(
            children: <Widget>[
              Expanded(
                child: Semantics(
                  container: true,
                  liveRegion: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      const Text(
                        'Total Price & Duration',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: BrandConfig.bodyFontFamily,
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: BrandConfig.textMuted,
                        ),
                      ),
                      const SizedBox(height: 2),
                      AnimatedSwitcher(
                        duration: const Duration(milliseconds: 180),
                        child: FittedBox(
                          key: ValueKey<String>(
                            '${quote.totalPayableZar}_${quote.totalDurationMinutes}',
                          ),
                          fit: BoxFit.scaleDown,
                          alignment: Alignment.centerLeft,
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: <Widget>[
                              Text(
                                quote.formattedTotalPayable,
                                key: const Key('booking_sticky_total_price'),
                                style: const TextStyle(
                                  fontFamily: BrandConfig.bodyFontFamily,
                                  fontSize: 20,
                                  fontWeight: FontWeight.w700,
                                  color: BrandConfig.espresso,
                                ),
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                '•',
                                style: TextStyle(
                                  fontFamily: BrandConfig.bodyFontFamily,
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                  color: BrandConfig.roseDark,
                                ),
                              ),
                              const SizedBox(width: 8),
                              Text(
                                BrandConfig.formatDuration(
                                  quote.totalDurationMinutes,
                                ),
                                key: const Key('booking_sticky_total_duration'),
                                style: const TextStyle(
                                  fontFamily: BrandConfig.bodyFontFamily,
                                  fontSize: 15,
                                  fontWeight: FontWeight.w700,
                                  color: BrandConfig.roseDark,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 12),
              ElevatedButton(
                key: const Key('booking_confirm_button'),
                onPressed: () => _handleConfirmTap(quote),
                child: Text(
                  widget.techSchedule != null
                      ? 'Pick Time & Venue'
                      : 'Book This Look',
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _InfoPill extends StatelessWidget {
  const _InfoPill({
    required this.icon,
    required this.label,
  });

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
      decoration: BoxDecoration(
        color: BrandConfig.bgCream,
        borderRadius: BorderRadius.circular(BrandConfig.pillRadius),
        border: Border.all(color: BrandConfig.borderWarm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: <Widget>[
          Icon(icon, size: 14, color: BrandConfig.espresso),
          const SizedBox(width: 6),
          Text(
            label,
            style: const TextStyle(
              fontFamily: BrandConfig.bodyFontFamily,
              fontSize: 12,
              fontWeight: FontWeight.w700,
              color: BrandConfig.espresso,
            ),
          ),
        ],
      ),
    );
  }
}

class _BreakdownRow extends StatelessWidget {
  const _BreakdownRow({
    required this.label,
    required this.value,
    this.isBold = false,
  });

  final String label;
  final String value;
  final bool isBold;

  @override
  Widget build(BuildContext context) {
    const color = BrandConfig.espresso;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: <Widget>[
        Flexible(
          child: Text(
            label,
            style: TextStyle(
              fontFamily: BrandConfig.bodyFontFamily,
              fontSize: isBold ? 14 : 13,
              fontWeight: isBold ? FontWeight.w700 : FontWeight.w500,
              color: isBold ? color : BrandConfig.textMuted,
            ),
          ),
        ),
        const SizedBox(width: 12),
        Text(
          value,
          style: TextStyle(
            fontFamily: BrandConfig.bodyFontFamily,
            fontSize: isBold ? 15 : 13,
            fontWeight: FontWeight.w700,
            color: color,
          ),
        ),
      ],
    );
  }
}
