import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/core/uac/uac_permission_matrix.dart';
import 'package:abe_app/features/booking/domain/models/appointment_lock_models.dart';
import 'package:abe_app/features/booking/domain/models/booking_modifier.dart';
import 'package:abe_app/features/booking/domain/services/appointment_completion_lock_service.dart';
import 'package:abe_app/features/booking/domain/services/appointment_start_lock_service.dart';
import 'package:abe_app/features/booking/domain/services/booking_calculator_service.dart';
import 'package:abe_app/features/booking/domain/services/venue_selection_service.dart';
import 'package:abe_app/features/booking/presentation/screens/tech_start_appointment_screen.dart';
import 'package:abe_app/features/booking/presentation/screens/visual_contract_detail_screen.dart';
import 'package:abe_app/features/calendar/presentation/widgets/client_slot_picker_sheet.dart';
import 'package:abe_app/features/payment/domain/models/payment_models.dart';
import 'package:abe_app/features/payment/domain/services/checkout_payment_service.dart';
import 'package:abe_app/features/payment/presentation/screens/checkout_payment_screen.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/portfolio/presentation/screens/discovery_feed_screen.dart';
import 'package:abe_app/features/store/domain/services/hybrid_inventory_and_store_service.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:abe_app/features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'package:abe_app/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Shared end-to-end lifecycle test suite invoked by both:
/// - `flutter test test/end_to_end_lifecycle_test.dart`
/// - `flutter test integration_test/abe_end_to_end_lifecycle_test.dart`
void registerAbeLifecycleE2eTests() {
  group('ABE End-to-End Lifecycle Integration (Sub-task 17.2)', () {
    testWidgets(
      'Discovery -> Modifier & Voucher -> Venue Check -> Upfront Payment -> 4-Digit PIN -> Live Camera -> Tech Ledger -> Stock-Up Store -> 100% Wallet Cancel',
      (WidgetTester tester) async {
        const clientId = 'client_e2e_01';
        const bookingId = 'bk_e2e_01';

        final venueService = VenueSelectionService();
        const calculatorService = BookingCalculatorService();
        final walletService = WalletAndLedgerService();
        final startLockService = AppointmentStartLockService();
        final completionLockService = AppointmentCompletionLockService();
        final paymentService = CheckoutPaymentService(
          walletService: walletService,
          startLockService: startLockService,
        );
        final uacMatrix = UacPermissionMatrix();
        final storeService = HybridInventoryAndStoreService(
          uacMatrix: uacMatrix,
          walletService: walletService,
        );

        // ------------------------------------------------------------------
        // Step 1: Discovery Feed (CPT) -> select first nearby artist look
        // ------------------------------------------------------------------
        VisualContractItem? pickedContract;
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: DiscoveryFeedScreen(
              initialCityFilter: 'CPT',
              onSelectContract: (item) => pickedContract = item,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final firstArtistFinder = find.byKey(const Key('artist_card_tech_cpt_01'));
        await tester.ensureVisible(firstArtistFinder);
        await tester.pumpAndSettle();
        await tester.tap(firstArtistFinder);
        await tester.pumpAndSettle();

        expect(pickedContract, isNotNull);
        final contract = pickedContract!;
        expect(contract.city, 'CPT');

        // ------------------------------------------------------------------
        // Step 2: Modifier Toggle -> Confirm Quote (vouchers live on Checkout)
        // ------------------------------------------------------------------
        BookingPriceQuote? confirmedQuote;
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: VisualContractDetailScreen(
              contract: contract,
              calculatorService: calculatorService,
              onConfirmBooking: (quote) => confirmedQuote = quote,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final firstModifierId = contract.allowedModifiers.first.id;
        final modRow = find.byKey(Key('modifier_row_$firstModifierId'));
        await tester.ensureVisible(modRow);
        await tester.tap(modRow);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('booking_confirm_button')));
        await tester.pumpAndSettle();

        // Tap 'Done' on modal preview if shown so state stays clean
        final modalDone = find.byKey(const Key('modal_done_button'));
        if (modalDone.evaluate().isNotEmpty) {
          await tester.tap(modalDone);
          await tester.pumpAndSettle();
        }

        expect(confirmedQuote, isNotNull);
        final quote = confirmedQuote!;
        expect(quote.selectedLineItems, isNotEmpty);

        // ------------------------------------------------------------------
        // Step 3: Strict Venue-Only Policy Check
        // ------------------------------------------------------------------
        expect(
          () => venueService.validateRawBookingPayload(<String, dynamic>{
            'venueType': 'house_call',
            'venueId': 'private_home_01',
            'address': '10 Oak Avenue, Constantia',
          }),
          throwsArgumentError,
        );

        final verifiedStudio = venueService
            .listVerifiedVenues(city: 'CPT')
            .firstWhere((v) => v.type == CommercialVenueType.verifiedStudio);
        final venueSelection = venueService.selectVerifiedStudio(
          venue: verifiedStudio,
        );
        final bookingPayload = venueService.validateAndBuildBookingPayload(
          bookingId: bookingId,
          clientId: clientId,
          techId: contract.techId,
          visualContractItemId: contract.id,
          venueSelection: venueSelection,
          city: contract.city,
          totalPriceZar: quote.totalPayableZar,
          totalDurationMinutes: quote.totalDurationMinutes,
          scheduledAt: DateTime.utc(2026, 11, 28, 11, 0),
          selectedModifierIds: <String>[firstModifierId],
        );
        expect(bookingPayload.verifiedStudioId, verifiedStudio.id);

        // ------------------------------------------------------------------
        // Step 4: Upfront Payment (R100 Glossit Wallet + Peach Payments ZAR)
        // ------------------------------------------------------------------
        walletService.creditClientWallet(
          clientId: clientId,
          amountCents: 10000, // R100
          idempotencyKey: 'e2e_seed_wallet',
          reason: 'Loyalty refund credit',
        );

        PaymentCheckoutReceipt? paymentReceipt;
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: CheckoutPaymentScreen(
              bookingId: bookingId,
              clientId: clientId,
              clientEmail: 'amara@glossit.co.za',
              contract: contract,
              quote: quote,
              venueSelection: venueSelection,
              paymentService: paymentService,
              onCheckoutConfirmed: (receipt) => paymentReceipt = receipt,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final payButton = find.byKey(const Key('checkout_pay_button'));
        await tester.ensureVisible(payButton);
        await tester.pumpAndSettle();
        await tester.tap(payButton);
        await tester.pumpAndSettle();

        expect(
          find.byIcon(Icons.error_outline_rounded),
          findsNothing,
          reason: 'Unexpected checkout error banner rendered',
        );
        expect(find.text('Booking Confirmed'), findsOneWidget);
        expect(
          find.byKey(const Key('checkout_confirmed_pin_card')),
          findsOneWidget,
        );
        expect(paymentReceipt, isNotNull);
        expect(paymentReceipt!.isConfirmed, isTrue);
        expect(paymentReceipt!.walletAppliedZarCents, 10000);
        final pinCode = paymentReceipt!.clientBookingPin!;
        expect(pinCode.length, 4);

        // ------------------------------------------------------------------
        // Step 5: 4-Digit PIN & Biometric Appointment Start Lock
        // ------------------------------------------------------------------
        AppointmentStartOutcome? startOutcome;
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechStartAppointmentScreen(
              bookingId: bookingId,
              techId: contract.techId,
              clientName: 'Amara',
              lookTitle: contract.title,
              venueName: verifiedStudio.name,
              priceZar: quote.totalPayableZar,
              durationMinutes: quote.totalDurationMinutes,
              lockService: startLockService,
              onAppointmentStarted: (outcome) => startOutcome = outcome,
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Complete biometric check
        final biometricBtn = find.byKey(const Key('start_biometric_button'));
        await tester.ensureVisible(biometricBtn);
        await tester.tap(biometricBtn);
        await tester.pumpAndSettle();

        // Try 1 wrong PIN first and verify lockout counter decrements to 4
        final wrongDigit = pinCode[0] == '0' ? '1' : '0';
        for (var i = 0; i < 4; i++) {
          final btn = find.byKey(Key('pin_digit_$wrongDigit'));
          await tester.ensureVisible(btn);
          await tester.tap(btn);
        }
        await tester.pump();
        final submitBtn = find.byKey(const Key('start_appointment_submit_button'));
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();
        expect(
          startLockService
              .getTechLockStatus(bookingId: bookingId, techId: contract.techId)
              .remainingAttempts,
          4,
        );

        // Enter exact matching 4-digit client PIN
        for (var i = 0; i < 4; i++) {
          final btn = find.byKey(Key('pin_digit_${pinCode[i]}'));
          await tester.ensureVisible(btn);
          await tester.tap(btn);
        }
        await tester.pump();
        await tester.ensureVisible(submitBtn);
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(startOutcome, isNotNull);
        expect(startOutcome!.success, isTrue);
        expect(startOutcome!.bookingStatus, 'in_progress');
        completionLockService.setBookingStatus(
          bookingId,
          'in_progress',
          techId: contract.techId,
        );

        // ------------------------------------------------------------------
        // Step 6: Live Camera Completion Lock (gallery rejected; camera only)
        // ------------------------------------------------------------------
        expect(
          () => LiveCaptureSource.requireCamera('gallery'),
          throwsArgumentError,
        );

        final capturedPhoto =
            await completionLockService.captureLiveCompletionPhoto(
          bookingId: bookingId,
          techId: contract.techId,
        );
        expect(capturedPhoto, isNotNull);
        expect(capturedPhoto!.source, LiveCaptureSource.camera);

        final completionOutcome =
            await completionLockService.submitLiveCompletionPhoto(
          bookingId: bookingId,
          techId: contract.techId,
          photo: capturedPhoto,
        );
        expect(completionOutcome.completed, isTrue);
        expect(completionOutcome.bookingStatus, 'completed');
        expect(completionOutcome.payoutMovedToPendingLedger, isTrue);
        expect(completionOutcome.completionPhotoUrl, startsWith('https://'));

        // ------------------------------------------------------------------
        // Step 7: Tech Ledger Settlement (15% Fee / 85% Net) & Stock-Up Store Order
        // ------------------------------------------------------------------
        final grossCents = quote.subtotalPriceZar * 100;
        final expectedFeeCents = (grossCents * 0.15).round();
        final expectedNetCents = grossCents - expectedFeeCents;

        walletService.recordCompletedBookingSettlement(
          bookingId: bookingId,
          techId: contract.techId,
          grossAmountCents: grossCents,
          completionPhotoUrl: completionOutcome.completionPhotoUrl,
          idempotencyKey: 'e2e_settle_$bookingId',
        );

        final techAccount = walletService.getTechAccount(contract.techId);
        expect(techAccount.unpaidNetEarningsCents, expectedNetCents);
        expect(walletService.platformRevenueCents, expectedFeeCents);

        final initialBiabStock = storeService.products
            .firstWhere((p) => p.id == 'prod_biab_rose')
            .stockQuantity;
        final storeOrder = storeService.placeTechStoreOrder(
          techId: contract.techId,
          productIds: const <String>['prod_biab_rose'],
          pargoPickupPointCode: 'PARGO_CPT_CLAREMONT_01',
          idempotencyKey: 'e2e_store_ord_01',
        );
        expect(storeOrder.totalAmountZar, 240);
        expect(storeOrder.status, 'pending_fulfilment');
        expect(
          storeService.products
              .firstWhere((p) => p.id == 'prod_biab_rose')
              .stockQuantity,
          initialBiabStock - 1,
        );
        expect(
          walletService.getTechAccount(contract.techId).openStoreOrdersCents,
          24000,
        );

        // ------------------------------------------------------------------
        // Step 8: Client Cancellation (100% ABE Wallet, 0% Fee) + Closed-Loop Guard
        // ------------------------------------------------------------------
        final cancelOutcome = walletService.processCancellationSplit(
          bookingId: 'bk_e2e_cancel_01',
          clientId: clientId,
          techId: contract.techId,
          paidAmountCents: 40000, // R400 paid upfront
          cancelledByTech: false,
          idempotencyKey: 'e2e_cancel_100_0',
        );
        expect(cancelOutcome.clientWalletCreditedCents, 40000); // 100%
        expect(cancelOutcome.techCompensatedCents, 0); // 0%
        expect(walletService.getClientWallet(clientId).balanceCents, 40000);
        expect(
          walletService.getTechAccount(contract.techId).unpaidNetEarningsCents,
          expectedNetCents,
        );

        // Closed-loop wallet must never allow cash withdrawal
        expect(
          () => walletService.withdrawClientWalletToBank(
            clientId: clientId,
            amountCents: 10000,
          ),
          throwsUnsupportedError,
        );
      },
    );

    testWidgets(
      'AbeApp M6 shell keeps checkout confirmation PIN visible until View My Bookings and routes dashboard appointment tap to Start Lock',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          const AbeApp(
            previewMode: false,
            allowDevSwitcher: true,
            bypassAuthForTesting: true,
          ),
        );
        await tester.pumpAndSettle();

        // Tap first nearby artist card -> VisualContractDetailScreen
        final artistCard = find.byKey(const Key('artist_card_tech_cpt_01'));
        await tester.ensureVisible(artistCard);
        await tester.pumpAndSettle();
        await tester.tap(artistCard);
        await tester.pumpAndSettle();

        // Confirm booking -> opens ClientSlotPickerSheet
        final confirmBtn = find.byKey(const Key('booking_confirm_button'));
        await tester.ensureVisible(confirmBtn);
        await tester.tap(confirmBtn);
        await tester.pumpAndSettle();

        // Select first available slot chip and tap confirm_slot_button -> CheckoutPaymentScreen
        final slotPicker = find.byType(ClientSlotPickerSheet);
        expect(slotPicker, findsOneWidget);
        final firstSlotChip = find.descendant(
          of: slotPicker,
          matching: find.byWidgetPredicate(
            (w) =>
                w.key is ValueKey<String> &&
                (w.key as ValueKey<String>).value.startsWith('slot_chip_'),
          ),
        );
        if (firstSlotChip.evaluate().isNotEmpty) {
          await tester.ensureVisible(firstSlotChip.first);
          await tester.tap(firstSlotChip.first);
          await tester.pumpAndSettle();
          final slotConfirmBtn = find.byKey(const Key('confirm_slot_button'));
          await tester.ensureVisible(slotConfirmBtn);
          await tester.tap(slotConfirmBtn);
          await tester.pumpAndSettle();
        }

        // Complete payment -> must stay on Booking Confirmed with PIN & View My Bookings CTA
        final payBtn = find.byKey(const Key('checkout_pay_button'));
        await tester.ensureVisible(payBtn);
        await tester.tap(payBtn);
        await tester.pumpAndSettle();

        expect(find.text('Booking Confirmed'), findsOneWidget);
        expect(
          find.byKey(const Key('checkout_confirmed_pin_card')),
          findsOneWidget,
        );
        final doneBtn = find.byKey(const Key('checkout_done_button'));
        expect(doneBtn, findsOneWidget);

        await tester.ensureVisible(doneBtn);
        await tester.tap(doneBtn);
        await tester.pumpAndSettle();

        // Closes overlay and lands on Client Bookings tab with new booking
        expect(find.text('My Bookings'), findsOneWidget);
        expect(find.byKey(const Key('client_pin_box_bk_demo_02')), findsOneWidget);

        // Switch to Nail Tech role via Dev Role Switcher
        await tester.tap(find.byKey(const Key('dev_switch_view_button')));
        await tester.pumpAndSettle();
        final techRole = find.byKey(const Key('role_switch_tech'));
        await tester.ensureVisible(techRole);
        await tester.tap(techRole);
        await tester.pumpAndSettle();

        // Dashboard appointment card tap routes straight to TechStartAppointmentScreen
        final apptCard = find.byKey(const Key('dashboard_appt_bk_demo_01'));
        if (apptCard.evaluate().isNotEmpty) {
          await tester.ensureVisible(apptCard);
          await tester.tap(apptCard);
          await tester.pumpAndSettle();
          expect(find.text('Start Appointment'), findsOneWidget);
        }
      },
    );
  });
}

void main() {
  registerAbeLifecycleE2eTests();
}
