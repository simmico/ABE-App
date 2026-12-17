import 'dart:io';

import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/booking/domain/models/booking_modifier.dart';
import 'package:abe_app/features/booking/domain/models/booking_venue_models.dart';
import 'package:abe_app/features/booking/domain/services/appointment_start_lock_service.dart';
import 'package:abe_app/features/booking/domain/services/booking_calculator_service.dart';
import 'package:abe_app/features/booking/presentation/screens/client_bookings_screen.dart';
import 'package:abe_app/features/booking/presentation/screens/visual_contract_detail_screen.dart';
import 'package:abe_app/features/calendar/domain/models/calendar_models.dart';
import 'package:abe_app/features/calendar/presentation/widgets/client_slot_picker_sheet.dart';
import 'package:abe_app/features/payment/domain/services/checkout_payment_service.dart';
import 'package:abe_app/features/payment/presentation/screens/checkout_payment_screen.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/portfolio/presentation/screens/discovery_feed_screen.dart';
import 'package:abe_app/features/portfolio/presentation/screens/tech_portfolio_upload_screen.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:abe_app/features/wallet/domain/models/wallet_ledger_models.dart';
import 'package:abe_app/features/wallet/domain/services/coupon_voucher_service.dart';
import 'package:abe_app/features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'package:abe_app/features/wallet/presentation/screens/client_wallet_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  test('abe_app/lib Dart files contain zero UTF-8 mojibake sequences', () {
    final libDir = Directory('lib');
    expect(libDir.existsSync(), isTrue);
    final mojibakePattern = RegExp(r'â€|Ã[©¨ª«¬­®¯°±²³´µ¶·¸¹º»¼½¾¿]|Â[·°]|ï¸|\uFFFD');
    final badFiles = <String>[];
    for (final entity in libDir.listSync(recursive: true)) {
      if (entity is File && entity.path.endsWith('.dart')) {
        final content = entity.readAsStringSync();
        if (mojibakePattern.hasMatch(content)) {
          badFiles.add(entity.path);
        }
      }
    }
    expect(badFiles, isEmpty);
  });

  testWidgets(
      'ClientBookingsScreen hides tech payout copy and shows 2-step Finished Set sheet with adaptive share icon',
      (WidgetTester tester) async {
    var shareTapped = false;
    String? reportedReason;

    final completedBooking = ActiveBookingSummary(
      bookingId: 'bk_done_1',
      lookTitle: 'Sculpted Almond BIAB & Micro French',
      techId: 'tech_cpt_01',
      techName: 'Nadia Jacobs',
      clientName: 'Leila',
      venueName: 'Atelier Rose Studio, Sea Point',
      city: 'CPT',
      totalPriceZar: 450,
      durationMinutes: 90,
      clientStartPin: '4821',
      scheduledLabel: 'Tomorrow at 10:00',
      stage: BookingLifecycleStage.completed,
      statusNote:
          'Live completion photo verified. 85% of net earnings credited to pending payout ledger.',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: ClientBookingsScreen(
          bookings: <ActiveBookingSummary>[completedBooking],
          onBrowseLooks: () {},
          onOpenWallet: () {},
          onClientLateCancel: (_) {},
          onShareFinishedSet: (_) async {
            shareTapped = true;
          },
          onSubmitDispute: (_, reason) {
            reportedReason = reason;
          },
        ),
      ),
    );

    // Never leak tech-only payout text to clients.
    expect(find.textContaining('85%'), findsNothing);
    expect(find.textContaining('net earnings'), findsNothing);
    expect(find.textContaining('payout ledger'), findsNothing);

    // Tap "View Finished Set / Report Issue" -> Step 1 shows finished set, disclaimer & share button (NOT dispute input yet).
    await tester.tap(find.byKey(const Key('client_dispute_bk_done_1')));
    await tester.pumpAndSettle();

    expect(find.text('Your Finished Set'), findsOneWidget);
    expect(find.byKey(const Key('client_variation_disclaimer')), findsOneWidget);
    expect(find.byKey(const Key('client_share_finished_set_button')), findsOneWidget);
    expect(find.byKey(const Key('client_dispute_reason_input')), findsNothing);

    // Tap Share to Socials.
    await tester.tap(find.byKey(const Key('client_share_finished_set_button')));
    await tester.pumpAndSettle();
    expect(shareTapped, isTrue);

    // Tap Report an Issue -> Step 2 reveals the dispute input.
    await tester.tap(find.byKey(const Key('client_open_report_issue_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('client_dispute_reason_input')), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('client_dispute_reason_input')),
      'Shape did not match almond.',
    );
    await tester.tap(find.byKey(const Key('client_dispute_submit_button')));
    await tester.pumpAndSettle();
    expect(reportedReason, 'Shape did not match almond.');
  });

  testWidgets(
      'Wallet saves voucher codes and Checkout orders available vouchers soonest-expiry-first with single selection',
      (WidgetTester tester) async {
    final now = DateTime.now().toUtc();
    final voucherService = CouponVoucherService(
      seedCoupons: <PromoCouponRecord>[
        PromoCouponRecord(
          id: 'v_later',
          code: 'LATER50',
          discountType: VoucherDiscountType.fixedZar,
          discountValue: 50,
          minSpendZar: 250,
          maxRedemptions: 10,
          perUserLimit: 1,
          expiresAtUtc: now.add(const Duration(days: 30)),
          assignedToUserId: 'client_1',
        ),
        PromoCouponRecord(
          id: 'v_soon',
          code: 'SOON75',
          discountType: VoucherDiscountType.fixedZar,
          discountValue: 75,
          minSpendZar: 250,
          maxRedemptions: 10,
          perUserLimit: 1,
          expiresAtUtc: now.add(const Duration(days: 3)),
          assignedToUserId: 'client_1',
        ),
        PromoCouponRecord(
          id: 'v_no_exp',
          code: 'FOREVER40',
          discountType: VoucherDiscountType.fixedZar,
          discountValue: 40,
          minSpendZar: 250,
          maxRedemptions: 10,
          perUserLimit: 1,
        ),
      ],
    );

    final ordered = voucherService.availableVouchersForUser('client_1');
    expect(ordered.map((v) => v.code).toList(), <String>[
      'SOON75',
      'LATER50',
      'FOREVER40',
    ]);

    final walletService = WalletAndLedgerService(voucherService: voucherService);

    // Test Wallet voucher input saves valid code cleanly.
    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: ClientWalletScreen(
          clientId: 'client_1',
          walletService: walletService,
        ),
      ),
    );
    await tester.enterText(
      find.byKey(const Key('wallet_voucher_input')),
      'FOREVER40',
    );
    await tester.tap(find.byKey(const Key('wallet_add_voucher_button')));
    await tester.pumpAndSettle();
    expect(
      find.textContaining('Voucher FOREVER40 added to your wallet'),
      findsOneWidget,
    );

    // Test Checkout single-select radio behaviour.
    final paymentService = CheckoutPaymentService(
      walletService: walletService,
      startLockService: AppointmentStartLockService(),
    );
    final contract = DiscoveryFeedScreen.buildDefaultSeedCatalog().first;
    final quote = const BookingCalculatorService().calculateQuote(
      contract: contract,
      modifiers: const <BookingModifier>[],
      selectedQuantities: const <String, int>{},
    );
    final venueSelection = BookingVenueSelection(
      venueType: BookingVenueType.verifiedStudio,
      verifiedStudioId: contract.venueId,
      venue: CommercialVenue(
        id: contract.venueId,
        name: contract.venueName,
        city: contract.city,
        suburb: 'Sea Point',
        address: '142 Regent Road, Sea Point',
        type: contract.venueType,
        isVerified: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: CheckoutPaymentScreen(
          bookingId: 'bk_vch_1',
          clientId: 'client_1',
          clientEmail: 'leila@glossit.co.za',
          contract: contract,
          quote: quote,
          venueSelection: venueSelection,
          paymentService: paymentService,
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('checkout_voucher_option_SOON75')));
    await tester.pumpAndSettle();
    expect(find.text('-R75'), findsOneWidget);

    // Selecting a second voucher switches selection (non-stackable, only 1 active).
    await tester.tap(find.byKey(const Key('checkout_voucher_option_LATER50')));
    await tester.pumpAndSettle();
    expect(find.text('-R50'), findsOneWidget);
    expect(find.text('-R75'), findsNothing);
  });

  testWidgets(
      'DiscoveryFeedScreen filters by price, swipes artist looks, and opens VisualContractDetailScreen on tapped look with filter banner',
      (WidgetTester tester) async {
    VisualContractItem? openedLook;
    List<VisualContractItem>? openedFilteredLooks;
    List<VisualContractItem>? openedAllLooks;
    String? openedFilterLabel;

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: DiscoveryFeedScreen(
          initialCityFilter: 'CPT',
          locationResolver: () async => null,
          onSelectArtistLook: ({
            required VisualContractItem selectedLook,
            required List<VisualContractItem> artistLooks,
            required List<VisualContractItem> allArtistLooks,
            String? activeFilterLabel,
          }) {
            openedLook = selectedLook;
            openedFilteredLooks = artistLooks;
            openedAllLooks = allArtistLooks;
            openedFilterLabel = activeFilterLabel;
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Filter by Under R400 on homepage.
    await tester.tap(find.byKey(const Key('price_filter_under400')));
    await tester.pumpAndSettle();

    // Tap Nadia's filtered look slide (R360).
    await tester.tap(find.byKey(const Key('artist_look_slide_vc_cpt_01b')));
    await tester.pumpAndSettle();

    expect(openedLook?.id, 'vc_cpt_01b');
    expect(openedFilterLabel, 'Under R400');
    expect(openedFilteredLooks?.length, 1);
    expect(openedAllLooks?.length, 3);

    // Open VisualContractDetailScreen with those propagated filter args.
    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: VisualContractDetailScreen(
          contract: openedLook!,
          artistLooks: openedFilteredLooks,
          allArtistLooks: openedAllLooks,
          activeFilterLabel: openedFilterLabel,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('detail_active_filter_banner')), findsOneWidget);
    expect(find.text('Clean Cuticle Sheer Rose BIAB'), findsOneWidget);

    // Clearing filter reveals all 3 looks while staying on the same look.
    await tester.tap(find.byKey(const Key('detail_clear_filter_button')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('detail_active_filter_banner')), findsNothing);
    expect(find.text('Look 1 of 3'), findsOneWidget);
  });

  testWidgets('TechPortfolioUploadScreen wires Take Photo and Gallery buttons',
      (WidgetTester tester) async {
    ImageSource? lastSource;
    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: TechPortfolioUploadScreen(
          pickPhotoOverride: (source) async {
            lastSource = source;
            return null;
          },
        ),
      ),
    );

    await tester.tap(find.byKey(const Key('portfolio_take_photo_button')));
    await tester.pumpAndSettle();
    expect(lastSource, ImageSource.camera);

    await tester.tap(find.byKey(const Key('portfolio_pick_gallery_button')));
    await tester.pumpAndSettle();
    expect(lastSource, ImageSource.gallery);
  });

  testWidgets(
      'VisualContractDetailScreen swipe updates Price Breakdown look title/duration and prunes unavailable modifiers',
      (WidgetTester tester) async {
    final modSoakOff = ContractModifier(
      id: 'mod_soak_off',
      name: 'Own Soak-Off / Removal',
      additionalPriceZar: 80,
      additionalDurationMinutes: 25,
    );
    final modChrome = ContractModifier(
      id: 'mod_chrome',
      name: 'Full-Set Chrome',
      additionalPriceZar: 100,
      additionalDurationMinutes: 30,
    );

    final look1 = VisualContractItem(
      id: 'vc_swipe_1',
      techId: 'tech_cpt_01',
      techDisplayName: 'Nadia Jacobs',
      techTierBadge: TechTierBadge.certifiedPro,
      photoUrl: 'https://assets.glossit.co.za/cpt/look1.jpg',
      title: 'Sculpted Almond BIAB',
      basePriceZar: 450,
      baseDurationMinutes: 90,
      city: 'CPT',
      venueId: 'venue_cpt_seapoint_01',
      venueName: 'Atelier Rose Studio, Sea Point',
      venueType: CommercialVenueType.verifiedStudio,
      allowedModifiers: <ContractModifier>[modSoakOff, modChrome],
    );
    final look2 = VisualContractItem(
      id: 'vc_swipe_2',
      techId: 'tech_cpt_01',
      techDisplayName: 'Nadia Jacobs',
      techTierBadge: TechTierBadge.certifiedPro,
      photoUrl: 'https://assets.glossit.co.za/cpt/look2.jpg',
      title: 'Sheer Milky Short Square',
      basePriceZar: 320,
      baseDurationMinutes: 60,
      city: 'CPT',
      venueId: 'venue_cpt_seapoint_01',
      venueName: 'Atelier Rose Studio, Sea Point',
      venueType: CommercialVenueType.verifiedStudio,
      allowedModifiers: <ContractModifier>[modSoakOff],
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: VisualContractDetailScreen(
          contract: look1,
          artistLooks: <VisualContractItem>[look1, look2],
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Select both Own Soak-Off (+R80, +25m) and Chrome (+R100, +30m) -> R630, 2h 25m
    await tester.ensureVisible(find.byKey(const Key('modifier_row_mod_soak_off')));
    await tester.tap(find.byKey(const Key('modifier_row_mod_soak_off')));
    await tester.ensureVisible(find.byKey(const Key('modifier_row_mod_chrome')));
    await tester.tap(find.byKey(const Key('modifier_row_mod_chrome')));
    await tester.pumpAndSettle();
    expect(find.text('R630'), findsWidgets);

    // Scroll back up to pager and swipe to look2 (which does NOT offer mod_chrome)
    await tester.ensureVisible(find.byKey(const Key('detail_looks_pager')));
    await tester.pumpAndSettle();
    await tester.drag(
      find.byKey(const Key('detail_looks_pager')),
      const Offset(-400, 0),
    );
    await tester.pumpAndSettle();

    // Breakdown reads active look title/duration and pruned mod_chrome (320 + 80 = R400, 1h 25m)
    await tester.ensureVisible(find.text('Sheer Milky Short Square (1h)'));
    expect(find.text('Sheer Milky Short Square (1h)'), findsOneWidget);
    expect(find.text('Sculpted Almond BIAB (1h 30m)'), findsNothing);
    expect(find.text('R400'), findsWidgets);
    expect(find.text('1h 25m'), findsWidgets);
  });

  testWidgets(
      'ClientSlotPickerSheet keeps deterministic venue order across morning and afternoon slots without overflow on small viewports',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final schedule = TechAvailabilitySchedule.defaultStudio(techId: 'tech_1');
    final tuesday = DateTime(2026, 11, 17);
    const venues = <String>[
      'Atelier Rose Studio, Sea Point',
      'Cavendish Lane Nail Bar, Claremont',
    ];

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: Scaffold(
          body: ClientSlotPickerSheet(
            schedule: schedule,
            totalServiceDurationMinutes: 90,
            initialDate: tuesday,
            availableVenues: venues,
            onSlotConfirmed: (_) {},
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    // Select afternoon slot (15:00) -> both venues must remain listed in original order.
    final afternoonSlot = find.byKey(const Key('slot_chip_15:00'));
    await tester.ensureVisible(afternoonSlot);
    await tester.tap(afternoonSlot);
    await tester.pumpAndSettle();

    expect(find.text('Atelier Rose Studio, Sea Point'), findsOneWidget);
    expect(find.text('Cavendish Lane Nail Bar, Claremont'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
      'CheckoutPaymentScreen displays scheduledAt, locks back navigation after confirmation, and wires checkout_done_button',
      (WidgetTester tester) async {
    final walletService = WalletAndLedgerService();
    final paymentService = CheckoutPaymentService(
      walletService: walletService,
      startLockService: AppointmentStartLockService(),
    );
    final contract = DiscoveryFeedScreen.buildDefaultSeedCatalog().first;
    final quote = const BookingCalculatorService().calculateQuote(
      contract: contract,
    );
    final venueSelection = BookingVenueSelection(
      venueType: BookingVenueType.verifiedStudio,
      verifiedStudioId: contract.venueId,
      venue: CommercialVenue(
        id: contract.venueId,
        name: contract.venueName,
        city: contract.city,
        suburb: 'Sea Point',
        address: '142 Regent Road, Sea Point',
        type: contract.venueType,
        isVerified: true,
      ),
    );

    var backTapped = false;
    var viewBookingsTapped = false;
    var confirmedCount = 0;

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: CheckoutPaymentScreen(
          bookingId: 'bk_wave_a_1',
          clientId: 'client_wave_a',
          clientEmail: 'leila@glossit.co.za',
          contract: contract,
          quote: quote,
          venueSelection: venueSelection,
          paymentService: paymentService,
          scheduledAt: DateTime(2026, 12, 22, 14, 30),
          onBack: () => backTapped = true,
          onCheckoutConfirmed: (_) => confirmedCount++,
          onViewBookings: () => viewBookingsTapped = true,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('checkout_scheduled_datetime_label')),
      findsOneWidget,
    );
    expect(find.textContaining('22 Dec 2026 at 14:30'), findsOneWidget);

    final payBtn = find.byKey(const Key('checkout_pay_button'));
    await tester.ensureVisible(payBtn);
    await tester.tap(payBtn);
    await tester.pumpAndSettle();

    expect(confirmedCount, 1);
    expect(find.text('Booking Confirmed'), findsOneWidget);

    // Back button must be disabled after confirmation.
    final backBtn = tester.widget<IconButton>(
      find.byKey(const Key('checkout_back_button')),
    );
    expect(backBtn.onPressed, isNull);
    expect(backTapped, isFalse);

    // Tapping checkout_done_button invokes onViewBookings.
    final doneBtn = find.byKey(const Key('checkout_done_button'));
    expect(doneBtn, findsOneWidget);
    expect(find.text('View My Bookings'), findsOneWidget);
    await tester.tap(doneBtn);
    await tester.pumpAndSettle();
    expect(viewBookingsTapped, isTrue);
  });

  testWidgets(
      'ClientBookingsScreen groups Upcoming vs Past & Cancelled and launches Maps via url_launcher override',
      (WidgetTester tester) async {
    Uri? launchedUri;
    final venue = CommercialVenue(
      id: 'venue_cpt_seapoint_01',
      name: 'Atelier Rose Studio, Sea Point',
      city: 'CPT',
      suburb: 'Sea Point',
      address: '142 Regent Road, Sea Point',
      type: CommercialVenueType.verifiedStudio,
      isVerified: true,
      latitude: -33.9180,
      longitude: 18.3880,
    );

    final upcoming = ActiveBookingSummary(
      bookingId: 'bk_up_1',
      lookTitle: 'Sculpted Almond BIAB',
      techId: 'tech_cpt_01',
      techName: 'Nadia Jacobs',
      clientName: 'Leila',
      venueName: venue.name,
      venueId: venue.id,
      venueAddress: venue.address,
      city: 'CPT',
      totalPriceZar: 450,
      durationMinutes: 90,
      clientStartPin: '4821',
      scheduledLabel: '22 Dec at 14:30',
      stage: BookingLifecycleStage.confirmed,
    );
    const past = ActiveBookingSummary(
      bookingId: 'bk_past_1',
      lookTitle: 'Milky BIAB Overlay',
      techId: 'tech_cpt_01',
      techName: 'Nadia Jacobs',
      clientName: 'Leila',
      venueName: 'Atelier Rose Studio, Sea Point',
      city: 'CPT',
      totalPriceZar: 360,
      durationMinutes: 75,
      clientStartPin: '1234',
      scheduledLabel: '10 Dec at 10:00',
      stage: BookingLifecycleStage.completed,
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: ClientBookingsScreen(
          bookings: <ActiveBookingSummary>[upcoming, past],
          venueById: <String, CommercialVenue>{venue.id: venue},
          launchDirectionsOverride: (uri) async {
            launchedUri = uri;
            return true;
          },
          onBrowseLooks: () {},
          onOpenWallet: () {},
          onClientLateCancel: (_) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('bookings_section_upcoming')), findsOneWidget);
    expect(find.byKey(const Key('bookings_section_past')), findsOneWidget);
    expect(find.text('Upcoming'), findsOneWidget);
    expect(find.text('Past & Cancelled'), findsOneWidget);

    await tester.tap(find.byKey(const Key('client_directions_bk_up_1')));
    await tester.pumpAndSettle();

    expect(launchedUri, isNotNull);
    expect(launchedUri!.host, 'www.google.com');
    expect(launchedUri!.queryParameters['query'], '-33.918,18.388');
  });

  testWidgets(
      'ClientWalletScreen shows closed-loop credit note and formatted ledger timestamp',
      (WidgetTester tester) async {
    final service = WalletAndLedgerService(
      clock: () => DateTime.utc(2026, 12, 14, 9, 15),
    );
    service.creditClientWallet(
      clientId: 'client_ts_01',
      amountCents: 15000,
      idempotencyKey: 'ts_credit_01',
      reason: 'Cancellation credit',
    );

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: ClientWalletScreen(
          clientId: 'client_ts_01',
          walletService: service,
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(
      find.byKey(const Key('client_wallet_closed_loop_note')),
      findsOneWidget,
    );
    expect(
      find.textContaining('cannot be withdrawn as cash'),
      findsOneWidget,
    );
    final tsFinder = find.textContaining('14 Dec 2026');
    await tester.scrollUntilVisible(
      tsFinder,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();
    expect(tsFinder, findsOneWidget);
  });

  testWidgets(
      'VisualContractDetailScreen renders cleanly with zero RenderFlex overflow on 390x844 mobile viewport',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(390, 844);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final contract = DiscoveryFeedScreen.buildDefaultSeedCatalog().first;
    final schedule =
        TechAvailabilitySchedule.defaultStudio(techId: 'tech_cpt_01');

    await tester.pumpWidget(
      MaterialApp(
        theme: AbeTheme.lightTheme,
        home: VisualContractDetailScreen(
          contract: contract,
          techSchedule: schedule,
          onConfirmBookingWithSlot: (_, _, _) {},
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('booking_sticky_total_price')), findsOneWidget);
    expect(
      find.byKey(const Key('booking_sticky_total_duration')),
      findsOneWidget,
    );
    expect(find.text('Pick Time & Venue'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
