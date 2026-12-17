import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/booking/presentation/screens/client_bookings_screen.dart';
import 'package:abe_app/features/booking/presentation/screens/tech_jobs_screen.dart';
import 'package:abe_app/features/profile/presentation/screens/account_profile_screen.dart';
import 'package:abe_app/features/salon_partner/domain/services/salon_partner_portal_service.dart';
import 'package:abe_app/features/salon_partner/presentation/screens/salon_partner_portal_screen.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:abe_app/features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'package:abe_app/features/wallet/presentation/screens/tech_earnings_screen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Wave B - AccountProfileScreen Stub Removal & Partner Salon Role', () {
    testWidgets(
      'omits hardcoded phone/card stubs and shows Peach Payments tokenised info for Client',
      (tester) async {
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: AccountProfileScreen(
              userFullName: 'Zara Naidoo',
              userEmail: 'zara@glossit.co.za',
              activeCityFilter: 'CPT',
              activeRole: AbeAppRole.client,
              previewMode: false,
              onCityChanged: (_) {},
              onRoleSelected: (_) {},
              onOpenAuth: () {},
            ),
          ),
        );

        expect(find.text('+27 82 456 7890'), findsNothing);
        expect(find.text('Add mobile number in Personal Details'), findsOneWidget);

        await tester.tap(find.byKey(const Key('profile_menu_cards')));
        await tester.pumpAndSettle();

        expect(find.textContaining('4242'), findsNothing);
        expect(find.text('Peach Payments Tokenised Checkout'), findsOneWidget);
      },
    );

    testWidgets(
      'shows Payout & Addendum Status instead of Saved Cards for AbeAppRole.salonPartner',
      (tester) async {
        final venue = CommercialVenue(
          id: 'venue_cpt_claremont_02',
          name: 'Cavendish Lane Nail Bar',
          city: 'CPT',
          suburb: 'Claremont',
          address: '14 Cavendish Street, Claremont, Cape Town',
          type: CommercialVenueType.partnerSalon,
          isVerified: true,
          hourlyChairRateCents: 8000,
          addendumAccepted: true,
          receptionCheckInReady: true,
          bankDetailsVerified: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: AccountProfileScreen(
              userFullName: 'Cavendish Owner',
              userEmail: 'owner@cavendishnails.co.za',
              activeCityFilter: 'CPT',
              activeRole: AbeAppRole.salonPartner,
              previewMode: false,
              salonVenue: venue,
              onCityChanged: (_) {},
              onRoleSelected: (_) {},
              onOpenAuth: () {},
            ),
          ),
        );

        expect(find.byKey(const Key('profile_menu_cards')), findsNothing);
        expect(find.text('Saved Cards'), findsNothing);
        expect(
          find.byKey(const Key('profile_menu_salon_payout_addendum')),
          findsOneWidget,
        );

        await tester.tap(
          find.byKey(const Key('profile_menu_salon_payout_addendum')),
        );
        await tester.pumpAndSettle();

        expect(find.text('FICA & Bank Verified'), findsOneWidget);
        expect(find.text('Signed & Accepted'), findsOneWidget);
      },
    );
  });

  group('Wave B - Partner Salon Chair Rate, Persistence & Walk-In Workflows', () {
    test('pro-rates hourly chair rate in 30-min blocks and locks verified venue identity', () {
      final service = SalonPartnerPortalService();
      // 90 mins = 3 half-hour blocks at R80/hr (8000 cents) -> R120 (12000 cents)
      expect(
        service.calculateProRatedChairFeeCents(
          hourlyChairRateCents: 8000,
          durationMinutes: 90,
        ),
        equals(12000),
      );
      // 35% cap: 12000 <= 35% of R350 (35000 cents -> 12250 max)
      expect(
        service.isChairFeeCompliantForLook(
          lookPriceCents: 35000,
          hourlyChairRateCents: 8000,
          durationMinutes: 90,
        ),
        isTrue,
      );
      // R300 (30000 cents -> 10500 max) fails 35% cap
      expect(
        service.isChairFeeCompliantForLook(
          lookPriceCents: 30000,
          hourlyChairRateCents: 8000,
          durationMinutes: 90,
        ),
        isFalse,
      );

      final verifiedVenue = CommercialVenue(
        id: 'venue_cpt_claremont_02',
        name: 'Cavendish Lane Nail Bar',
        city: 'CPT',
        suburb: 'Claremont',
        address: '14 Cavendish Street, Claremont, Cape Town',
        type: CommercialVenueType.partnerSalon,
        isVerified: true,
        hourlyChairRateCents: 8000,
        addendumAccepted: true,
        operatingHours: '6 days/week • 08:30 - 17:30',
        chairCount: 4,
        abeChairAllocation: 2,
      );

      final updated = service.buildWhitelistedVenueUpdate(
        baseVenue: verifiedVenue,
        name: 'Attempted Rename',
        city: 'JHB',
        address: '99 Other Street',
        hourlyChairRateCents: 15000,
        operatingHours: '5 days/week • 09:00 - 17:00',
        chairCount: 6,
        abeChairAllocation: 3,
      );

      expect(updated.name, equals('Cavendish Lane Nail Bar'));
      expect(updated.city, equals('CPT'));
      expect(updated.address, equals('14 Cavendish Street, Claremont, Cape Town'));
      expect(updated.hourlyChairRateCents, equals(8000));
      expect(updated.operatingHours, equals('5 days/week • 09:00 - 17:00'));
      expect(updated.chairCount, equals(6));
      expect(updated.abeChairAllocation, equals(3));
    });

    testWidgets(
      'SalonEarningsScreen uses real WalletAndLedgerService totals without +980 placeholder',
      (tester) async {
        final wallet = WalletAndLedgerService();
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_salon_1',
          techId: 'tech_cpt_01',
          grossAmountCents: 50000,
          chairFeeCents: 12000, // R120.00
          salonVenueId: 'venue_cpt_claremont_02',
          completionPhotoUrl: 'https://storage.abe.co.za/completions/bk_salon_1.jpg',
          idempotencyKey: 'salon_settle_1',
        );

        final workspace = SalonWorkspaceState(
          venueId: 'venue_cpt_claremont_02',
          bankDetailsVerified: true,
          addendumAccepted: true,
          receptionCheckInReady: true,
          initialBookings: const <SalonCalendarBooking>[],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: SalonEarningsScreen(
              workspace: workspace,
              walletService: wallet,
              salonVenueId: 'venue_cpt_claremont_02',
            ),
          ),
        );

        expect(find.text('R120.00'), findsWidgets);
        expect(find.textContaining('R1100'), findsNothing);
        expect(find.text('Bank & FICA Verified'), findsOneWidget);
        expect(find.textContaining('100% direct upsell retention'), findsOneWidget);
      },
    );

    testWidgets(
      'SalonPartnerPortalScreen blocks closed-day walk-ins and supports Edit/Delete',
      (tester) async {
        final service = SalonPartnerPortalService();
        final workspace = SalonWorkspaceState(
          initialBookings: const <SalonCalendarBooking>[],
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: SalonPartnerPortalScreen(
              portalService: service,
              workspace: workspace,
            ),
          ),
        );

        // Find index of Sunday in the 30-day strip (closed by default) and Monday (open).
        final today = DateTime.now();
        final start = DateTime(today.year, today.month, today.day);
        int sundayIdx = 0;
        int mondayIdx = 0;
        for (int i = 0; i < 7; i++) {
          final d = start.add(Duration(days: i));
          if (d.weekday == DateTime.sunday) sundayIdx = i;
          if (d.weekday == DateTime.monday) mondayIdx = i;
        }

        // 1. Select Sunday -> closed-day banner appears & walk-in save is blocked.
        final sundayChip = find.byKey(Key('salon_date_chip_$sundayIdx'));
        await tester.ensureVisible(sundayChip);
        await tester.pumpAndSettle();
        await tester.tap(sundayChip);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('salon_closed_day_banner')), findsOneWidget);

        await tester.tap(find.byKey(const Key('salon_add_walkin_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('salon_walkin_client_input')),
          'Sunday Guest',
        );
        await tester.tap(find.byKey(const Key('salon_walkin_save_button')));
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('salon_walkin_error_text')), findsOneWidget);
        expect(workspace.bookings, isEmpty);
        await tester.tapAt(const Offset(10, 10));
        await tester.pumpAndSettle();

        // 2. Select Monday -> add, edit, and delete walk-in.
        final mondayChip = find.byKey(Key('salon_date_chip_$mondayIdx'));
        await tester.ensureVisible(mondayChip);
        await tester.pumpAndSettle();
        await tester.tap(mondayChip);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('salon_add_walkin_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('salon_walkin_client_input')),
          'Thandi Walk-In',
        );
        await tester.tap(find.byKey(const Key('salon_walkin_save_button')));
        await tester.pumpAndSettle();

        expect(workspace.bookings.length, equals(1));
        final createdId = workspace.bookings.first.id;
        expect(find.textContaining('Thandi Walk-In'), findsOneWidget);

        // Edit walk-in
        final editBtn = find.byKey(Key('salon_walkin_edit_$createdId'));
        await tester.ensureVisible(editBtn);
        await tester.pumpAndSettle();
        await tester.tap(editBtn);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('salon_walkin_client_input')),
          'Thandi Updated',
        );
        await tester.tap(find.byKey(const Key('salon_walkin_save_button')));
        await tester.pumpAndSettle();

        expect(find.textContaining('Thandi Updated'), findsOneWidget);

        // Delete walk-in with confirmation
        final deleteBtn = find.byKey(Key('salon_walkin_delete_$createdId'));
        await tester.ensureVisible(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(deleteBtn);
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const Key('salon_walkin_delete_confirm_button')),
        );
        await tester.pumpAndSettle();

        expect(workspace.bookings, isEmpty);
        expect(find.textContaining('Thandi Updated'), findsNothing);
      },
    );

    testWidgets(
      'SalonSettingsScreen validates hours (including 10:30..12:30), locks verified fields, and persists whitelisted edits',
      (tester) async {
        final verifiedVenue = CommercialVenue(
          id: 'venue_cpt_claremont_02',
          name: 'Cavendish Lane Nail Bar',
          city: 'CPT',
          suburb: 'Claremont',
          address: '14 Cavendish Street, Claremont, Cape Town',
          type: CommercialVenueType.partnerSalon,
          isVerified: true,
          hourlyChairRateCents: 8000,
          addendumAccepted: true,
          receptionCheckInReady: true,
          bankDetailsVerified: true,
          chairCount: 4,
          abeChairAllocation: 2,
        );
        final workspace = SalonWorkspaceState()..syncFromVenue(verifiedVenue);
        final persisted = <CommercialVenue>[];
        var shouldFailPersist = false;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: SalonSettingsScreen(
              workspace: workspace,
              liveVenue: verifiedVenue,
              onWorkspaceChanged: () {},
              onOpenAuth: () {},
              onPersistVenue: (venue) async {
                if (shouldFailPersist) {
                  return const FirebaseWriteResult(
                    success: false,
                    errorMessage: 'Simulated Firestore error',
                  );
                }
                persisted.add(venue);
                return const FirebaseWriteResult(success: true);
              },
            ),
          ),
        );

        expect(find.byKey(const Key('salon_payout_addendum_card')), findsOneWidget);

        // 1. Salon Details: verified locks name/address/city.
        await tester.tap(find.byKey(const Key('salon_menu_details')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('salon_verified_locked_banner')), findsOneWidget);
        final nameField = tester.widget<TextField>(
          find.byKey(const Key('salon_edit_name_input')),
        );
        expect(nameField.enabled, isFalse);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // 2. Operating Hours: check 11:00 exists and open >= close validation blocks save.
        await tester.tap(find.byKey(const Key('salon_menu_hours')));
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('salon_hours_open_0')));
        await tester.pumpAndSettle();
        final dropdownScrollable = find.byType(Scrollable).last;
        await tester.scrollUntilVisible(
          find.text('11:00'),
          120,
          scrollable: dropdownScrollable,
        );
        expect(find.text('11:00'), findsWidgets);
        await tester.scrollUntilVisible(
          find.text('19:00'),
          120,
          scrollable: dropdownScrollable,
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('19:00').last);
        await tester.pumpAndSettle();

        final saveHoursBtn = find.byKey(const Key('salon_save_hours_button'));
        await tester.scrollUntilVisible(
          saveHoursBtn,
          200,
          scrollable: find.byType(Scrollable).first,
        );
        await tester.ensureVisible(saveHoursBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveHoursBtn);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('salon_hours_error_text')), findsOneWidget);
        await tester.pageBack();
        await tester.pumpAndSettle();

        // 3. Chairs: verified locks hourly rate, allows chairCount & abeChairAllocation persistence, and rolls back on failure.
        await tester.tap(find.byKey(const Key('salon_menu_chairs')));
        await tester.pumpAndSettle();

        final rateField = tester.widget<TextField>(
          find.byKey(const Key('salon_chair_fee_input')),
        );
        expect(rateField.enabled, isFalse);
        expect(find.byKey(const Key('salon_chair_cap_preview')), findsOneWidget);

        shouldFailPersist = true;
        await tester.tap(find.byKey(const Key('salon_total_chairs_inc')));
        await tester.pumpAndSettle();
        final saveChairsBtn = find.byKey(const Key('salon_save_chairs_button'));
        await tester.ensureVisible(saveChairsBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveChairsBtn);
        await tester.pumpAndSettle();

        // Rolled back to 4 on failure and stayed on edit page.
        expect(workspace.totalChairs, equals(4));
        expect(persisted, isEmpty);

        // Retry with success -> persists updated chairCount = 5.
        shouldFailPersist = false;
        await tester.ensureVisible(saveChairsBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveChairsBtn);
        await tester.pumpAndSettle();

        expect(workspace.totalChairs, equals(5));
        expect(persisted.length, equals(1));
        expect(persisted.first.chairCount, equals(5));
        expect(persisted.first.hourlyChairRateCents, equals(8000));
      },
    );
  });

  group('Wave B - TechEarningsScreen 3-Line Ledger Breakdown', () {
    testWidgets(
      'displays 0% Founding Promo and exact 3-line ledger figures with Salon chair fee',
      (tester) async {
        final wallet = WalletAndLedgerService();
        // Booking 1: Founding Artist (0% fee, no chair fee)
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_founding_1',
          techId: 'tech_cpt_01',
          grossAmountCents: 40000,
          artistCompletedBookingsCount: 0,
          completionPhotoUrl: 'https://storage.abe.co.za/completions/bk_1.jpg',
          idempotencyKey: 'settle_founding_1',
        );
        // Booking 2: Standard Artist (15% fee = R75, Partner Salon chair fee = R120, Net = R305)
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_standard_2',
          techId: 'tech_cpt_01',
          grossAmountCents: 50000,
          chairFeeCents: 12000,
          salonVenueId: 'venue_cpt_claremont_02',
          artistCompletedBookingsCount: 4,
          completionPhotoUrl: 'https://storage.abe.co.za/completions/bk_2.jpg',
          idempotencyKey: 'settle_standard_2',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechEarningsScreen(
              techId: 'tech_cpt_01',
              walletService: wallet,
              artistCompletedBookingsCount: 1,
              bankDetailsVerified: true,
              bankAccountSummary: 'FNB Cheque •••• 1024',
            ),
          ),
        );

        expect(find.byKey(const Key('tech_bank_payout_status_card')), findsOneWidget);
        expect(find.text('Bank & FICA Verified'), findsOneWidget);
        expect(find.textContaining('0% Founding Promo (1/3 used)'), findsOneWidget);

        // Tap first listed entry (most recent: bk_standard_2 -> R305.00 net)
        await tester.tap(find.text('+R305.00'));
        await tester.pumpAndSettle();

        expect(find.text('Client Paid (Gross)'), findsOneWidget);
        expect(find.text('R500.00'), findsOneWidget);
        expect(find.text('Glossit Platform Fee (15%)'), findsOneWidget);
        expect(find.text('-R75.00'), findsOneWidget);
        expect(find.text('Partner Salon Chair Fee'), findsOneWidget);
        expect(find.text('-R120.00'), findsOneWidget);
        expect(find.text('R305.00'), findsWidgets);

        await tester.tap(find.text('Close'));
        await tester.pumpAndSettle();

        // Tap second entry (bk_founding_1 -> R400.00 net, 0% Founding Promo)
        await tester.tap(find.text('+R400.00'));
        await tester.pumpAndSettle();

        expect(find.text('Glossit Platform Fee (0% Founding Promo)'), findsOneWidget);
        expect(
          find.descendant(
            of: find.byType(BottomSheet),
            matching: find.text('R0.00'),
          ),
          findsOneWidget,
        );
        expect(find.text('R400.00'), findsWidgets);
      },
    );
  });

  group('Wave B - TechJobsScreen 3-Line Ledger Breakdown', () {
    testWidgets(
      'computes 0% Founding Promo and 15% + Partner Salon chair fee on _TechJobCard',
      (tester) async {
        final now = DateTime.now();
        final todayLocal = DateTime(now.year, now.month, now.day, 10, 0);

        final studioBooking = ActiveBookingSummary(
          bookingId: 'bk_job_founding',
          lookTitle: 'Rose Quartz BIAB',
          techId: 'tech_cpt_01',
          techName: 'Nadia Jacobs',
          clientName: 'Amahle',
          venueName: 'Atelier Rose Studio',
          city: 'CPT',
          totalPriceZar: 450,
          durationMinutes: 90,
          clientStartPin: '1234',
          scheduledLabel: 'Today • 10:00',
          scheduledAtUtc: todayLocal.toUtc(),
        );

        final partnerBooking = ActiveBookingSummary(
          bookingId: 'bk_job_partner',
          lookTitle: 'Chrome Almond Set',
          techId: 'tech_cpt_01',
          techName: 'Nadia Jacobs',
          clientName: 'Zara',
          venueName: 'Cavendish Lane Nail Bar',
          city: 'CPT',
          totalPriceZar: 500,
          durationMinutes: 90,
          clientStartPin: '5678',
          scheduledLabel: 'Today • 13:00',
          scheduledAtUtc: todayLocal.add(const Duration(hours: 3)).toUtc(),
          isPartnerChair: true,
          chairFeeZar: 120,
        );

        // 1. Founding Artist (1 < 3 completed bookings -> 0% platform fee)
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechJobsScreen(
              bookings: <ActiveBookingSummary>[studioBooking],
              artistCompletedBookingsCount: 1,
              onStartAppointment: (_) {},
              onCompleteAppointment: (_) {},
              onTechCancelBooking: (_) {},
            ),
          ),
        );

        expect(find.text('Net R450'), findsOneWidget);
        expect(find.text('Platform Fee (0% Founding)'), findsOneWidget);
        expect(find.text('R450'), findsWidgets);

        // 2. Standard Artist (3 >= 3 completed bookings -> 15% fee + Partner Salon chair fee)
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechJobsScreen(
              bookings: <ActiveBookingSummary>[partnerBooking],
              artistCompletedBookingsCount: 3,
              onStartAppointment: (_) {},
              onCompleteAppointment: (_) {},
              onTechCancelBooking: (_) {},
            ),
          ),
        );

        expect(find.text('Net R305'), findsOneWidget);
        expect(find.text('Platform Fee (15%)'), findsOneWidget);
        expect(find.text('-R75'), findsOneWidget);
        expect(find.text('Salon Chair Fee'), findsOneWidget);
        expect(find.text('-R120'), findsOneWidget);
        expect(find.text('R305'), findsOneWidget);
      },
    );
  });
}
