import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/booking/domain/models/booking_modifier.dart';
import 'package:abe_app/features/booking/domain/models/booking_venue_models.dart';
import 'package:abe_app/features/booking/domain/services/appointment_start_lock_service.dart';
import 'package:abe_app/features/payment/domain/models/payment_models.dart';
import 'package:abe_app/features/payment/domain/services/checkout_payment_service.dart';
import 'package:abe_app/features/payment/domain/services/payment_gateway_adapter.dart';
import 'package:abe_app/features/payment/presentation/screens/checkout_payment_screen.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:abe_app/features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  VisualContractItem buildSampleContract() {
    return VisualContractItem(
      id: 'vc_cpt_pay_01',
      techId: 'tech_naledi_01',
      techDisplayName: 'Naledi M.',
      techTierBadge: TechTierBadge.certifiedPro,
      photoUrl: 'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/biab_french.jpg',
      title: 'Sculpted Almond BIAB & Micro French',
      basePriceZar: 500,
      baseDurationMinutes: 90,
      city: 'CPT',
      venueId: 'venue_cpt_claremont_01',
      venueName: 'The Rose Atelier Studio',
      venueType: CommercialVenueType.verifiedStudio,
      styleCategory: 'BIAB & Structured Gel',
      allowedModifiers: const <ContractModifier>[],
    );
  }

  BookingVenueSelection buildVerifiedVenueSelection() {
    return BookingVenueSelection(
      venueType: BookingVenueType.verifiedStudio,
      verifiedStudioId: 'venue_cpt_claremont_01',
      venue: CommercialVenue(
        id: 'venue_cpt_claremont_01',
        name: 'The Rose Atelier Studio',
        city: 'CPT',
        suburb: 'Claremont',
        address: '42 Vineyard Road, Claremont, Cape Town',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
      ),
    );
  }

  BookingPriceQuote buildQuote({int totalZar = 500}) {
    final platformFee = (totalZar * 0.15).round();
    return BookingPriceQuote(
      basePriceZar: totalZar,
      baseDurationMinutes: 90,
      modifiersPriceZar: 0,
      modifiersDurationMinutes: 0,
      subtotalPriceZar: totalZar,
      voucherDiscountZar: 0,
      totalPayableZar: totalZar,
      totalDurationMinutes: 90,
      platformFeeZar: platformFee,
      techNetPayoutZar: totalZar - platformFee,
      selectedLineItems: const <BookingModifierLineItem>[],
    );
  }

  group('CheckoutPaymentService (Peach Payments Growth Plan)', () {
    test(
      'auto-applies voucher + closed-loop Glossit Wallet before charging remainder via Peach Payments Card with tokenisation and deviceId',
      () async {
        final walletService = WalletAndLedgerService();
        walletService.creditClientWallet(
          clientId: 'client_zara',
          amountCents: 15000, // R150 wallet credit
          idempotencyKey: 'seed_wallet_zara',
          reason: 'Prior refund credit',
        );
        final lockService = AppointmentStartLockService();
        final paymentService = CheckoutPaymentService(
          walletService: walletService,
          startLockService: lockService,
        );

        // R500 subtotal - R100 (R1_EVENT) - R150 wallet = R250 due via Peach Payments
        final req = PaymentCheckoutRequest(
          bookingId: 'bk_pp_001',
          clientId: 'client_zara',
          techId: 'tech_naledi_01',
          clientEmail: 'zara@glossit.co.za',
          quote: buildQuote(totalZar: 500),
          venueSelection: buildVerifiedVenueSelection(),
          paymentMethod: PaymentMethodType.card,
          preferredCardOrEftProvider: PaymentGatewayProvider.peachPayments,
          voucherCode: 'R1_EVENT',
          saveCardForFutureBookings: true,
          deviceId: 'dev_cpt_iphone_001',
          idempotencyKey: 'idem_pp_001',
        );

        final pending = await paymentService.initiateCheckout(req);
        expect(pending.status, 'pending_gateway');
        expect(pending.grossTotalZarCents, 50000);
        expect(pending.voucherDiscountZarCents, 10000);
        expect(pending.walletAppliedZarCents, 15000);
        expect(pending.gatewayChargedZarCents, 25000);
        expect(pending.provider, PaymentGatewayProvider.peachPayments);
        expect(pending.session?.metadata['deviceId'], 'dev_cpt_iphone_001');
        expect(
          walletService.getClientWallet('client_zara').balanceCents,
          0,
        );

        final confirmed = await paymentService.confirmGatewayPayment(
          idempotencyKey: 'idem_pp_001',
        );
        expect(confirmed.isConfirmed, isTrue);
        expect(confirmed.savedCardToken, isNotNull);
        expect(confirmed.savedCardToken!.last4, '5555');
        expect(confirmed.clientBookingPin, isNotNull);
        expect(confirmed.clientBookingPin!.length, 4);

        // Idempotent replay returns exact same receipt without double debit
        final replay = await paymentService.initiateCheckout(req);
        expect(replay.reference, confirmed.reference);
        expect(replay.clientBookingPin, confirmed.clientBookingPin);
      },
    );

    test(
      'supports Peach Payments Instant EFT / Pay by Bank and injectable createSessionTransport callback',
      () async {
        Map<String, dynamic>? capturedPayload;
        final peachAdapter = PeachPaymentsGatewayAdapter(
          entityId: '8ac7a4ca_abe_sandbox_entity',
          createSessionTransport: (payload) async {
            capturedPayload = payload;
            return <String, dynamic>{
              'sessionId': 'cf_pp_session_002',
              'reference': 'GLOSSIT_PP_CUSTOM_002',
              'authorizationUrl':
                  'https://eu-test.oppwa.com/v1/checkouts/cf_pp_session_002',
              'status': 'pending',
              'metadata': <String, String>{'serverAuthoritative': 'true'},
            };
          },
        );
        final walletService = WalletAndLedgerService();
        final lockService = AppointmentStartLockService();
        final paymentService = CheckoutPaymentService(
          walletService: walletService,
          startLockService: lockService,
          peachAdapter: peachAdapter,
        );

        final eftReq = PaymentCheckoutRequest(
          bookingId: 'bk_pp_002',
          clientId: 'client_lerato',
          techId: 'tech_naledi_01',
          clientEmail: 'lerato@glossit.co.za',
          quote: buildQuote(totalZar: 600),
          venueSelection: buildVerifiedVenueSelection(),
          paymentMethod: PaymentMethodType.instantEft,
          deviceId: 'dev_jhb_android_002',
          idempotencyKey: 'idem_pp_002',
        );

        final eftPending = await paymentService.initiateCheckout(eftReq);
        expect(eftPending.provider, PaymentGatewayProvider.peachPayments);
        expect(eftPending.method, PaymentMethodType.instantEft);
        expect(eftPending.gatewayChargedZarCents, 60000);
        expect(eftPending.reference, 'GLOSSIT_PP_CUSTOM_002');
        expect(
          eftPending.session?.metadata['serverAuthoritative'],
          'true',
        );
        expect(capturedPayload, isNotNull);
        expect(capturedPayload!['method'], 'instant_eft');
        expect(
          (capturedPayload!['metadata'] as Map<String, String>)['deviceId'],
          'dev_jhb_android_002',
        );

        final eftConfirmed = await paymentService.confirmGatewayPayment(
          idempotencyKey: 'idem_pp_002',
        );
        expect(eftConfirmed.isConfirmed, isTrue);
      },
    );

    test(
      'lifts BookingLifecycleService fields and unwraps nested checkoutSession response',
      () async {
        Map<String, dynamic>? capturedPayload;
        final peachAdapter = PeachPaymentsGatewayAdapter(
          entityId: '8ac7a4ca_abe_sandbox_entity',
          createSessionTransport: (payload) async {
            capturedPayload = payload;
            return <String, dynamic>{
              'bookingId': 'bk_nested_01',
              'status': 'pending_payment',
              'checkoutSession': <String, dynamic>{
                'provider': 'peach_payments',
                'entityId': '8ac7a4ca_abe_sandbox_entity',
                'shopperResultUrl': 'https://glossit.co.za/checkout/peach-return',
                'reference': 'GLOSSIT_PP_BKNESTED01',
                'amountDueZarCents': 35000,
                'currency': 'ZAR',
                'bookingId': 'bk_nested_01',
              },
            };
          },
        );
        final walletService = WalletAndLedgerService();
        walletService.creditClientWallet(
          clientId: 'client_nested',
          amountCents: 10000,
          idempotencyKey: 'seed_nested_wallet',
          reason: 'Prior credit',
        );
        final paymentService = CheckoutPaymentService(
          walletService: walletService,
          startLockService: AppointmentStartLockService(),
          peachAdapter: peachAdapter,
        );

        final mod = BookingModifier(
          id: 'mod_soak_off',
          name: 'Own Soak-Off / Removal',
          priceZar: 80,
          durationMinutes: 25,
        );
        final quote = BookingPriceQuote(
          basePriceZar: 420,
          baseDurationMinutes: 90,
          modifiersPriceZar: 80,
          modifiersDurationMinutes: 25,
          subtotalPriceZar: 500,
          voucherDiscountZar: 50,
          totalPayableZar: 450,
          totalDurationMinutes: 115,
          platformFeeZar: 68,
          techNetPayoutZar: 382,
          selectedLineItems: <BookingModifierLineItem>[
            BookingModifierLineItem(
              modifier: mod,
              quantity: 1,
              linePriceZar: 80,
              lineDurationMinutes: 25,
            ),
          ],
          appliedVoucherCode: 'GLOSSITWELCOME50',
        );

        final scheduledAt = DateTime.utc(2026, 12, 15, 11, 30);
        final req = PaymentCheckoutRequest(
          bookingId: 'bk_nested_01',
          clientId: 'client_nested',
          techId: 'tech_naledi_01',
          clientEmail: 'nested@glossit.co.za',
          quote: quote,
          venueSelection: buildVerifiedVenueSelection(),
          paymentMethod: PaymentMethodType.card,
          voucherCode: 'GLOSSITWELCOME50',
          maxWalletToApplyCents: 10000,
          deviceId: 'dev_nested_01',
          idempotencyKey: 'idem_nested_01',
        );

        final pending = await paymentService.initiateCheckout(
          req,
          lookId: 'vc_cpt_pay_01',
          scheduledAt: scheduledAt,
        );

        expect(pending.reference, 'GLOSSIT_PP_BKNESTED01');
        expect(pending.session?.status, 'pending_payment');
        expect(pending.session?.sessionId, 'pp_checkout_GLOSSIT_PP_BKNESTED01');
        expect(capturedPayload, isNotNull);
        expect(capturedPayload!['lookId'], 'vc_cpt_pay_01');
        expect(
          capturedPayload!['scheduledAtIso'],
          scheduledAt.toUtc().toIso8601String(),
        );
        expect(capturedPayload!['venueId'], 'venue_cpt_claremont_01');
        expect(capturedPayload!['venueType'], 'verified_studio');
        expect(capturedPayload!['voucherCode'], 'GLOSSITWELCOME50');
        expect(capturedPayload!['maxWalletToApplyCents'], 10000);
        expect(capturedPayload!['deviceId'], 'dev_nested_01');
        expect(
          capturedPayload!['selectedModifierIds'],
          const <String>['mod_soak_off'],
        );

        // Also test adapter directly with visualContractItemId and applyWallet in metadata.
        await peachAdapter.createCheckoutSession(
          bookingId: 'bk_direct_01',
          clientId: 'client_nested',
          clientEmail: 'nested@glossit.co.za',
          amountDueZarCents: 35000,
          method: PaymentMethodType.card,
          idempotencyKey: 'idem_direct_01',
          metadata: const <String, String>{
            'visualContractItemId': 'vc_fallback_01',
            'scheduledAtIso': '2026-12-16T09:00:00.000Z',
            'applyWallet': 'true',
          },
        );
        expect(capturedPayload!['lookId'], 'vc_fallback_01');
        expect(capturedPayload!['applyWallet'], isTrue);
      },
    );

    test(
      'confirms immediately when closed-loop Glossit Wallet covers 100% and rejects secret keys in Peach adapter',
      () async {
        expect(
          () => PeachPaymentsGatewayAdapter(entityId: 'sk_live_forbidden'),
          throwsArgumentError,
        );
        expect(
          () => PeachPaymentsGatewayAdapter(entityId: 'whsec_forbidden'),
          throwsArgumentError,
        );

        final walletService = WalletAndLedgerService();
        walletService.creditClientWallet(
          clientId: 'client_mia',
          amountCents: 60000,
          idempotencyKey: 'seed_wallet_mia',
          reason: 'Tech cancellation credit',
        );
        final lockService = AppointmentStartLockService();
        final paymentService = CheckoutPaymentService(
          walletService: walletService,
          startLockService: lockService,
        );

        final receipt = await paymentService.initiateCheckout(
          PaymentCheckoutRequest(
            bookingId: 'bk_wallet_full',
            clientId: 'client_mia',
            techId: 'tech_naledi_01',
            clientEmail: 'mia@glossit.co.za',
            quote: buildQuote(totalZar: 450),
            venueSelection: buildVerifiedVenueSelection(),
            paymentMethod: PaymentMethodType.walletFullCover,
            idempotencyKey: 'idem_wallet_full',
          ),
        );

        expect(receipt.isConfirmed, isTrue);
        expect(receipt.provider, PaymentGatewayProvider.abeWallet);
        expect(receipt.walletAppliedZarCents, 45000);
        expect(receipt.gatewayChargedZarCents, 0);
        expect(receipt.clientBookingPin, isNotNull);
        expect(walletService.getClientWallet('client_mia').balanceCents, 15000);
      },
    );
  });

  group('CheckoutPaymentScreen Widget Tests (Peach Payments Growth Plan)', () {
    testWidgets(
      'applies voucher + Glossit Wallet, selects Peach Instant EFT / Capitec Pay, confirms booking and displays 4-digit PIN',
      (WidgetTester tester) async {
        final walletService = WalletAndLedgerService();
        walletService.creditClientWallet(
          clientId: 'client_ui_01',
          amountCents: 10000, // R100
          idempotencyKey: 'seed_ui_wallet',
          reason: 'Refund credit',
        );
        final paymentService = CheckoutPaymentService(
          walletService: walletService,
          startLockService: AppointmentStartLockService(),
        );

        PaymentCheckoutReceipt? confirmedReceipt;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: CheckoutPaymentScreen(
              bookingId: 'bk_ui_01',
              clientId: 'client_ui_01',
              clientEmail: 'client@glossit.co.za',
              contract: buildSampleContract(),
              quote: buildQuote(totalZar: 500),
              venueSelection: buildVerifiedVenueSelection(),
              paymentService: paymentService,
              onCheckoutConfirmed: (receipt) => confirmedReceipt = receipt,
            ),
          ),
        );

        expect(find.text('Secure ZAR Checkout'), findsOneWidget);
        expect(find.text('Pay R400 Securely'), findsOneWidget);
        expect(find.byKey(const Key('payment_method_payjustnow')), findsNothing);
        expect(find.textContaining('Paystack'), findsNothing);
        expect(find.textContaining('Visual Contract'), findsNothing);
        expect(find.textContaining('GLOSSIT_CARE_50'), findsOneWidget);
        expect(find.textContaining('100% Glossit Wallet'), findsOneWidget);

        // Apply R1_EVENT voucher (R100 off -> R300 remaining)
        await tester.enterText(
          find.byKey(const Key('checkout_voucher_input')),
          'R1_EVENT',
        );
        await tester.tap(find.byKey(const Key('checkout_apply_voucher_button')));
        await tester.pumpAndSettle();

        expect(find.text('Pay R300 Securely'), findsOneWidget);

        // Select Peach Instant EFT / Pay by Bank / Capitec Pay
        final eftOption = find.byKey(const Key('payment_method_eft'));
        await tester.ensureVisible(eftOption);
        await tester.tap(eftOption);
        await tester.pumpAndSettle();

        // Tap Pay R300 Securely
        final payButton = find.byKey(const Key('checkout_pay_button'));
        await tester.ensureVisible(payButton);
        await tester.tap(payButton);
        await tester.pumpAndSettle();

        expect(find.text('Booking Confirmed'), findsOneWidget);
        expect(
          find.byKey(const Key('checkout_confirmed_pin_card')),
          findsOneWidget,
        );
        expect(confirmedReceipt, isNotNull);
        expect(confirmedReceipt!.provider, PaymentGatewayProvider.peachPayments);
        expect(confirmedReceipt!.method, PaymentMethodType.instantEft);
        expect(confirmedReceipt!.gatewayChargedZarCents, 30000);
      },
    );

    testWidgets(
      'meets Flutter tap target, labelled target, and text contrast accessibility guidelines on CheckoutPaymentScreen',
      (WidgetTester tester) async {
        final semanticsHandle = tester.ensureSemantics();
        try {
          final walletService = WalletAndLedgerService();
          final paymentService = CheckoutPaymentService(
            walletService: walletService,
            startLockService: AppointmentStartLockService(),
          );

          await tester.pumpWidget(
            MaterialApp(
              theme: AbeTheme.lightTheme,
              home: CheckoutPaymentScreen(
                bookingId: 'bk_a11y_01',
                clientId: 'client_a11y_01',
                clientEmail: 'a11y@glossit.co.za',
                contract: buildSampleContract(),
                quote: buildQuote(totalZar: 450),
                venueSelection: buildVerifiedVenueSelection(),
                paymentService: paymentService,
              ),
            ),
          );
          await tester.pumpAndSettle();

          await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
          await expectLater(tester, meetsGuideline(iOSTapTargetGuideline));
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          await expectLater(tester, meetsGuideline(textContrastGuideline));
        } finally {
          semanticsHandle.dispose();
        }
      },
    );

    test(
      'security audit checks: blocks extended residential terms, rejects invalid email/card expiry/unverified venue, and preserves wallet on voucher error',
      () async {
        expect(
          () => CommercialVenue(
            id: 'ven_bad_01',
            name: 'Private Residential Loft',
            address: '12 Oak Lane',
            suburb: 'Sea Point',
            city: 'CPT',
            type: CommercialVenueType.verifiedStudio,
            isVerified: true,
          ),
          throwsArgumentError,
        );

        expect(
          () => SavedCardToken(
            id: 'card_bad_yr',
            clientId: 'client_01',
            provider: PaymentGatewayProvider.peachPayments,
            authorizationCode: 'AUTH_test',
            last4: '4242',
            cardBrand: 'Visa',
            expiryMonth: '12',
            expiryYear: 'abcd',
          ),
          throwsArgumentError,
        );

        expect(
          () => PaymentCheckoutRequest(
            bookingId: 'bk_bad_email',
            clientId: 'client_01',
            techId: 'tech_naledi_01',
            clientEmail: 'not-an-email@invalid',
            quote: buildQuote(totalZar: 400),
            venueSelection: buildVerifiedVenueSelection(),
            paymentMethod: PaymentMethodType.card,
            idempotencyKey: 'idem_bad_email',
          ),
          throwsArgumentError,
        );

        final walletService = WalletAndLedgerService();
        walletService.creditClientWallet(
          clientId: 'client_guard',
          amountCents: 10000,
          idempotencyKey: 'seed_guard_wallet',
          reason: 'Guard test credit',
        );
        final paymentService = CheckoutPaymentService(
          walletService: walletService,
          startLockService: AppointmentStartLockService(),
        );

        expect(
          () => BookingVenueSelection(
            venueType: BookingVenueType.verifiedStudio,
            verifiedStudioId: 'venue_unverified_01',
            venue: CommercialVenue(
              id: 'venue_unverified_01',
              name: 'Pending Commercial Studio',
              city: 'CPT',
              suburb: 'Sea Point',
              address: '99 Main Road, Sea Point, Cape Town',
              type: CommercialVenueType.verifiedStudio,
              isVerified: false,
            ),
          ),
          throwsArgumentError,
        );

        await expectLater(
          paymentService.initiateCheckout(
            PaymentCheckoutRequest(
              bookingId: 'bk_guard_01',
              clientId: 'client_guard',
              techId: 'tech_naledi_01',
              clientEmail: 'guard@glossit.co.za',
              quote: buildQuote(totalZar: 450),
              venueSelection: buildVerifiedVenueSelection(),
              paymentMethod: PaymentMethodType.card,
              voucherCode: 'INVALID_VOUCHER_99',
              idempotencyKey: 'idem_guard_01',
            ),
          ),
          throwsStateError,
        );
        // Wallet must remain intact if pre-flight voucher validation fails.
        expect(walletService.getClientWallet('client_guard').balanceCents, 10000);
      },
    );
  });
}
