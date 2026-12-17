import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/core/uac/uac_permission_matrix.dart';
import 'package:abe_app/features/admin/data/admin_firestore_repository.dart';
import 'package:abe_app/features/admin/domain/models/audition_rubric_model.dart';
import 'package:abe_app/features/admin/domain/services/admin_command_service.dart';
import 'package:abe_app/features/admin/presentation/views/disputes_safety_view.dart';
import 'package:abe_app/features/admin/presentation/views/overview_finance_view.dart';
import 'package:abe_app/features/admin/presentation/widgets/certified_pro_rubric_sheet.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/booking/domain/models/booking_modifier.dart';
import 'package:abe_app/features/booking/domain/models/booking_venue_models.dart';
import 'package:abe_app/features/booking/domain/services/appointment_completion_lock_service.dart';
import 'package:abe_app/features/booking/domain/services/appointment_start_lock_service.dart';
import 'package:abe_app/features/booking/presentation/screens/client_bookings_screen.dart';
import 'package:abe_app/features/booking/presentation/screens/tech_complete_appointment_screen.dart';
import 'package:abe_app/features/booking/presentation/screens/tech_jobs_screen.dart';
import 'package:abe_app/features/calendar/domain/models/calendar_models.dart';
import 'package:abe_app/features/calendar/presentation/widgets/client_slot_picker_sheet.dart';
import 'package:abe_app/features/disputes/domain/services/dispute_resolution_service.dart';
import 'package:abe_app/features/payment/domain/models/payment_models.dart';
import 'package:abe_app/features/payment/domain/services/checkout_payment_service.dart';
import 'package:abe_app/features/payment/presentation/screens/checkout_payment_screen.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/profile/presentation/screens/account_profile_screen.dart';
import 'package:abe_app/features/salon_partner/domain/services/salon_partner_portal_service.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:abe_app/features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _DryRunPayoutRepo extends AdminFirestoreRepository {
  @override
  Future<Map<String, dynamic>> runWeeklyPayoutBatchViaFunction() async {
    return <String, dynamic>{
      'ok': true,
      'mode': 'local_domain',
      'batchId': 'batch_dry_run_accept',
    };
  }
}

