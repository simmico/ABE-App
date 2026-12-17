import 'dart:math';

import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/booking/domain/services/appointment_start_lock_service.dart';
import 'package:abe_app/features/booking/presentation/screens/client_bookings_screen.dart';
import 'package:abe_app/features/booking/presentation/screens/tech_jobs_screen.dart';
import 'package:abe_app/features/booking/presentation/screens/tech_start_appointment_screen.dart';
import 'package:abe_app/features/calendar/domain/models/calendar_models.dart';
import 'package:abe_app/features/calendar/domain/services/slot_generator_service.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('TechProfile & FirebaseBackendService Wave A Artist Helpers', () {
    test('TechProfile round-trips blockedWindowsByDate cleanly', () {
      final profile = TechProfile(
        userId: 'tech_wave_a',
        displayName: 'Zinhle M.',
        tierBadge: TechTierBadge.rising,
        verifiedStudioId: 'venue_cpt_01',
        city: 'CPT',
        blockedWindowsByDate: <String, List<TimeRange>>{
          '2026-12-20': <TimeRange>[
            TimeRange(startMinutes: 780, endMinutes: 840),
          ],
        },
      );

      final json = profile.toJson();
      final hydrated = TechProfile.fromJson(json);

      expect(hydrated.blockedWindowsByDate, isNotNull);
      expect(hydrated.blockedWindowsByDate!['2026-12-20'], hasLength(1));
      expect(
        hydrated.blockedWindowsByDate!['2026-12-20']!.first.startMinutes,
        780,
      );
      expect(
        hydrated.blockedWindowsByDate!['2026-12-20']!.first.endMinutes,
        840,
      );
    });

    test('buildUpdatePublishedLookPayload omits immutable tier and moderation fields', () {
      final look = VisualContractItem(
        id: 'look_1',
        techId: 'tech_1',
        techDisplayName: 'Zinhle M.',
        techTierBadge: TechTierBadge.certifiedPro,
        photoUrl: 'https://assets.glossit.co.za/studio/look_1.jpg',
        title: 'Sculpted Almond BIAB',
        basePriceZar: 450,
        baseDurationMinutes: 90,
        city: 'CPT',
        venueId: 'venue_cpt_01',
        venueName: 'Atelier Rose Studio',
        venueType: CommercialVenueType.verifiedStudio,
      );

      final payload = FirebaseBackendService.buildUpdatePublishedLookPayload(look);
      expect(payload['title'], 'Sculpted Almond BIAB');
      expect(payload['basePriceZar'], 450);
      expect(payload.containsKey('id'), isFalse);
      expect(payload.containsKey('techId'), isFalse);
      expect(payload.containsKey('techTierBadge'), isFalse);
      expect(payload.containsKey('moderationStatus'), isFalse);
      expect(payload.containsKey('moderationReason'), isFalse);
      expect(payload.containsKey('seededBy'), isFalse);
      expect(payload.containsKey('createdAtIso'), isFalse);
    });

    test('buildCreateTechProfilePayload includes all 10 required firestore.rules fields', () {
      final payload = FirebaseBackendService.buildCreateTechProfilePayload(
        userId: 'tech_new_1',
        displayName: 'Nadia Jacobs',
        verifiedStudioId: 'venue_cpt_01',
        city: 'CPT',
      );

      expect(payload['userId'], 'tech_new_1');
      expect(payload['displayName'], 'Nadia Jacobs');
      expect(payload['tierBadge'], 'rising');
      expect(payload['verifiedStudioId'], 'venue_cpt_01');
      expect(payload['city'], 'CPT');
      expect(payload['bio'], '');
      expect(payload['pendingStoreCreditZar'], 0);
      expect(payload['rating'], 5.0);
      expect(payload['completedBookingsCount'], 0);
      expect(payload['isApproved'], isFalse);
    });

    test('bookingFromFirestoreDoc populates scheduledAtUtc, venueId, and venueAddress', () {
      final venue = CommercialVenue(
        id: 'venue_cpt_seapoint_01',
        name: 'Atelier Rose Studio, Sea Point',
        city: 'CPT',
        suburb: 'Sea Point',
        address: '142 Regent Road, Sea Point, Cape Town',
        type: CommercialVenueType.verifiedStudio,
        isVerified: true,
      );

      final summary = FirebaseBackendService.bookingFromFirestoreDoc(
        docId: 'bk_doc_1',
        data: <String, dynamic>{
          'id': 'bk_doc_1',
          'techId': 'tech_1',
          'venueId': 'venue_cpt_seapoint_01',
          'venueType': 'verified_studio',
          'city': 'CPT',
          'status': 'confirmed',
          'totalPriceZar': 450,
          'totalDurationMinutes': 90,
          'scheduledAtIso': '2026-12-24T10:30:00Z',
        },
        knownVenues: <CommercialVenue>[venue],
      );

      expect(summary, isNotNull);
      expect(summary!.scheduledAtUtc, DateTime.utc(2026, 12, 24, 10, 30));
      expect(summary.venueId, 'venue_cpt_seapoint_01');
      expect(summary.venueAddress, '142 Regent Road, Sea Point, Cape Town');
    });

    test('buildPartnerVenueOperatingPayload respects isVerified field locks', () {
      final verifiedPayload =
          FirebaseBackendService.buildPartnerVenueOperatingPayload(
        isVerified: true,
        operatingHours: 'Tue-Sat 09:00-17:30',
        chairCount: 6,
        abeChairAllocation: 2,
        name: 'Should Not Be Sent',
        city: 'JHB',
        hourlyChairRateCents: 9000,
      );

      expect(verifiedPayload.keys,
          unorderedEquals(<String>['operatingHours', 'chairCount', 'abeChairAllocation']));

      final unverifiedPayload =
          FirebaseBackendService.buildPartnerVenueOperatingPayload(
        isVerified: false,
        operatingHours: 'Tue-Sat 09:00-17:30',
        chairCount: 6,
        abeChairAllocation: 2,
        name: 'New Partner Salon',
        city: 'JHB',
        hourlyChairRateCents: 7500,
      );

      expect(unverifiedPayload['name'], 'New Partner Salon');
      expect(unverifiedPayload['city'], 'JHB');
      expect(unverifiedPayload['hourlyChairRateCents'], 7500);
      expect(unverifiedPayload['emptyChairFeeZar'], 75);
    });
  });

  group('TechJobsScreen Date Filtering, Blockout Sync & Time Validation', () {
    testWidgets(
      'filters bookings by selected calendar date, syncs blockouts to schedule, and validates time windows',
      (WidgetTester tester) async {
        final now = DateTime.now();
        final todayLocal = DateTime(now.year, now.month, now.day, 10, 0);
        final tomorrowLocal = todayLocal.add(const Duration(days: 1));
        final tomorrowKey = TechAvailabilitySchedule.dateKey(tomorrowLocal);

        final todayBooking = ActiveBookingSummary(
          bookingId: 'bk_today',
          lookTitle: 'Today BIAB Set',
          techId: 'tech_cal_1',
          techName: 'Zinhle M.',
          clientName: 'Naledi',
          venueName: 'Atelier Rose Studio',
          city: 'CPT',
          totalPriceZar: 450,
          durationMinutes: 90,
          clientStartPin: '1234',
          scheduledLabel: 'Today • 10:00',
          scheduledAtUtc: todayLocal.toUtc(),
        );
        final tomorrowBooking = ActiveBookingSummary(
          bookingId: 'bk_tomorrow',
          lookTitle: 'Tomorrow Chrome Set',
          techId: 'tech_cal_1',
          techName: 'Zinhle M.',
          clientName: 'Taryn',
          venueName: 'Atelier Rose Studio',
          city: 'CPT',
          totalPriceZar: 520,
          durationMinutes: 90,
          clientStartPin: '5678',
          scheduledLabel: '$tomorrowKey • 10:00',
          scheduledAtUtc: tomorrowLocal.toUtc(),
        );

        TechAvailabilitySchedule? latestSchedule;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechJobsScreen(
              bookings: <ActiveBookingSummary>[todayBooking, tomorrowBooking],
              schedule: TechAvailabilitySchedule.defaultStudio(
                techId: 'tech_cal_1',
              ),
              onScheduleChanged: (s) => latestSchedule = s,
              onStartAppointment: (_) {},
              onCompleteAppointment: (_) {},
              onTechCancelBooking: (_) {},
            ),
          ),
        );

        // Today shows only todayBooking
        expect(find.text('Today BIAB Set'), findsOneWidget);
        expect(find.text('Tomorrow Chrome Set'), findsNothing);

        // Tap tomorrow (index 1) -> shows only tomorrowBooking
        await tester.tap(find.byKey(const Key('tech_cal_day_1')));
        await tester.pumpAndSettle();

        expect(find.text('Today BIAB Set'), findsNothing);
        expect(find.text('Tomorrow Chrome Set'), findsOneWidget);

        // Open Block Time Window sheet and test invalid range (15:00 - 13:00)
        await tester.tap(find.byKey(const Key('tech_cal_block_window')));
        await tester.pumpAndSettle();

        await tester
            .tap(find.byKey(const Key('block_window_start_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('15:00').last);
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('block_window_end_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('13:00').last);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('block_window_error')), findsOneWidget);
        final saveBtn = tester.widget<ElevatedButton>(
          find.byKey(const Key('save_blockout_button')),
        );
        expect(saveBtn.onPressed, isNull);

        // Fix end time to 16:00 and save -> syncs into TechAvailabilitySchedule
        await tester.tap(find.byKey(const Key('block_window_end_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('16:00').last);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('block_window_error')), findsNothing);
        await tester.tap(find.byKey(const Key('save_blockout_button')));
        await tester.pumpAndSettle();

        expect(latestSchedule, isNotNull);
        final blockedForTomorrow =
            latestSchedule!.blockedWindowsByDate[tomorrowKey];
        expect(blockedForTomorrow, isNotNull);
        expect(
          blockedForTomorrow!.any(
            (r) => r.startMinutes == 15 * 60 && r.endMinutes == 16 * 60,
          ),
          isTrue,
        );

        // Verify SlotGeneratorService respects the synced blockout
        const slotService = SlotGeneratorService();
        final slots = slotService.generateAvailableSlots(
          schedule: latestSchedule!,
          date: DateTime(tomorrowLocal.year, tomorrowLocal.month, tomorrowLocal.day),
          totalServiceDurationMinutes: 60,
        );
        expect(
          slots.any((s) => s.startTime.hour == 15),
          isFalse,
        );
      },
    );
  });

  group('TechStartAppointmentScreen Countdown & Human Error Copy', () {
    testWidgets(
      'displays live mm:ss lockout countdown and clean human error copy without raw exceptions',
      (WidgetTester tester) async {
        final service = AppointmentStartLockService(
          secureRandom: Random(12),
          remoteVerifyHandler: ({
            required String bookingId,
            required String enteredPin,
            required bool biometricVerified,
          }) async {
            throw StateError('Network socket failed');
          },
        );
        service.registerRemoteTechSession(
          bookingId: 'bk_err_1',
          techId: 'tech_err_1',
          biometricVerified: true,
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechStartAppointmentScreen(
              bookingId: 'bk_err_1',
              techId: 'tech_err_1',
              clientName: 'Amahle D.',
              lookTitle: 'Rose Quartz BIAB',
              venueName: 'Atelier Rose Studio',
              priceZar: 450,
              durationMinutes: 90,
              lockService: service,
            ),
          ),
        );

        // Enter 4 digits -> triggers remote exception -> clean human copy (no StateError)
        for (final d in <String>['1', '2', '3', '4']) {
          final keyFinder = find.byKey(Key('pin_digit_$d'));
          await tester.ensureVisible(keyFinder);
          await tester.pumpAndSettle();
          await tester.tap(keyFinder);
          await tester.pump();
        }
        final submitBtn =
            find.byKey(const Key('start_appointment_submit_button'));
        await tester.ensureVisible(submitBtn);
        await tester.pumpAndSettle();
        await tester.tap(submitBtn);
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('pin_outcome_banner')), findsOneWidget);
        expect(find.textContaining('StateError'), findsNothing);
        expect(find.textContaining('Connection issue'), findsOneWidget);

        // Now test live lockout countdown timer and clean disposal
        final lockoutService = AppointmentStartLockService(
          secureRandom: Random(19),
        );
        final pinView = lockoutService.generatePinForConfirmedBooking(
          bookingId: 'bk_lock_cd',
          clientId: 'client_cd',
          techId: 'tech_cd',
        );
        await lockoutService.verifyTechBiometric(
          bookingId: 'bk_lock_cd',
          techId: 'tech_cd',
        );
        final wrongPin = pinView.pinCode == '1234' ? '5678' : '1234';

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: TechStartAppointmentScreen(
              bookingId: 'bk_lock_cd',
              techId: 'tech_cd',
              clientName: 'Taryn V.',
              lookTitle: 'Velvet Cat-Eye',
              venueName: 'Atelier Rose Studio',
              priceZar: 420,
              durationMinutes: 75,
              lockService: lockoutService,
            ),
          ),
        );

        for (var i = 0; i < 5; i++) {
          for (final d in wrongPin.split('')) {
            final keyFinder = find.byKey(Key('pin_digit_$d'));
            await tester.ensureVisible(keyFinder);
            await tester.pumpAndSettle();
            await tester.tap(keyFinder);
            await tester.pump();
          }
          await tester.ensureVisible(submitBtn);
          await tester.pumpAndSettle();
          await tester.tap(submitBtn);
          await tester.pumpAndSettle();
        }

        expect(find.byKey(const Key('pin_lockout_banner')), findsOneWidget);
        // Banner shows mm:ss countdown (14:xx or 15:00)
        expect(
          find.textContaining(RegExp(r'\d{2}:\d{2}')),
          findsOneWidget,
        );

        // Advance 2 seconds to verify live countdown ticks cleanly
        await tester.pump(const Duration(seconds: 2));
        expect(find.byKey(const Key('pin_lockout_banner')), findsOneWidget);
      },
    );
  });
}
