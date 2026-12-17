import 'package:abe_app/core/services/device_location_service.dart';
import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/core/uac/uac_permission_matrix.dart';
import 'package:abe_app/features/admin/data/admin_firestore_repository.dart';
import 'package:abe_app/features/admin/domain/models/salon_addendum_model.dart';
import 'package:abe_app/features/admin/domain/services/admin_command_service.dart';
import 'package:abe_app/features/admin/presentation/screens/master_admin_command_centre_screen.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/booking/domain/models/booking_venue_models.dart';
import 'package:abe_app/features/booking/presentation/screens/visual_contract_detail_screen.dart';
import 'package:abe_app/features/disputes/domain/models/dispute_and_audit_models.dart';
import 'package:abe_app/features/disputes/domain/services/dispute_resolution_service.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/portfolio/presentation/screens/discovery_feed_screen.dart';
import 'package:abe_app/features/profile/presentation/screens/account_profile_screen.dart';
import 'package:abe_app/features/venue/domain/models/commercial_venue.dart';
import 'package:abe_app/features/wallet/domain/models/wallet_ledger_models.dart';
import 'package:abe_app/features/wallet/domain/services/coupon_voucher_service.dart';
import 'package:abe_app/features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Models & Firestore Payload Builders (Milestone C1)', () {
    test(
      'CommercialVenue round-trips optional coordinates, operatingHours, and chairs while enforcing invariants',
      () {
        final venue = CommercialVenue(
          id: 'venue_cpt_greenpoint_01',
          name: 'Luxe Nail Atelier, Green Point',
          city: 'CPT',
          suburb: 'Green Point',
          address: '45 Main Road, Green Point, Cape Town',
          type: CommercialVenueType.partnerSalon,
          isVerified: true,
          emptyChairFeeZar: 85,
          latitude: -33.9082,
          longitude: 18.4105,
          operatingHours: 'Tue - Sat 08:30 - 17:30',
          chairCount: 8,
          abeChairAllocation: 3,
        );

        final json = venue.toJson();
        expect(json['latitude'], equals(-33.9082));
        expect(json['longitude'], equals(18.4105));
        expect(json['operatingHours'], equals('Tue - Sat 08:30 - 17:30'));
        expect(json['chairCount'], equals(8));
        expect(json['abeChairAllocation'], equals(3));

        final parsed = CommercialVenue.fromJson(json);
        expect(parsed.id, equals(venue.id));
        expect(parsed.latitude, equals(-33.9082));
        expect(parsed.longitude, equals(18.4105));
        expect(parsed.operatingHours, equals('Tue - Sat 08:30 - 17:30'));
        expect(parsed.chairCount, equals(8));
        expect(parsed.abeChairAllocation, equals(3));

        // Empty operatingHours is normalised to null and omitted from JSON.
        final emptyHoursVenue = CommercialVenue(
          id: 'venue_cpt_obs_01',
          name: 'Observatory Studio',
          city: 'CPT',
          suburb: 'Observatory',
          address: '12 Lower Main Road, Observatory',
          type: CommercialVenueType.verifiedStudio,
          isVerified: false,
          operatingHours: '   ',
          latitude: -33.9380,
          longitude: null, // Unpaired coordinate must be omitted from JSON.
        );
        expect(emptyHoursVenue.operatingHours, isNull);
        final emptyHoursJson = emptyHoursVenue.toJson();
        expect(emptyHoursJson.containsKey('operatingHours'), isFalse);
        expect(emptyHoursJson.containsKey('latitude'), isFalse);
        expect(emptyHoursJson.containsKey('longitude'), isFalse);

        // Residential/house-call addresses are strictly rejected.
        expect(
          () => CommercialVenue(
            id: 'venue_bad_res',
            name: 'Home Visit Nails',
            city: 'CPT',
            suburb: 'Sea Point',
            address: '10 Residential Lane',
            type: CommercialVenueType.verifiedStudio,
            isVerified: false,
          ),
          throwsArgumentError,
        );

        // abeChairAllocation cannot exceed chairCount.
        expect(
          () => CommercialVenue(
            id: 'venue_bad_chairs',
            name: 'Rosebank Nail Bar',
            city: 'JHB',
            suburb: 'Rosebank',
            address: '20 Cradock Avenue, Rosebank',
            type: CommercialVenueType.partnerSalon,
            isVerified: true,
            chairCount: 4,
            abeChairAllocation: 5,
          ),
          throwsArgumentError,
        );
      },
    );

    test(
      'TechProfile isSuspended and FirebaseBackendService.buildTechProfileFirestorePayload align with firestore.rules',
      () {
        final baseProfile = TechProfile(
          userId: 'tech_cpt_new_01',
          displayName: 'Kagiso Mokoena',
          tierBadge: TechTierBadge.rising,
          verifiedStudioId: 'venue_cpt_seapoint_01',
          city: 'CPT',
          bio: 'Clean cuticle prep and structured BIAB.',
          defaultExtras: <TechExtraOption>[
            TechExtraOption(
              id: 'ext_chrome',
              name: 'Chrome Finish',
              additionalPriceZar: 70,
              additionalDurationMinutes: 15,
            ),
          ],
          isApproved: false,
        );

        expect(baseProfile.isSuspended, isFalse);

        final suspended = baseProfile.copyWith(isSuspended: true);
        expect(suspended.isSuspended, isTrue);

        final roundTripped = TechProfile.fromJson(suspended.toJson());
        expect(roundTripped.isSuspended, isTrue);

        final payload =
            FirebaseBackendService.buildTechProfileFirestorePayload(suspended);
        const allowedKeys = <String>{
          'userId',
          'displayName',
          'tierBadge',
          'verifiedStudioId',
          'city',
          'bio',
          'pendingStoreCreditZar',
          'rating',
          'completedBookingsCount',
          'isApproved',
          'preferredVenueIds',
          'defaultExtras',
          'cancellationsLast90Days',
          'adminTierOverride',
          'adminTierOverrideReason',
          'isSuspended',
          'blockedWindowsByDate',
        };
        expect(payload.keys.every(allowedKeys.contains), isTrue);
        expect(payload['defaultExtras'], isList);
        expect(payload.containsKey('adminTierOverride'), isFalse);
        expect(payload.containsKey('adminTierOverrideReason'), isFalse);
        expect(payload['isSuspended'], isTrue);

        final overridden = suspended.copyWith(
          tierBadge: TechTierBadge.certifiedPro,
          adminTierOverride: TechTierBadge.certifiedPro,
          adminTierOverrideReason: 'Passed Aqeelah live audition',
        );
        final overridePayload =
            FirebaseBackendService.buildTechProfileFirestorePayload(overridden);
        expect(overridePayload['adminTierOverride'], equals('certified_pro'));
        expect(
          overridePayload['adminTierOverrideReason'],
          equals('Passed Aqeelah live audition'),
        );
      },
    );

    test(
      'PromoCouponRecord round-trips JSON and handles legacy voucher fields with perUserLimit defaulting to 1',
      () {
        final expiry = DateTime.utc(2027, 3, 1, 12, 0, 0);
        final coupon = PromoCouponRecord(
          id: 'vch_launch_20',
          code: 'LAUNCH20',
          discountType: VoucherDiscountType.percentage,
          discountValue: 20,
          minSpendZar: 300,
          maxRedemptions: 100,
          perUserLimit: 1,
          currentRedemptions: 4,
          isActive: true,
          expiresAtUtc: expiry,
          issuedForReason: 'admin_campaign',
          assignedToUserId: 'client_naledi',
        );

        final json = coupon.toJson();
        expect(json['expiresAtIso'], equals(expiry.toIso8601String()));
        expect(json['assignedToUserId'], equals('client_naledi'));

        final parsed = PromoCouponRecord.fromJson(json);
        expect(parsed.id, equals('vch_launch_20'));
        expect(parsed.code, equals('LAUNCH20'));
        expect(parsed.discountType, equals(VoucherDiscountType.percentage));
        expect(parsed.discountValue, equals(20));
        expect(parsed.perUserLimit, equals(1));
        expect(parsed.currentRedemptions, equals(4));
        expect(parsed.expiresAtUtc, equals(expiry));
        expect(parsed.assignedToUserId, equals('client_naledi'));

        // Legacy fields fallback: discountAmountZar, maxUses, currentUses, omitted perUserLimit.
        final legacyParsed = PromoCouponRecord.fromJson(<String, dynamic>{
          'id': 'vch_legacy_50',
          'code': 'legacy50',
          'discountAmountZar': 50,
          'minSpendZar': 250,
          'maxUses': 40,
          'currentUses': 7,
          'isActive': true,
        });
        expect(legacyParsed.code, equals('LEGACY50'));
        expect(legacyParsed.discountType, equals(VoucherDiscountType.fixedZar));
        expect(legacyParsed.discountValue, equals(50));
        expect(legacyParsed.maxRedemptions, equals(40));
        expect(legacyParsed.currentRedemptions, equals(7));
        expect(legacyParsed.perUserLimit, equals(1));
      },
    );
  });

  group('Services: Founder Console Operations & Global Demo Mode (Milestone C1)',
      () {
    test(
      'AdminCommandService manages artists, tier overrides, location moves, venues, permissions, and StaffAuditLog',
      () {
        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);

        // Support agent lacks techs.approve and cannot mutate artists/venues.
        expect(
          () => admin.upsertArtist(
            actorId: 'staff_support_01',
            artist: TechProfile(
              userId: 'tech_unauth',
              displayName: 'Unauthorised Tech',
              tierBadge: TechTierBadge.rising,
              verifiedStudioId: 'venue_cpt_seapoint_01',
              city: 'CPT',
            ),
          ),
          throwsStateError,
        );

        // ops_admin (Aqeelah) adds a pending artist, edits, approves, fast-tracks, and suspends.
        final addedArtist = admin.upsertArtist(
          actorId: 'admin_aqeelah',
          artist: TechProfile(
            userId: 'tech_cpt_99',
            displayName: 'Zoe Fredericks',
            tierBadge: TechTierBadge.rising,
            verifiedStudioId: 'venue_cpt_seapoint_01',
            city: 'CPT',
            bio: 'Natural BIAB sets.',
            isApproved: false,
          ),
        );
        expect(addedArtist.isApproved, isFalse);

        final approved = admin.setArtistApproved(
          actorId: 'admin_aqeelah',
          techId: 'tech_cpt_99',
          isApproved: true,
        );
        expect(approved.isApproved, isTrue);

        final fastTracked = admin.applyTierOverride(
          actorId: 'admin_aqeelah',
          techId: 'tech_cpt_99',
          newTier: TechTierBadge.certifiedPro,
          reason: 'Cape Town live studio audition passed',
        );
        expect(fastTracked.tierBadge, equals(TechTierBadge.certifiedPro));
        expect(
          fastTracked.adminTierOverride,
          equals(TechTierBadge.certifiedPro),
        );

        final suspended = admin.setArtistSuspended(
          actorId: 'admin_aqeelah',
          techId: 'tech_cpt_99',
          isSuspended: true,
          reason: 'Temporary compliance check',
        );
        expect(suspended.isSuspended, isTrue);

        // Venue add, edit, verify, and house-call rejection.
        expect(
          () => admin.upsertVenue(
            actorId: 'admin_aqeelah',
            venue: CommercialVenue(
              id: 'venue_house_call_bad',
              name: 'Mobile Tech Studio',
              city: 'CPT',
              suburb: 'Sea Point',
              address: '21 Beach Road',
              type: CommercialVenueType.verifiedStudio,
              isVerified: false,
            ),
          ),
          throwsArgumentError,
        );

        final newVenue = admin.upsertVenue(
          actorId: 'admin_aqeelah',
          venue: CommercialVenue(
            id: 'venue_cpt_gardens_01',
            name: 'Kloof Nail Atelier, Gardens',
            city: 'CPT',
            suburb: 'Gardens',
            address: '55 Kloof Street, Gardens, Cape Town',
            type: CommercialVenueType.verifiedStudio,
            isVerified: false,
            latitude: -33.9301,
            longitude: 18.4114,
            operatingHours: 'Tue - Sat 09:00 - 18:00',
            chairCount: 6,
            abeChairAllocation: 4,
          ),
        );
        expect(newVenue.isVerified, isFalse);

        final verifiedVenue = admin.setVenueVerified(
          actorId: 'admin_aqeelah',
          venueId: 'venue_cpt_gardens_01',
          isVerified: true,
        );
        expect(verifiedVenue.isVerified, isTrue);

        // Location move approve updates artist verifiedStudioId & city; decline leaves unchanged.
        final moveApproveReq = LocationMoveRequest(
          id: 'loc_req_cpt_99',
          techId: 'tech_cpt_99',
          techName: 'Zoe Fredericks',
          fromVenueName: 'Atelier Rose Studio, Sea Point',
          toVenueId: 'venue_cpt_gardens_01',
          toVenueName: 'Kloof Nail Atelier, Gardens',
          city: 'CPT',
          reason: 'Closer to Gardens studio clients',
          createdAtIso: '2026-12-09T12:00:00.000Z',
        );
        admin.submitLocationMoveRequest(moveApproveReq);
        final resolvedApproved = admin.resolveLocationMoveRequest(
          actorId: 'admin_aqeelah',
          requestId: 'loc_req_cpt_99',
          approved: true,
        );
        expect(resolvedApproved.status, equals('approved'));
        expect(
          admin.artists
              .firstWhere((a) => a.userId == 'tech_cpt_99')
              .verifiedStudioId,
          equals('venue_cpt_gardens_01'),
        );

        final moveDeclineReq = LocationMoveRequest(
          id: 'loc_req_cpt_decline',
          techId: 'tech_cpt_99',
          techName: 'Zoe Fredericks',
          fromVenueName: 'Kloof Nail Atelier, Gardens',
          toVenueId: 'venue_cpt_seapoint_01',
          toVenueName: 'Atelier Rose Studio, Sea Point',
          city: 'CPT',
          createdAtIso: '2026-12-09T13:00:00.000Z',
        );
        admin.submitLocationMoveRequest(moveDeclineReq);
        final resolvedDeclined = admin.resolveLocationMoveRequest(
          actorId: 'admin_aqeelah',
          requestId: 'loc_req_cpt_decline',
          approved: false,
        );
        expect(resolvedDeclined.status, equals('declined'));
        expect(
          admin.artists
              .firstWhere((a) => a.userId == 'tech_cpt_99')
              .verifiedStudioId,
          equals('venue_cpt_gardens_01'),
        );

        final actions = admin.auditLogs.map((l) => l.action).toList();
        expect(
          actions,
          containsAll(<String>[
            'tech.add',
            'tech.approve',
            'tech.tier_override',
            'tech.suspend',
            'venue.add',
            'venue.verify',
            'tech.move_approve',
            'tech.move_decline',
          ]),
        );
      },
    );

    test(
      'Single-use promo creation/revocation and Global Demo Mode OFF clear demo seeds across services',
      () {
        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);
        final disputes = DisputeResolutionService(
          uacMatrix: uac,
          walletService: wallet,
          adminCommandService: admin,
        );

        // Single-use-per-account promo creation & revocation.
        final promo = admin.createSingleUsePromo(
          actorId: 'admin_aqeelah',
          id: 'vch_single_75',
          code: 'capetown75',
          discountType: VoucherDiscountType.fixedZar,
          discountValue: 75,
          minSpendZar: 250,
          maxRedemptions: 50,
        );
        expect(promo.code, equals('CAPETOWN75'));
        expect(promo.perUserLimit, equals(1));
        expect(promo.isActive, isTrue);

        final firstUse = admin.voucherService.redeemCoupon(
          rawCode: 'CAPETOWN75',
          userId: 'client_thabo',
          subtotalZar: 450,
        );
        expect(firstUse.valid, isTrue);
        expect(firstUse.discountZar, equals(75));

        final secondUseSameAccount = admin.voucherService.redeemCoupon(
          rawCode: 'CAPETOWN75',
          userId: 'client_thabo',
          subtotalZar: 450,
        );
        expect(secondUseSameAccount.valid, isFalse);

        final revoked = admin.revokeCoupon(
          actorId: 'admin_aqeelah',
          code: 'CAPETOWN75',
        );
        expect(revoked.isActive, isFalse);
        expect(
          admin.voucherService
              .validateCoupon(
                rawCode: 'CAPETOWN75',
                userId: 'client_naledi',
                subtotalZar: 450,
              )
              .valid,
          isFalse,
        );

        // Standalone demo state exists before Global Demo Mode OFF hydration.
        expect(admin.artists, isNotEmpty);
        expect(admin.venues, isNotEmpty);
        expect(
          admin.locationMoveRequests.any((r) => r.id == 'loc_req_01'),
          isTrue,
        );
        expect(
          admin.voucherService.allCoupons.any((c) => c.code == 'R1_EVENT'),
          isTrue,
        );
        expect(
          disputes
              .getTicketsForStaff(
                actorId: 'admin_rio',
                actorUacGroup: AbeUacGroupId.superAdmin.code,
              )
              .any((t) => t.id == 'disp_01'),
          isTrue,
        );

        // Hydrate with fallbackToDemoSeed: false -> clears all demo seeds.
        admin.hydrateFounderConsoleData(
          liveArtists: const <TechProfile>[],
          liveVenues: const <CommercialVenue>[],
          liveMoveRequests: const <LocationMoveRequest>[],
          liveCoupons: const <PromoCouponRecord>[],
          liveDisputes: const <DisputeTicket>[],
          disputeService: disputes,
          fallbackToDemoSeed: false,
        );

        expect(admin.globalDemoModeEnabled, isFalse);
        expect(admin.artists, isEmpty);
        expect(admin.venues, isEmpty);
        expect(admin.locationMoveRequests, isEmpty);
        expect(admin.voucherService.allCoupons, isEmpty);
        expect(
          disputes.getTicketsForStaff(
            actorId: 'admin_rio',
            actorUacGroup: AbeUacGroupId.superAdmin.code,
          ),
          isEmpty,
        );

        // Verify direct service hydration as well.
        final standaloneVouchers = CouponVoucherService();
        standaloneVouchers.hydrateFromBackend(
          const <PromoCouponRecord>[],
          fallbackToDemoSeed: false,
        );
        expect(standaloneVouchers.allCoupons, isEmpty);

        final standaloneDisputes = DisputeResolutionService(
          uacMatrix: uac,
          walletService: wallet,
        );
        standaloneDisputes.hydrateFromBackend(
          const <DisputeTicket>[],
          fallbackToDemoSeed: false,
        );
        expect(
          standaloneDisputes.getTicketsForStaff(
            actorId: 'staff_support_01',
            actorUacGroup: AbeUacGroupId.supportAgent.code,
          ),
          isEmpty,
        );
      },
    );
  });

  group('Widget Acceptance Tests (Milestone C1 & Distance Wiring)', () {
    testWidgets(
      'MasterAdminCommandCentreScreen gates access, toggles Global Demo Mode, manages artists/moves/venues/vouchers, and resolves disputes',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);

        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);
        final disputes = DisputeResolutionService(
          uacMatrix: uac,
          walletService: wallet,
          adminCommandService: admin,
        );

        // Non-staff / client actor is denied access.
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: MasterAdminCommandCentreScreen(
              actorId: 'client_random',
              adminService: admin,
              disputeService: disputes,
            ),
          ),
        );
        expect(find.byKey(const Key('admin_access_denied_text')), findsOneWidget);

        // ops_admin (admin_aqeelah holding techs.approve) is granted access.
        bool? lastDemoToggle;
        CommercialVenue? persistedVenue;
        PromoCouponRecord? persistedCoupon;
        bool? lastCouponActive;
        String? resolvedBookingStatus;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: MasterAdminCommandCentreScreen(
              actorId: 'admin_aqeelah',
              actorUacGroup: AbeUacGroupId.opsAdmin.code,
              adminService: admin,
              disputeService: disputes,
              onToggleGlobalDemoMode: (enabled) async {
                lastDemoToggle = enabled;
                return const FirebaseWriteResult(success: true);
              },
              onSaveVenue: (venue) async {
                persistedVenue = venue;
                return const FirebaseWriteResult(success: true);
              },
              onSaveCoupon: (coupon) async {
                persistedCoupon = coupon;
                return const FirebaseWriteResult(success: true);
              },
              onSetCouponActive: ({
                required String voucherId,
                required bool isActive,
              }) async {
                lastCouponActive = isActive;
                return const FirebaseWriteResult(success: true);
              },
              onResolveDispute: ({
                required DisputeTicket ticket,
                required String bookingStatus,
              }) async {
                resolvedBookingStatus = bookingStatus;
                return const FirebaseWriteResult(success: true);
              },
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('admin_access_denied_text')), findsNothing);

        // 1. Toggle Global Demo Mode switch OFF (confirmed via dialog).
        final demoSwitch = find.byKey(const Key('admin_global_demo_switch'));
        await tester.ensureVisible(demoSwitch);
        await tester.pumpAndSettle();
        await tester.tap(demoSwitch);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(lastDemoToggle, isFalse);
        expect(admin.globalDemoModeEnabled, isFalse);

        // 2. Artists & Auditions workspace: add, approve pending artist, suspend, approve location move.
        await tester.tap(find.byKey(const Key('admin_ws_artists')));
        await tester.pumpAndSettle();

        final addArtistBtn = find.byKey(const Key('admin_add_artist_button'));
        await tester.ensureVisible(addArtistBtn);
        await tester.pumpAndSettle();
        await tester.tap(addArtistBtn);
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('admin_artist_userid_input')),
          'tech_cpt_new_ui',
        );
        await tester.enterText(
          find.byKey(const Key('admin_artist_name_input')),
          'Tamsyn Arendse',
        );
        await tester.enterText(
          find.byKey(const Key('admin_artist_bio_input')),
          'Sculpted BIAB artist in Sea Point.',
        );
        final saveArtistBtn = find.byKey(const Key('admin_artist_save_button'));
        await tester.ensureVisible(saveArtistBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveArtistBtn);
        await tester.pumpAndSettle();
        expect(
          admin.artists.any((a) => a.userId == 'tech_cpt_new_ui'),
          isTrue,
        );

        // Approve seeded pending artist (tech_cpt_03).
        final approveBtn =
            find.byKey(const Key('admin_approve_artist_tech_cpt_03'));
        await tester.scrollUntilVisible(
          approveBtn,
          250,
          scrollable: find.byType(Scrollable).at(1),
        );
        await tester.ensureVisible(approveBtn);
        await tester.pumpAndSettle();
        await tester.tap(approveBtn);
        await tester.pumpAndSettle();
        expect(
          admin.artists
              .firstWhere((a) => a.userId == 'tech_cpt_03')
              .isApproved,
          isTrue,
        );

        // Suspend newly created artist (confirmed via dialog).
        final suspendBtn =
            find.byKey(const Key('admin_suspend_artist_tech_cpt_new_ui'));
        await tester.scrollUntilVisible(
          suspendBtn,
          250,
          scrollable: find.byType(Scrollable).at(1),
        );
        await tester.ensureVisible(suspendBtn);
        await tester.pumpAndSettle();
        await tester.tap(suspendBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(
          admin.artists
              .firstWhere((a) => a.userId == 'tech_cpt_new_ui')
              .isSuspended,
          isTrue,
        );

        // Approve pending location move request (loc_req_01).
        final moveApproveBtn =
            find.byKey(const Key('admin_move_approve_loc_req_01'));
        await tester.scrollUntilVisible(
          moveApproveBtn,
          250,
          scrollable: find.byType(Scrollable).at(1),
        );
        await tester.ensureVisible(moveApproveBtn);
        await tester.pumpAndSettle();
        await tester.tap(moveApproveBtn);
        await tester.pumpAndSettle();
        expect(
          admin.locationMoveRequests
              .firstWhere((r) => r.id == 'loc_req_01')
              .status,
          equals('approved'),
        );

        // 3. Salons & Chairs workspace: validate residential rejection, then add valid venue & toggle verification.
        await tester.tap(find.byKey(const Key('admin_ws_salons')));
        await tester.pumpAndSettle();

        final addVenueBtn = find.byKey(const Key('admin_add_venue_button'));
        await tester.ensureVisible(addVenueBtn);
        await tester.pumpAndSettle();
        await tester.tap(addVenueBtn);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('admin_venue_id_input')),
          'venue_cpt_bantry_01',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_name_input')),
          'Bantry Bay Nail Salon',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_suburb_input')),
          'Bantry Bay',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_address_input')),
          '12 House Call Road',
        );
        final saveVenueBtn = find.byKey(const Key('admin_venue_save_button'));
        await tester.ensureVisible(saveVenueBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveVenueBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_venue_error_text')), findsOneWidget);

        // Fix address to commercial address with coordinates, hours, and chair allocation.
        await tester.enterText(
          find.byKey(const Key('admin_venue_address_input')),
          '12 Victoria Road, Bantry Bay, Cape Town',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_lat_input')),
          '-33.9278',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_lng_input')),
          '18.3792',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_hours_input')),
          'Tue - Sat 09:00 - 18:00',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_chairs_input')),
          '10',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_abe_chairs_input')),
          '4',
        );
        await tester.ensureVisible(saveVenueBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveVenueBtn);
        await tester.pumpAndSettle();

        expect(persistedVenue?.id, equals('venue_cpt_bantry_01'));
        expect(persistedVenue?.latitude, equals(-33.9278));
        expect(persistedVenue?.longitude, equals(18.3792));
        expect(persistedVenue?.chairCount, equals(10));
        expect(persistedVenue?.abeChairAllocation, equals(4));

        // Unverify newly added venue (confirmed via dialog).
        final verifyBtn =
            find.byKey(const Key('admin_verify_venue_venue_cpt_bantry_01'));
        await tester.scrollUntilVisible(
          verifyBtn,
          250,
          scrollable: find.byType(Scrollable).at(1),
        );
        await tester.ensureVisible(verifyBtn);
        await tester.pumpAndSettle();
        await tester.tap(verifyBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(persistedVenue?.isVerified, isFalse);

        // 4. Looks & Moderation workspace: seed a founding look and verify R250 floor.
        await tester.tap(find.byKey(const Key('admin_ws_looks')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_open_look_seeder_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('seeder_title_input')),
          'Champagne Glaze BIAB',
        );
        await tester.enterText(
          find.byKey(const Key('seeder_price_input')),
          '420',
        );
        final seederSubmit = find.byKey(const Key('seeder_submit_button'));
        await tester.ensureVisible(seederSubmit);
        await tester.pumpAndSettle();
        await tester.tap(seederSubmit);
        await tester.pumpAndSettle();
        expect(
          admin.looks.any((l) => l.item.title == 'Champagne Glaze BIAB'),
          isTrue,
        );

        // 5. Vouchers & Access workspace: create single-use promo and revoke it.
        await tester.tap(find.byKey(const Key('admin_ws_vouchers_uac')));
        await tester.pumpAndSettle();

        final couponCodeInput = find.byKey(const Key('admin_coupon_code_input'));
        await tester.ensureVisible(couponCodeInput);
        await tester.pumpAndSettle();
        await tester.enterText(
          couponCodeInput,
          'SPRING120',
        );
        await tester.enterText(
          find.byKey(const Key('admin_coupon_value_input')),
          '120',
        );
        await tester.tap(find.byKey(const Key('admin_create_coupon_button')));
        await tester.pumpAndSettle();

        expect(persistedCoupon?.code, equals('SPRING120'));
        expect(persistedCoupon?.perUserLimit, equals(1));

        final couponSwitch =
            find.byKey(const Key('coupon_active_switch_SPRING120'));
        await tester.scrollUntilVisible(
          couponSwitch,
          250,
          scrollable: find.byType(Scrollable).at(1),
        );
        await tester.ensureVisible(couponSwitch);
        await tester.pumpAndSettle();
        await tester.tap(couponSwitch);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(lastCouponActive, isFalse);

        // 6. Disputes & Safety workspace: inspect 3-photo dispute, open lightbox, and resolve disp_01.
        await tester.tap(find.byKey(const Key('admin_ws_disputes')));
        await tester.pumpAndSettle();
        expect(find.text('1. Booked Look'), findsWidgets);
        expect(find.text('2. Finished Nails'), findsWidgets);
        expect(find.text('3. Client Photo'), findsWidgets);

        await tester.tap(find.byKey(const Key('dispute_photo_booked_disp_01')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dispute_lightbox_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('dispute_lightbox_close')));
        await tester.pumpAndSettle();

        final refundBtn = find.byKey(const Key('dispute_refund_client_disp_01'));
        await tester.scrollUntilVisible(
          refundBtn,
          250,
          scrollable: find.byType(Scrollable).at(1),
        );
        await tester.ensureVisible(refundBtn);
        await tester.pumpAndSettle();
        await tester.tap(refundBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(resolvedBookingStatus, equals('cancelled_by_client'));
        expect(wallet.getClientWallet('client_naledi').balanceCents, equals(45000));
      },
    );

    testWidgets(
      'DiscoveryFeedScreen hydrates custom CommercialVenue latitude/longitude into Haversine distance badges, Near You sort order, and didUpdateWidget updates',
      (tester) async {
        final farItem = VisualContractItem(
          id: 'vc_custom_far',
          techId: 'tech_far',
          techDisplayName: 'Far Tech',
          techTierBadge: TechTierBadge.verified,
          photoUrl: 'https://assets.abe.co.za/cpt/far.jpg',
          title: 'Classic French Gel',
          basePriceZar: 400,
          baseDurationMinutes: 75,
          city: 'CPT',
          venueId: 'venue_custom_far',
          venueName: 'Far Studio, Tokai',
          venueType: CommercialVenueType.verifiedStudio,
          styleCategory: 'French Gel',
        );
        final nearItem = VisualContractItem(
          id: 'vc_custom_near',
          techId: 'tech_near',
          techDisplayName: 'Near Tech',
          techTierBadge: TechTierBadge.certifiedPro,
          photoUrl: 'https://assets.abe.co.za/cpt/near.jpg',
          title: 'Soft Blush BIAB',
          basePriceZar: 420,
          baseDurationMinutes: 80,
          city: 'CPT',
          venueId: 'venue_custom_near',
          venueName: 'Near Studio, Gardens',
          venueType: CommercialVenueType.verifiedStudio,
          styleCategory: 'BIAB',
        );

        final initialVenues = <CommercialVenue>[
          CommercialVenue(
            id: 'venue_custom_far',
            name: 'Far Studio, Tokai',
            city: 'CPT',
            suburb: 'Tokai',
            address: '100 Main Road, Tokai, Cape Town',
            type: CommercialVenueType.verifiedStudio,
            isVerified: true,
            latitude: -34.0600,
            longitude: 18.4500,
          ),
          CommercialVenue(
            id: 'venue_custom_near',
            name: 'Near Studio, Gardens',
            city: 'CPT',
            suburb: 'Gardens',
            address: '20 Kloof Street, Gardens, Cape Town',
            type: CommercialVenueType.verifiedStudio,
            isVerified: true,
            latitude: -33.9280,
            longitude: 18.4140,
          ),
        ];

        Future<DeviceCoordinates?> fixedCptLocation() async =>
            const DeviceCoordinates(latitude: -33.9249, longitude: 18.4241);

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: DiscoveryFeedScreen(
              initialCityFilter: 'CPT',
              seedItems: <VisualContractItem>[farItem, nearItem],
              verifiedVenues: initialVenues,
              locationResolver: fixedCptLocation,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.textContaining('km'), findsNWidgets(2));
        final nearYInitial =
            tester.getTopLeft(find.byKey(const Key('artist_card_tech_near'))).dy;
        final farYInitial =
            tester.getTopLeft(find.byKey(const Key('artist_card_tech_far'))).dy;
        expect(nearYInitial, lessThan(farYInitial));

        // Update verifiedVenues via didUpdateWidget so venue_custom_far moves right next to user
        // and venue_custom_near moves much further south.
        final updatedVenues = <CommercialVenue>[
          CommercialVenue(
            id: 'venue_custom_far',
            name: 'Far Studio, Tokai',
            city: 'CPT',
            suburb: 'CBD',
            address: '10 Adderley Street, Cape Town',
            type: CommercialVenueType.verifiedStudio,
            isVerified: true,
            latitude: -33.9250,
            longitude: 18.4242,
          ),
          CommercialVenue(
            id: 'venue_custom_near',
            name: 'Near Studio, Gardens',
            city: 'CPT',
            suburb: 'Fish Hoek',
            address: '50 Main Road, Fish Hoek, Cape Town',
            type: CommercialVenueType.verifiedStudio,
            isVerified: true,
            latitude: -34.1360,
            longitude: 18.4310,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: DiscoveryFeedScreen(
              initialCityFilter: 'CPT',
              seedItems: <VisualContractItem>[farItem, nearItem],
              verifiedVenues: updatedVenues,
              locationResolver: fixedCptLocation,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('~0.0 km'), findsOneWidget);
        final farYUpdated =
            tester.getTopLeft(find.byKey(const Key('artist_card_tech_far'))).dy;
        final nearYUpdated =
            tester.getTopLeft(find.byKey(const Key('artist_card_tech_near'))).dy;
        expect(farYUpdated, lessThan(nearYUpdated));
      },
    );

    testWidgets(
      'AccountProfileScreen opens commercial venue picker on profile_request_location_move_button and submits selected venue',
      (tester) async {
        String? submittedVenueId;
        String? submittedVenueName;
        String? submittedCity;
        String? submittedReason;

        final liveVenues = <CommercialVenue>[
          CommercialVenue(
            id: 'venue_cpt_custom_01',
            name: 'De Waterkant Nail Lounge',
            city: 'CPT',
            suburb: 'De Waterkant',
            address: '14 Somerset Road, De Waterkant, Cape Town',
            type: CommercialVenueType.verifiedStudio,
            isVerified: true,
          ),
          CommercialVenue(
            id: 'venue_cpt_custom_02',
            name: 'Claremont Velvet Studio',
            city: 'CPT',
            suburb: 'Claremont',
            address: '8 Vineyard Road, Claremont, Cape Town',
            type: CommercialVenueType.partnerSalon,
            isVerified: true,
          ),
        ];

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: AccountProfileScreen(
              userFullName: 'Nadia Jacobs',
              userEmail: 'nadia@abe.co.za',
              activeCityFilter: 'CPT',
              activeRole: AbeAppRole.tech,
              previewMode: false,
              verifiedVenues: liveVenues,
              onCityChanged: (_) {},
              onRoleSelected: (_) {},
              onOpenAuth: () {},
              onSubmitLocationMoveRequest: ({
                required String toVenueId,
                required String toVenueName,
                required String city,
                String? reason,
              }) async {
                submittedVenueId = toVenueId;
                submittedVenueName = toVenueName;
                submittedCity = city;
                submittedReason = reason;
                return true;
              },
            ),
          ),
        );

        await tester.tap(find.byKey(const Key('profile_menu_preferred_salons')));
        await tester.pumpAndSettle();

        await tester.tap(
          find.byKey(const Key('profile_request_location_move_button')),
        );
        await tester.pumpAndSettle();

        expect(
          find.byKey(const Key('location_move_venue_dropdown')),
          findsOneWidget,
        );
        await tester.tap(find.byKey(const Key('location_move_venue_dropdown')));
        await tester.pumpAndSettle();
        await tester.tap(find.text('Claremont Velvet Studio').last);
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('location_move_reason_input')),
          'Relocating to Southern Suburbs',
        );
        await tester.tap(
          find.byKey(const Key('submit_location_move_dialog_button')),
        );
        await tester.pumpAndSettle();

        expect(submittedVenueId, equals('venue_cpt_custom_02'));
        expect(submittedVenueName, equals('Claremont Velvet Studio'));
        expect(submittedCity, equals('CPT'));
        expect(submittedReason, equals('Relocating to Southern Suburbs'));
      },
    );
  });

  group('Phase B PB-M1: 6-Workspace Responsive Admin Studio', () {
    test(
      'Certified Pro 12-point rubric, Partner Salon Addendum gate, 30-min Chair Simulator, and offline AdminFirestoreRepository',
      () async {
        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);

        // 1. 12-point Certified Pro rubric: 10/12 with zero 0s passes; any 0 auto-fails with +14d retry.
        final failedAudition = admin.submitCertifiedProAudition(
          actorId: 'admin_aqeelah',
          techId: 'tech_cpt_02',
          cuticleNeatnessScore: 0, // Automatic fail
          apexBalanceScore: 2,
          shapingConsistencyScore: 2,
          surfaceFinishScore: 2,
          hygieneVenueScore: 2,
          photoHonestyScore: 2,
          feedback: 'Product touched cuticle on thumb.',
        );
        expect(failedAudition.passed, isFalse);
        expect(failedAudition.hasAutoFail, isTrue);
        expect(failedAudition.computedResubmissionEligibleAtIso, isNotNull);
        expect(
          admin.artists
              .firstWhere((a) => a.userId == 'tech_cpt_02')
              .tierBadge,
          equals(TechTierBadge.verified),
        );

        final passedAudition = admin.submitCertifiedProAudition(
          actorId: 'admin_aqeelah',
          techId: 'tech_cpt_02',
          cuticleNeatnessScore: 2,
          apexBalanceScore: 2,
          shapingConsistencyScore: 2,
          surfaceFinishScore: 2,
          hygieneVenueScore: 1,
          photoHonestyScore: 2,
          feedback: 'Clean cuticle prep and balanced apex.',
        );
        expect(passedAudition.passed, isTrue);
        expect(passedAudition.averageScore, equals(11.0));
        expect(
          admin.artists
              .firstWhere((a) => a.userId == 'tech_cpt_02')
              .tierBadge,
          equals(TechTierBadge.certifiedPro),
        );

        // 2. Partner Salon verification is blocked until 1-page Addendum + Reception Ready.
        expect(
          () => admin.setVenueVerified(
            actorId: 'admin_aqeelah',
            venueId: 'venue_jhb_melville_03',
            isVerified: true,
          ),
          throwsStateError,
        );
        admin.updatePartnerSalonCompliance(
          actorId: 'admin_aqeelah',
          venueId: 'venue_jhb_melville_03',
          addendumAccepted: true,
          receptionCheckInReady: true,
        );
        final verifiedSalon = admin.setVenueVerified(
          actorId: 'admin_aqeelah',
          venueId: 'venue_jhb_melville_03',
          isVerified: true,
        );
        expect(verifiedSalon.isVerified, isTrue);

        // 3. Hourly Chair-Use Rate (30-min blocks) + 35% cap simulator.
        final simFail = ChairFeeSimulationResult.evaluate(
          hourlyChairRateCents: 10000, // R100/hr
          durationMinutes: 75, // 3 x 30m blocks => R150 chair fee
          lookPriceCents: 35000, // R350 => 42.9% > 35%
        );
        expect(simFail.billedHalfHourBlocks, equals(3));
        expect(simFail.chairFeeCents, equals(15000));
        expect(simFail.isCompliant, isFalse);

        final simPass = ChairFeeSimulationResult.evaluate(
          hourlyChairRateCents: 8500, // R85/hr
          durationMinutes: 90, // 3 x 30m blocks => R127.50
          lookPriceCents: 40000, // R400 => 31.9% <= 35%
        );
        expect(simPass.isCompliant, isTrue);
        expect(simPass.isWithinRecommendedBand, isTrue);

        // 4. In-App Founding Look Seeder enforces R250 floor and 35% chair-fee cap.
        expect(
          () => admin.seedFoundingLook(
            actorId: 'admin_aqeelah',
            techId: 'tech_cpt_01',
            title: 'Too Cheap Set',
            photoUrl: 'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/demo%2Fcheap.jpg?alt=media',
            basePriceZar: 200,
            baseDurationMinutes: 60,
            venueId: 'venue_cpt_seapoint_01',
          ),
          throwsArgumentError,
        );

        // 5. Offline AdminFirestoreRepository safely no-ops without Firebase.
        final repo = AdminFirestoreRepository();
        expect(await repo.loadTechOnboardingApplications(), isEmpty);
        expect(await repo.loadPayoutBatches(), isEmpty);
        final writeRes = await repo.saveTechAudition(passedAudition);
        expect(writeRes.success, isTrue);
      },
    );

    testWidgets(
      'Responsive Admin Studio renders zero overflow at Desktop (1440x900), Tablet (768x1024), and Mobile (390x844)',
      (tester) async {
        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_resp_01',
          techId: 'tech_cpt_01',
          grossAmountCents: 45000,
          completionPhotoUrl:
              'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_resp_01.jpg?alt=media',
          idempotencyKey: 'resp_01',
          chairFeeCents: 12000,
          salonVenueId: 'venue_cpt_claremont_02',
        );
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);

        // 1. Desktop 1440x900: Left NavigationRail + Top Context Bar + 55/45 Master-Detail Inspector.
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: MasterAdminCommandCentreScreen(
              actorId: 'admin_rio',
              adminService: admin,
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const Key('admin_navigation_rail')), findsOneWidget);
        expect(find.byKey(const Key('admin_top_context_bar')), findsOneWidget);
        expect(find.byKey(const Key('admin_demo_warning_banner')), findsOneWidget);
        expect(find.byKey(const Key('admin_ledger_group_bk_resp_01')), findsOneWidget);
        expect(find.byKey(const Key('admin_payout_batch_batch_2026_12_10')), findsOneWidget);
        expect(find.textContaining('Saved Cards'), findsNothing);
        expect(tester.takeException(), isNull);

        // Open 12-pt rubric inspector in Artists & Auditions workspace.
        await tester.tap(find.byKey(const Key('admin_ws_artists')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_audition_artist_tech_cpt_01')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('rubric_live_score_text')), findsOneWidget);
        expect(find.byKey(const Key('rubric_incomplete_hint')), findsOneWidget);
        final rubricSubmit = find.byKey(const Key('rubric_submit_button'));
        expect(tester.widget<ElevatedButton>(rubricSubmit).onPressed, isNull);

        for (final code in const <String>[
          'cuticle_neatness',
          'apex_balance',
          'shaping_consistency',
          'surface_finish',
          'hygiene_venue',
          'photo_honesty',
        ]) {
          final chip = find.byKey(Key('rubric_${code}_2'));
          await tester.ensureVisible(chip);
          await tester.pumpAndSettle();
          await tester.tap(chip);
          await tester.pumpAndSettle();
        }

        expect(
          find.text('Live Score: 12 / 12 • PASSES CERTIFIED PRO'),
          findsOneWidget,
        );
        await tester.ensureVisible(rubricSubmit);
        await tester.pumpAndSettle();
        expect(
          tester.widget<ElevatedButton>(rubricSubmit).onPressed,
          isNotNull,
        );
        await tester.tap(rubricSubmit);
        await tester.pumpAndSettle();
        expect(admin.auditions, isNotEmpty);
        expect(tester.takeException(), isNull);

        // 2. Tablet 768x1024: Compact NavigationRail + City filter + zero overflow.
        tester.view.physicalSize = const Size(768, 1024);
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: MasterAdminCommandCentreScreen(
              actorId: 'admin_rio',
              adminService: admin,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_navigation_rail')), findsOneWidget);
        expect(find.byKey(const Key('admin_mobile_bottom_nav')), findsNothing);
        expect(tester.takeException(), isNull);

        // 3. Mobile 390x844: 4-item bottom NavigationBar + Queues 3-segment switcher + zero overflow.
        tester.view.physicalSize = const Size(390, 844);
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: MasterAdminCommandCentreScreen(
              actorId: 'admin_rio',
              adminService: admin,
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_mobile_bottom_nav')), findsOneWidget);
        expect(find.byKey(const Key('admin_navigation_rail')), findsNothing);

        await tester.tap(find.byKey(const Key('admin_mobile_nav_queues')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_mobile_queue_artists')), findsOneWidget);
        expect(find.byKey(const Key('admin_mobile_queue_salons')), findsOneWidget);
        expect(find.byKey(const Key('admin_mobile_queue_looks')), findsOneWidget);
        await tester.tap(find.byKey(const Key('admin_mobile_queue_salons')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_chair_rate_simulator')), findsOneWidget);

        await tester.tap(find.byKey(const Key('admin_mobile_nav_disputes')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dispute_card_disp_01')), findsOneWidget);

        await tester.tap(find.byKey(const Key('admin_mobile_nav_more')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_profile_card')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    test(
      'AdminFirestoreRepository calls triggerWeeklyPayoutBatch and sends resolutionNotes',
      () async {
        final calls = <(String, Map<String, dynamic>)>[];
        final repo = AdminFirestoreRepository(
          callFunction: (fnName, payload) async {
            calls.add((fnName, payload));
            return <String, dynamic>{'ok': true};
          },
        );

        await repo.runWeeklyPayoutBatchViaFunction();
        await repo.resolveDisputeViaFunction(
          ticketId: 'disp_01',
          resolution: 'resolved_payout_tech',
          notes: 'Live photo verified.',
        );

        expect(calls.length, 2);
        expect(calls[0].$1, 'triggerWeeklyPayoutBatch');
        expect(calls[1].$1, 'resolveDispute');
        expect(calls[1].$2['resolutionNotes'], 'Live photo verified.');
        expect(calls[1].$2.containsKey('notes'), isFalse);
      },
    );

    testWidgets(
      'Admin console keeps inspector open and surfaces error banner when persistence returns FirebaseWriteResult(success: false)',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: MasterAdminCommandCentreScreen(
              actorId: 'admin_aqeelah',
              actorUacGroup: AbeUacGroupId.opsAdmin.code,
              adminService: admin,
              onSaveVenue: (_) async => const FirebaseWriteResult(
                success: false,
                errorMessage: 'Simulated Firestore venue permission error.',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('admin_ws_salons')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_add_venue_button')));
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('admin_venue_id_input')),
          'venue_cpt_fail_01',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_name_input')),
          'Sea Point Nail Lounge',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_suburb_input')),
          'Sea Point',
        );
        await tester.enterText(
          find.byKey(const Key('admin_venue_address_input')),
          '88 Main Road, Sea Point, Cape Town',
        );

        final saveVenueBtn = find.byKey(const Key('admin_venue_save_button'));
        await tester.ensureVisible(saveVenueBtn);
        await tester.pumpAndSettle();
        await tester.tap(saveVenueBtn);
        await tester.pumpAndSettle();

        expect(
          find.text('Simulated Firestore venue permission error.'),
          findsOneWidget,
        );
        // Inspector remains open so user does not lose edits.
        expect(find.byKey(const Key('admin_venue_save_button')), findsOneWidget);
      },
    );

    testWidgets(
      'VisualContractDetailScreen enforces 35% partner chair-fee cap via BookingCalculatorService',
      (tester) async {
        final lowFloorLook = VisualContractItem(
          id: 'vc_partner_cap_01',
          techId: 'tech_cpt_01',
          techDisplayName: 'Nadia Jacobs',
          techTierBadge: TechTierBadge.rising,
          photoUrl: 'https://assets.abe.co.za/cpt/nadia.jpg',
          title: 'Classic BIAB Overlay',
          basePriceZar: 250,
          baseDurationMinutes: 90,
          city: 'CPT',
          venueId: 'venue_cpt_seapoint_02',
          venueName: 'Alabaster Nail Bar',
          venueType: CommercialVenueType.partnerSalon,
        );
        final expensiveSlot = PartnerSalonChairSlot(
          slotId: 'chair_cpt_cap',
          venueId: 'venue_cpt_seapoint_02',
          venueName: 'Alabaster Nail Bar',
          city: 'CPT',
          suburb: 'Sea Point',
          address: '118 Regent Road, Sea Point',
          hourlyChairRateCents: 9500, // 90 mins => R142.50 > 35% of R250
          windowLabel: 'Tue 09:30 - 14:30',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: VisualContractDetailScreen(
              contract: lowFloorLook,
              partnerChairSlot: expensiveSlot,
              artistCompletedBookingsCount: 1,
            ),
          ),
        );

        expect(tester.takeException(), isArgumentError);
      },
    );
  });
}