void main() {
  group('Wave A Acceptance', () {
    testWidgets(
      'CheckoutPaymentScreen confirmation keeps 4-digit PIN visible until View My Bookings CTA and disables Back',
      (WidgetTester tester) async {
        final walletService = WalletAndLedgerService();
        final startLockService = AppointmentStartLockService();
        final paymentService = CheckoutPaymentService(
          walletService: walletService,
          startLockService: startLockService,
        );

        final look = VisualContractItem(
          id: 'look_accept_01',
          techId: 'tech_cpt_01',
          techDisplayName: 'Nadia Jacobs',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl: 'https://assets.glossit.co.za/looks/biab_rose.jpg',
          title: 'Rose Quartz BIAB Overlay',
          basePriceZar: 450,
          baseDurationMinutes: 90,
          city: 'CPT',
          venueId: 'venue_cpt_01',
          venueName: 'Atelier Rose Studio, Sea Point',
          venueType: CommercialVenueType.verifiedStudio,
        );
        final quote = const BookingPriceQuote(
          basePriceZar: 450,
          baseDurationMinutes: 90,
          modifiersPriceZar: 0,
          modifiersDurationMinutes: 0,
          subtotalPriceZar: 450,
          voucherDiscountZar: 0,
          totalPayableZar: 450,
          totalDurationMinutes: 90,
          platformFeeZar: 68,
          techNetPayoutZar: 382,
          selectedLineItems: <BookingModifierLineItem>[],
        );
        final venue = CommercialVenue(
          id: 'venue_cpt_01',
          name: 'Atelier Rose Studio, Sea Point',
          city: 'CPT',
          suburb: 'Sea Point',
          address: '101 Regent Road, Sea Point, Cape Town',
          type: CommercialVenueType.verifiedStudio,
          isVerified: true,
        );
        final venueSelection = BookingVenueSelection(
          venueType: BookingVenueType.verifiedStudio,
          venue: venue,
          verifiedStudioId: venue.id,
        );

        PaymentCheckoutReceipt? confirmedReceipt;
        var viewBookingsTapped = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: CheckoutPaymentScreen(
              bookingId: 'bk_accept_checkout_01',
              clientId: 'client_accept_01',
              clientEmail: 'zara@glossit.co.za',
              contract: look,
              quote: quote,
              venueSelection: venueSelection,
              paymentService: paymentService,
              scheduledAt: DateTime.utc(2026, 12, 22, 10, 0),
              onBack: () {},
              onCheckoutConfirmed: (receipt) => confirmedReceipt = receipt,
              onViewBookings: () => viewBookingsTapped = true,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('checkout_scheduled_datetime_label')),
          findsOneWidget,
        );

        final payButton = find.byKey(const Key('checkout_pay_button'));
        await tester.ensureVisible(payButton);
        await tester.tap(payButton);
        await tester.pumpAndSettle();

        expect(confirmedReceipt, isNotNull);
        expect(confirmedReceipt!.clientBookingPin, isNotNull);
        expect(
          find.byKey(const Key('checkout_confirmed_pin_card')),
          findsOneWidget,
        );
        expect(find.text(confirmedReceipt!.clientBookingPin!), findsOneWidget);

        final backBtn = tester.widget<IconButton>(
          find.byKey(const Key('checkout_back_button')),
        );
        expect(backBtn.onPressed, isNull);
        expect(viewBookingsTapped, isFalse);

        final doneButton = find.byKey(const Key('checkout_done_button'));
        expect(find.text('View My Bookings'), findsOneWidget);
        await tester.ensureVisible(doneButton);
        await tester.tap(doneButton);
        await tester.pumpAndSettle();

        expect(viewBookingsTapped, isTrue);
      },
    );

    testWidgets(
      'TechJobsScreen blockout sync updates TechAvailabilitySchedule and blocks overlapping ClientSlotPickerSheet slots',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final today = DateTime(now.year, now.month, now.day);
        final todayKey = TechAvailabilitySchedule.dateKey(today);

        TechAvailabilitySchedule? syncedSchedule;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechJobsScreen(
              bookings: const <ActiveBookingSummary>[],
              schedule: TechAvailabilitySchedule.defaultStudio(
                techId: 'tech_cpt_sync',
              ),
              onScheduleChanged: (next) => syncedSchedule = next,
              onStartAppointment: (_) {},
              onCompleteAppointment: (_) {},
              onTechCancelBooking: (_) {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('tech_cal_block_window')));
        await tester.pumpAndSettle();

        // Default sheet window is 13:00 - 14:00 (780 - 840 minutes).
        await tester.tap(find.byKey(const Key('save_blockout_button')));
        await tester.pumpAndSettle();

        expect(syncedSchedule, isNotNull);
        expect(syncedSchedule!.blockedWindowsByDate[todayKey], isNotNull);
        expect(syncedSchedule!.blockedWindowsByDate[todayKey], hasLength(1));

        // Mount ClientSlotPickerSheet with the synced schedule and verify 13:00 is blocked.
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              body: ClientSlotPickerSheet(
                schedule: syncedSchedule!,
                totalServiceDurationMinutes: 60,
                initialDate: today,
                now: DateTime(today.year, today.month, today.day, 8, 0),
                daysToShow: 1,
                availableVenues: const <String>['Atelier Rose Studio'],
                onSlotConfirmed: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('13:00'), findsNothing);
        expect(find.text('09:00'), findsOneWidget);
      },
    );

    testWidgets(
      'TechCompleteAppointmentScreen offline queue flush resolves outcome matching widget.bookingId',
      (WidgetTester tester) async {
        final gateway = SimulatedCompletionPhotoUploadGateway(isOnline: false);
        final completionService = AppointmentCompletionLockService(
          uploadGateway: gateway,
        );
        completionService.setBookingStatus(
          'bk_other_01',
          'in_progress',
          techId: 'tech_cpt_01',
        );
        completionService.setBookingStatus(
          'bk_target_02',
          'in_progress',
          techId: 'tech_cpt_01',
        );

        final p1 = await completionService.captureLiveCompletionPhoto(
          bookingId: 'bk_other_01',
          techId: 'tech_cpt_01',
        );
        final p2 = await completionService.captureLiveCompletionPhoto(
          bookingId: 'bk_target_02',
          techId: 'tech_cpt_01',
        );
        await completionService.submitLiveCompletionPhoto(
          bookingId: 'bk_other_01',
          techId: 'tech_cpt_01',
          photo: p1!,
        );
        await completionService.submitLiveCompletionPhoto(
          bookingId: 'bk_target_02',
          techId: 'tech_cpt_01',
          photo: p2!,
        );

        expect(completionService.offlineQueue.pendingItems, hasLength(2));

        // Signal returns.
        gateway.isOnline = true;
        AppointmentCompletionOutcome? completedOutcome;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechCompleteAppointmentScreen(
              bookingId: 'bk_target_02',
              techId: 'tech_cpt_01',
              clientName: 'Leila Adams',
              lookTitle: 'French Almond BIAB',
              netEarningsZar: 382,
              completionService: completionService,
              onAppointmentCompleted: (outcome) => completedOutcome = outcome,
            ),
          ),
        );
        await tester.pumpAndSettle();

        final flushButton = find.byKey(const Key('flush_offline_queue_button'));
        await tester.scrollUntilVisible(
          flushButton,
          300,
          scrollable: find.byType(Scrollable),
        );
        await tester.tap(flushButton);
        await tester.pumpAndSettle();

        expect(completedOutcome, isNotNull);
        expect(completedOutcome!.completed, isTrue);
        expect(completedOutcome!.completionPhotoUrl, contains('bk_target_02'));
        expect(
          completedOutcome!.completionPhotoUrl,
          isNot(contains('bk_other_01')),
        );
        expect(find.text('Booking Completed'), findsOneWidget);
      },
    );
  });

  group('Wave B Acceptance', () {
    test(
      'Partner Salon hourlyChairRateCents 30-min pro-rating, 35% cap, and 3-line ledger (0% Founding vs 15% Standard)',
      () {
        final portalService = SalonPartnerPortalService();
        // R80/hr (8000 cents) for 75 min -> 3 half-hour blocks -> R120 (12000 cents).
        final chairFeeCents = portalService.calculateProRatedChairFeeCents(
          hourlyChairRateCents: 8000,
          durationMinutes: 75,
        );
        expect(chairFeeCents, 12000);

        // 12000 / 35000 = 34.28% <= 35% (compliant); 12000 / 30000 = 40% > 35% (blocked).
        expect(
          portalService.isChairFeeCompliantForLook(
            lookPriceCents: 35000,
            hourlyChairRateCents: 8000,
            durationMinutes: 75,
          ),
          isTrue,
        );
        expect(
          portalService.isChairFeeCompliantForLook(
            lookPriceCents: 30000,
            hourlyChairRateCents: 8000,
            durationMinutes: 75,
          ),
          isFalse,
        );

        final wallet = WalletAndLedgerService();
        // Founding Artist (< 3 completed bookings): 0% platform fee + Partner Salon chair fee.
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_founding_partner_01',
          techId: 'tech_founding',
          grossAmountCents: 40000,
          chairFeeCents: chairFeeCents,
          salonVenueId: 'venue_cpt_claremont_02',
          artistCompletedBookingsCount: 0,
          completionPhotoUrl: 'https://assets.glossit.co.za/completions/f1.jpg',
          idempotencyKey: 'accept_settle_founding_01',
        );
        expect(wallet.platformRevenueCents, 0);
        expect(wallet.getSalonPendingPayoutCents('venue_cpt_claremont_02'), 12000);
        expect(wallet.getTechAccount('tech_founding').unpaidNetEarningsCents, 28000);

        // Standard Artist (>= 3 completed bookings): 15% platform fee + Partner Salon chair fee.
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_standard_partner_02',
          techId: 'tech_standard',
          grossAmountCents: 40000,
          chairFeeCents: chairFeeCents,
          salonVenueId: 'venue_cpt_claremont_02',
          artistCompletedBookingsCount: 3,
          completionPhotoUrl: 'https://assets.glossit.co.za/completions/s1.jpg',
          idempotencyKey: 'accept_settle_standard_02',
        );
        expect(wallet.platformRevenueCents, 6000);
        expect(wallet.getSalonPendingPayoutCents('venue_cpt_claremont_02'), 24000);
        expect(wallet.getTechAccount('tech_standard').unpaidNetEarningsCents, 22000);

        // Exceeding 35% cap is rejected at ledger settlement as well.
        expect(
          () => wallet.recordCompletedBookingSettlement(
            bookingId: 'bk_overcap_03',
            techId: 'tech_standard',
            grossAmountCents: 40000,
            chairFeeCents: 15000,
            salonVenueId: 'venue_cpt_claremont_02',
            artistCompletedBookingsCount: 3,
            completionPhotoUrl: 'https://assets.glossit.co.za/completions/o1.jpg',
            idempotencyKey: 'accept_settle_overcap_03',
          ),
          throwsArgumentError,
        );
      },
    );

    testWidgets(
      'AccountProfileScreen routes AbeAppRole.salonPartner to Payout & Addendum Status instead of Saved Cards',
      (WidgetTester tester) async {
        final salonVenue = CommercialVenue(
          id: 'venue_jhb_bryanston_02',
          name: 'Bryanston Blush Nail Bar',
          city: 'JHB',
          suburb: 'Bryanston',
          address: '12 Hobart Road, Bryanston, Johannesburg',
          type: CommercialVenueType.partnerSalon,
          isVerified: true,
          hourlyChairRateCents: 8500,
          addendumAccepted: true,
          receptionCheckInReady: false,
          bankDetailsVerified: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: AccountProfileScreen(
              userFullName: 'Bryanston Host',
              userEmail: 'host@bryanstonnails.co.za',
              activeCityFilter: 'JHB',
              activeRole: AbeAppRole.salonPartner,
              previewMode: false,
              salonVenue: salonVenue,
              onCityChanged: (_) {},
              onRoleSelected: (_) {},
              onOpenAuth: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('profile_menu_cards')), findsNothing);
        expect(find.text('Saved Cards'), findsNothing);
        expect(
          find.byKey(const Key('profile_menu_salon_payout_addendum')),
          findsOneWidget,
        );
      },
    );
  });

  group('Wave C Acceptance', () {
    testWidgets(
      'CertifiedProRubricSheet starts unselected (0/6 scored, submit disabled) until all 6 standards are scored',
      (WidgetTester tester) async {
        final artist = TechProfile(
          userId: 'tech_audition_01',
          displayName: 'Thandi Mokoena',
          tierBadge: TechTierBadge.rising,
          verifiedStudioId: 'venue_jhb_01',
          city: 'JHB',
        );
        CertifiedProRubricSubmission? submitted;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: CertifiedProRubricSheet(
                  artist: artist,
                  onSubmit: (res) => submitted = res,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(
          find.text('Live Score: 0 / 12 • 0 / 6 STANDARDS SCORED'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('rubric_incomplete_hint')), findsOneWidget);

        final submitWidget = tester.widget<ElevatedButton>(
          find.byKey(const Key('rubric_submit_button')),
        );
        expect(submitWidget.onPressed, isNull);
        expect(submitted, isNull);

        for (final standard in CertifiedProRubricStandard.values) {
          final chip = find.byKey(Key('rubric_${standard.code}_2'));
          await tester.ensureVisible(chip);
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }

        final enabledSubmit = tester.widget<ElevatedButton>(
          find.byKey(const Key('rubric_submit_button')),
        );
        expect(enabledSubmit.onPressed, isNotNull);

        await tester.ensureVisible(find.byKey(const Key('rubric_submit_button')));
        await tester.tap(find.byKey(const Key('rubric_submit_button')));
        await tester.pumpAndSettle();

        expect(submitted, isNotNull);
        expect(submitted!.cuticleNeatnessScore, 2);
        expect(submitted!.photoHonestyScore, 2);
      },
    );

    testWidgets(
      'DisputesSafetyView Resolve No-Show persists booking status and rolls back on Firestore failure',
      (WidgetTester tester) async {
        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);
        final disputes = DisputeResolutionService(
          uacMatrix: uac,
          walletService: wallet,
          adminCommandService: admin,
        );

        final targetRec = admin.cancellationAbuseRecords.firstWhere(
          (r) => r.isNoShowReview && (r.latestBookingId ?? '').isNotEmpty,
        );
        var shouldSucceed = false;
        String? updatedBookingId;
        String? updatedStatus;
        String? lastFeedback;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: DisputesSafetyView(
                  actorId: 'admin_rio',
                  actorUacGroup: AbeUacGroupId.superAdmin.code,
                  disputeService: disputes,
                  adminService: admin,
                  onNotifyFeedback: (msg, {bool isError = false}) {
                    lastFeedback = msg;
                  },
                  onUpdateBookingStatus: ({
                    required String bookingId,
                    required String status,
                  }) async {
                    updatedBookingId = bookingId;
                    updatedStatus = status;
                    return FirebaseWriteResult(
                      success: shouldSucceed,
                      errorMessage: shouldSucceed
                          ? null
                          : 'Simulated Firestore booking write failure.',
                    );
                  },
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // 1. Failure triggers rollback to no_show_review.
        final resolveBtn = find.byKey(Key('admin_noshow_resolve_${targetRec.id}'));
        await tester.ensureVisible(resolveBtn);
        await tester.tap(resolveBtn);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();

        expect(updatedBookingId, targetRec.latestBookingId);
        expect(updatedStatus, 'cancelled_by_client');
        expect(lastFeedback, contains('Simulated Firestore booking write failure'));
        final afterFailure = admin.cancellationAbuseRecords
            .firstWhere((r) => r.id == targetRec.id);
        expect(afterFailure.isNoShowReview, isTrue);

        // 2. Success persists cancelled_by_client.
        shouldSucceed = true;
        await tester.ensureVisible(resolveBtn);
        await tester.tap(resolveBtn);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();

        final afterSuccess = admin.cancellationAbuseRecords
            .firstWhere((r) => r.id == targetRec.id);
        expect(afterSuccess.bookingStatus, 'cancelled_by_client');
      },
    );

    testWidgets(
      'OverviewFinanceView filters KPI telemetry by cityFilter and displays dry-run batch notice',
      (WidgetTester tester) async {
        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);

        final cptTech = admin.artists.firstWhere((a) => a.city == 'CPT');
        final jhbTech = admin.artists.firstWhere((a) => a.city == 'JHB');

        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_accept_cpt_100',
          techId: cptTech.userId,
          grossAmountCents: 50000, // R500 CPT
          artistCompletedBookingsCount: 3,
          completionPhotoUrl: 'https://assets.glossit.co.za/completions/c1.jpg',
          idempotencyKey: 'accept_city_cpt_100',
        );
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_accept_jhb_200',
          techId: jhbTech.userId,
          grossAmountCents: 90000, // R900 JHB
          artistCompletedBookingsCount: 3,
          completionPhotoUrl: 'https://assets.glossit.co.za/completions/j1.jpg',
          idempotencyKey: 'accept_city_jhb_200',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: OverviewFinanceView(
                  actorId: 'admin_rio',
                  adminService: admin,
                  cityFilter: 'CPT',
                  searchQuery: '',
                  openDisputesCount: 0,
                  repository: _DryRunPayoutRepo(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('CPT gross completed bookings'), findsOneWidget);
        expect(find.text('R500.00'), findsWidgets);
        expect(find.text('R1400.00'), findsNothing);

        final batchBtn = find.byKey(const Key('admin_run_payout_batch_button'));
        await tester.ensureVisible(batchBtn);
        await tester.tap(batchBtn);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('admin_payout_dry_run_notice')),
          findsOneWidget,
        );
        expect(
          admin.auditLogs.any((log) => log.action == 'ledger.payout_batch_dry_run'),
          isTrue,
        );
      },
    );
  });
}
