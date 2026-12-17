import 'package:abe_app/core/services/firebase_backend_service.dart';
import 'package:abe_app/core/theme/abe_theme.dart';
import 'package:abe_app/core/uac/uac_permission_matrix.dart';
import 'package:abe_app/features/admin/data/admin_firestore_repository.dart';
import 'package:abe_app/features/admin/domain/services/admin_command_service.dart';
import 'package:abe_app/features/admin/presentation/admin_shell_scaffold.dart';
import 'package:abe_app/features/admin/presentation/views/artists_auditions_view.dart';
import 'package:abe_app/features/admin/presentation/views/disputes_safety_view.dart';
import 'package:abe_app/features/admin/presentation/views/salons_chairs_view.dart';
import 'package:abe_app/features/admin/presentation/views/vouchers_uac_view.dart';
import 'package:abe_app/features/admin/presentation/widgets/admin_inspector_drawer.dart';
import 'package:abe_app/features/admin/presentation/widgets/certified_pro_rubric_sheet.dart';
import 'package:abe_app/features/auth/domain/models/tech_profile.dart';
import 'package:abe_app/features/disputes/domain/models/dispute_and_audit_models.dart';
import 'package:abe_app/features/disputes/domain/services/dispute_resolution_service.dart';
import 'package:abe_app/features/portfolio/domain/models/visual_contract_item.dart';
import 'package:abe_app/features/wallet/domain/services/wallet_and_ledger_service.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _FailingAdminRepository extends AdminFirestoreRepository {
  _FailingAdminRepository({
    this.failTechApp = false,
    this.failSalonApp = false,
    this.failSeedLook = false,
    this.failModerateLook = false,
    this.failSaveUacGroup = false,
    this.failSaveStaff = false,
  });

  final bool failTechApp;
  final bool failSalonApp;
  final bool failSeedLook;
  final bool failModerateLook;
  final bool failSaveUacGroup;
  final bool failSaveStaff;

  @override
  Future<FirebaseWriteResult> updateTechApplicationStatus({
    required String applicationId,
    required String status,
    TechProfile? createdProfile,
    StaffAuditLog? auditLog,
  }) async {
    if (failTechApp) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Simulated tech app write error.',
      );
    }
    return const FirebaseWriteResult(success: true);
  }

  @override
  Future<FirebaseWriteResult> updateSalonApplicationStatus({
    required String applicationId,
    required String status,
  }) async {
    if (failSalonApp) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Simulated salon app write error.',
      );
    }
    return const FirebaseWriteResult(success: true);
  }

  @override
  Future<FirebaseWriteResult> seedFoundingLook({
    required VisualContractItem look,
    required String seededBy,
    required String createdAtIso,
  }) async {
    if (failSeedLook) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Simulated seed look write error.',
      );
    }
    return const FirebaseWriteResult(success: true);
  }

  @override
  Future<FirebaseWriteResult> saveLookModeration({
    required String itemId,
    required String moderationStatus,
    String? moderationReason,
    int? basePriceZar,
    int? baseDurationMinutes,
  }) async {
    if (failModerateLook) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Simulated look moderation write error.',
      );
    }
    return const FirebaseWriteResult(success: true);
  }

  @override
  Future<FirebaseWriteResult> saveUacGroup({
    required String groupId,
    required String name,
    required List<String> permissions,
    bool isActive = true,
  }) async {
    if (failSaveUacGroup) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Simulated UAC group write error.',
      );
    }
    return const FirebaseWriteResult(success: true);
  }

  @override
  Future<FirebaseWriteResult> saveStaffMember(
    StaffDirectoryMember member,
  ) async {
    if (failSaveStaff) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Simulated staff write error.',
      );
    }
    return const FirebaseWriteResult(success: true);
  }
}

void main() {
  group('Wave C Admin Guards, Persistence, Lightbox & City Filtering (M4)', () {
    testWidgets(
      'Tablet 600px and 768px show admin_global_search_input without overflow and keyboard-safe inspector sheet',
      (tester) async {
        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);

        for (final size in const <Size>[Size(600, 900), Size(768, 1024)]) {
          tester.view.physicalSize = size;
          tester.view.devicePixelRatio = 1.0;
          addTearDown(() {
            tester.view.resetPhysicalSize();
            tester.view.resetDevicePixelRatio();
          });

          await tester.pumpWidget(
            MaterialApp(
              theme: AbeTheme.lightTheme,
              home: AdminShellScaffold(
                actorId: 'admin_rio',
                adminService: admin,
              ),
            ),
          );
          await tester.pumpAndSettle();

          expect(
            find.byKey(const Key('admin_global_search_input')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull);
        }

        // Open responsive inspector sheet with simulated soft keyboard viewInsets.bottom.
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(768, 800),
                viewInsets: EdgeInsets.only(bottom: 300),
              ),
              child: Builder(
                builder: (context) => Scaffold(
                  body: Center(
                    child: ElevatedButton(
                      key: const Key('open_sheet_btn'),
                      onPressed: () {
                        AdminInspectorDrawer.showResponsiveSheet<void>(
                          context: context,
                          title: 'Keyboard Test Sheet',
                          builder: (_) => Column(
                            children: const <Widget>[
                              TextField(key: Key('sheet_input')),
                              SizedBox(height: 16),
                              ElevatedButton(
                                key: Key('sheet_save_btn'),
                                onPressed: null,
                                child: Text('Save'),
                              ),
                            ],
                          ),
                        );
                      },
                      child: const Text('Open'),
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.tap(find.byKey(const Key('open_sheet_btn')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('sheet_input')), findsOneWidget);
        expect(find.byKey(const Key('sheet_save_btn')), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );

    testWidgets(
      'CertifiedProRubricSheet starts unselected and enforces scoring all 6 standards before submit',
      (tester) async {
        CertifiedProRubricSubmission? submitted;
        final artist = TechProfile(
          userId: 'tech_cpt_02',
          displayName: 'Amina Abrahams',
          tierBadge: TechTierBadge.verified,
          verifiedStudioId: 'venue_cpt_claremont_02',
          city: 'CPT',
        );

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: CertifiedProRubricSheet(
                  artist: artist,
                  onSubmit: (sub) => submitted = sub,
                ),
              ),
            ),
          ),
        );

        expect(
          find.text('Live Score: 0 / 12 • 0 / 6 STANDARDS SCORED'),
          findsOneWidget,
        );
        expect(find.byKey(const Key('rubric_incomplete_hint')), findsOneWidget);
        final submitFinder = find.byKey(const Key('rubric_submit_button'));
        expect(tester.widget<ElevatedButton>(submitFinder).onPressed, isNull);

        // Score 5 of 6 -> still disabled.
        for (final code in const <String>[
          'cuticle_neatness',
          'apex_balance',
          'shaping_consistency',
          'surface_finish',
          'hygiene_venue',
        ]) {
          await tester.ensureVisible(find.byKey(Key('rubric_${code}_2')));
          await tester.tap(find.byKey(Key('rubric_${code}_2')));
          await tester.pumpAndSettle();
        }
        expect(tester.widget<ElevatedButton>(submitFinder).onPressed, isNull);

        // Score 6th standard -> enabled and submits.
        await tester.ensureVisible(find.byKey(const Key('rubric_photo_honesty_1')));
        await tester.tap(find.byKey(const Key('rubric_photo_honesty_1')));
        await tester.pumpAndSettle();
        expect(
          find.text('Live Score: 11 / 12 • PASSES CERTIFIED PRO'),
          findsOneWidget,
        );
        await tester.ensureVisible(submitFinder);
        await tester.tap(submitFinder);
        await tester.pumpAndSettle();

        expect(submitted, isNotNull);
        expect(submitted!.photoHonestyScore, equals(1));
      },
    );

    testWidgets(
      'OverviewFinanceView enforces demo/batch confirmations, dry-run indicator, Copy CSV, and strict cityFilter across KPIs/ledger/batches',
      (tester) async {
        tester.view.physicalSize = const Size(1440, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        String? copiedClipboardText;
        tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          (MethodCall call) async {
            if (call.method == 'Clipboard.setData') {
              copiedClipboardText =
                  (call.arguments as Map<dynamic, dynamic>)['text'] as String?;
            }
            return null;
          },
        );
        addTearDown(() {
          tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
            SystemChannels.platform,
            null,
          );
        });

        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_cpt_city',
          techId: 'tech_cpt_01',
          grossAmountCents: 40000, // R400 -> fee R60
          completionPhotoUrl: 'https://storage.abe.co.za/c/cpt.jpg',
          idempotencyKey: 'city_cpt_1',
          chairFeeCents: 8000,
          salonVenueId: 'venue_cpt_claremont_02',
        );
        wallet.recordCompletedBookingSettlement(
          bookingId: 'bk_jhb_city',
          techId: 'tech_jhb_01',
          grossAmountCents: 60000, // R600 -> fee R90
          completionPhotoUrl: 'https://storage.abe.co.za/c/jhb.jpg',
          idempotencyKey: 'city_jhb_1',
        );
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);
        final repo = AdminFirestoreRepository(); // local_domain mode

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: AdminShellScaffold(
              actorId: 'admin_rio',
              adminService: admin,
              repository: repo,
              onToggleGlobalDemoMode: (_) async => const FirebaseWriteResult(
                success: false,
                errorMessage: 'Simulated demo mode persistence failure.',
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // ALL filter shows R1000.00 GMV and both ledger groups.
        expect(find.text('R1000.00'), findsOneWidget);
        expect(find.byKey(const Key('admin_ledger_group_bk_cpt_city')), findsOneWidget);
        expect(find.byKey(const Key('admin_ledger_group_bk_jhb_city')), findsOneWidget);

        // Switch to CPT -> R400.00 GMV, R60.00 revenue, R80.00 salon pending, CPT batch visible.
        await tester.tap(find.byKey(const Key('admin_city_filter_CPT')));
        await tester.pumpAndSettle();
        expect(find.text('R400.00'), findsOneWidget);
        expect(find.text('R60.00'), findsOneWidget);
        expect(find.text('R80.00'), findsOneWidget);
        expect(find.text('1 disputes • 1 alerts'), findsOneWidget);
        expect(find.byKey(const Key('admin_ledger_group_bk_cpt_city')), findsOneWidget);
        expect(find.byKey(const Key('admin_ledger_group_bk_jhb_city')), findsNothing);
        expect(find.byKey(const Key('admin_payout_batch_batch_2026_12_10')), findsOneWidget);

        // Switch to JHB -> R600.00 GMV, R90.00 revenue, R0.00 salon pending, CPT batch hidden.
        await tester.tap(find.byKey(const Key('admin_city_filter_JHB')));
        await tester.pumpAndSettle();
        expect(find.text('R600.00'), findsOneWidget);
        expect(find.text('R90.00'), findsOneWidget);
        expect(find.text('1 disputes • 0 alerts'), findsOneWidget);
        expect(find.byKey(const Key('admin_ledger_group_bk_jhb_city')), findsOneWidget);
        expect(find.byKey(const Key('admin_ledger_group_bk_cpt_city')), findsNothing);
        expect(find.byKey(const Key('admin_payout_batch_batch_2026_12_10')), findsNothing);

        await tester.tap(find.byKey(const Key('admin_city_filter_ALL')));
        await tester.pumpAndSettle();

        // Export CSV + Copy CSV button.
        await tester.ensureVisible(find.byKey(const Key('admin_export_csv_button')));
        await tester.tap(find.byKey(const Key('admin_export_csv_button')));
        await tester.pumpAndSettle();
        final copyBtn = find.byKey(const Key('admin_copy_csv_button'));
        expect(copyBtn, findsOneWidget);
        await tester.ensureVisible(copyBtn);
        await tester.tap(copyBtn);
        await tester.pumpAndSettle();
        expect(copiedClipboardText, contains('bk_cpt_city'));

        // Global Demo Mode cancel keeps ON; confirm + failure rolls back to ON.
        final demoSwitch = find.byKey(const Key('admin_global_demo_switch'));
        await tester.ensureVisible(demoSwitch);
        await tester.tap(demoSwitch);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_cancel_button')));
        await tester.pumpAndSettle();
        expect(admin.globalDemoModeEnabled, isTrue);

        await tester.tap(demoSwitch);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(admin.globalDemoModeEnabled, isTrue);
        expect(
          find.text('Simulated demo mode persistence failure.'),
          findsOneWidget,
        );

        // Run Thursday Batch -> confirmation + local_domain dry-run indicator.
        final batchBtn = find.byKey(const Key('admin_run_payout_batch_button'));
        await tester.ensureVisible(batchBtn);
        await tester.tap(batchBtn);
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_confirm_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_payout_dry_run_notice')), findsOneWidget);
      },
    );

    testWidgets(
      'ArtistsAuditionsView & SalonsChairsView guard applications/moves and show Confirm Addendum & Reception when reception is pending',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);
        // Set Melville salon to addendumAccepted = true, receptionCheckInReady = false.
        admin.updatePartnerSalonCompliance(
          actorId: 'admin_aqeelah',
          venueId: 'venue_jhb_melville_03',
          addendumAccepted: true,
          receptionCheckInReady: false,
        );

        final failingRepo = _FailingAdminRepository(
          failTechApp: true,
          failSalonApp: true,
        );

        String? feedback;
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: ArtistsAuditionsView(
                  actorId: 'admin_aqeelah',
                  adminService: admin,
                  cityFilter: 'ALL',
                  searchQuery: '',
                  repository: failingRepo,
                  openInspector: ({
                    required String title,
                    String? subtitle,
                    required WidgetBuilder builder,
                  }) {},
                  closeInspector: () {},
                  onResolveLocationMove: (_) async => const FirebaseWriteResult(
                    success: false,
                    errorMessage: 'Simulated move persistence failure.',
                  ),
                  onSyncWrite: ({
                    required Future<FirebaseWriteResult> Function()? persist,
                    required String successMessage,
                    VoidCallback? onFailureRollback,
                  }) async {
                    if (persist != null) {
                      final r = await persist();
                      if (!r.success) {
                        onFailureRollback?.call();
                        feedback = r.errorMessage;
                      }
                    }
                  },
                  onNotifyFeedback: (msg, {isError = false}) => feedback = msg,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Approve onboarding app -> confirm -> repo fails -> rolls back app status & removes created artist.
        await tester.tap(find.byKey(const Key('admin_app_approve_app_tech_cpt_01')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(
          admin.techApplications
              .firstWhere((a) => a.id == 'app_tech_cpt_01')
              .status,
          equals('pending_aqeelah_review'),
        );
        expect(
          admin.artists.any((a) => a.userId == 'tech_app_tech_cpt_01'),
          isFalse,
        );
        expect(feedback, equals('Simulated tech app write error.'));

        // Decline location move -> confirm -> onResolveLocationMove fails -> rolls back to pending.
        final declineMoveBtn =
            find.byKey(const Key('admin_move_decline_loc_req_01'));
        await tester.ensureVisible(declineMoveBtn);
        await tester.tap(declineMoveBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(
          admin.locationMoveRequests
              .firstWhere((r) => r.id == 'loc_req_01')
              .status,
          equals('pending'),
        );

        // SalonsChairsView: Confirm Addendum & Reception is visible when addendum=true, reception=false.
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              key: const ValueKey<String>('salons_test_scaffold'),
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: SalonsChairsView(
                  actorId: 'admin_aqeelah',
                  adminService: admin,
                  cityFilter: 'ALL',
                  searchQuery: '',
                  repository: failingRepo,
                  openInspector: ({
                    required String title,
                    String? subtitle,
                    required WidgetBuilder builder,
                  }) {},
                  closeInspector: () {},
                  onNotifyFeedback: (msg, {isError = false}) => feedback = msg,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final markAddendumBtn =
            find.byKey(const Key('admin_mark_addendum_venue_jhb_melville_03'));
        await tester.ensureVisible(markAddendumBtn);
        expect(markAddendumBtn, findsOneWidget);

        // Decline salon app -> confirm -> repo fails -> rolls back status.
        final declineSalonBtn =
            find.byKey(const Key('admin_salon_app_decline_app_salon_cpt_01'));
        await tester.ensureVisible(declineSalonBtn);
        await tester.tap(declineSalonBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(
          admin.salonApplications
              .firstWhere((a) => a.id == 'app_salon_cpt_01')
              .status,
          equals('pending_verification'),
        );
        expect(feedback, equals('Simulated salon app write error.'));
      },
    );

    testWidgets(
      'LooksModerationView opens photo lightbox, confirms Hide, and rolls back failed Founding Look seed',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);
        final failingRepo = _FailingAdminRepository(
          failSeedLook: true,
          failModerateLook: true,
        );
        final initialCount = admin.looks.length;

        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: AdminShellScaffold(
              actorId: 'admin_aqeelah',
              adminService: admin,
              repository: failingRepo,
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.tap(find.byKey(const Key('admin_ws_looks')));
        await tester.pumpAndSettle();

        // Tap look thumbnail -> opens lightbox dialog with InteractiveViewer.
        await tester.tap(
          find.byKey(const Key('admin_look_photo_vc_cpt_biab_french')),
        );
        await tester.pumpAndSettle();
        expect(
          find.byKey(const Key('admin_look_lightbox_dialog')),
          findsOneWidget,
        );
        expect(find.byType(InteractiveViewer), findsOneWidget);
        await tester.tap(find.byKey(const Key('admin_look_lightbox_close')));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_look_lightbox_dialog')), findsNothing);

        // Tap Hide -> confirm -> repo fails -> look remains approved.
        await tester.tap(
          find.byKey(const Key('admin_look_hide_vc_cpt_biab_french')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('admin_confirm_dialog')), findsOneWidget);
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(
          admin.looks
              .firstWhere((l) => l.item.id == 'vc_cpt_biab_french')
              .moderationStatus,
          equals('approved'),
        );

        // Seed Founding Look -> repo fails -> rolled back from adminService.looks.
        await tester.tap(find.byKey(const Key('admin_open_look_seeder_button')));
        await tester.pumpAndSettle();
        await tester.enterText(
          find.byKey(const Key('seeder_title_input')),
          'Rollback Test BIAB Set',
        );
        final seederSubmit = find.byKey(const Key('seeder_submit_button'));
        await tester.ensureVisible(seederSubmit);
        await tester.tap(seederSubmit);
        await tester.pumpAndSettle();
        expect(admin.looks.length, equals(initialCount));
        expect(find.text('Simulated seed look write error.'), findsOneWidget);
      },
    );

    testWidgets(
      'DisputesSafetyView filters tickets/alerts by cityFilter, aborts dispute mutation on write failure, and persists/rolls back Resolve No-Show',
      (tester) async {
        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);
        final disputes = DisputeResolutionService(
          uacMatrix: uac,
          walletService: wallet,
          adminCommandService: admin,
        );

        var bookingStatusSuccess = false;
        String? lastUpdatedBookingId;
        String? lastUpdatedBookingStatus;

        Widget buildView(String cityFilter) => MaterialApp(
              theme: AbeTheme.lightTheme,
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: DisputesSafetyView(
                    actorId: 'admin_rio',
                    actorUacGroup: AbeUacGroupId.superAdmin.code,
                    disputeService: disputes,
                    adminService: admin,
                    cityFilter: cityFilter,
                    onResolveDispute: ({
                      required DisputeTicket ticket,
                      required String bookingStatus,
                    }) async =>
                        const FirebaseWriteResult(
                      success: false,
                      errorMessage: 'Simulated dispute persistence failure.',
                    ),
                    onUpdateBookingStatus: ({
                      required String bookingId,
                      required String status,
                    }) async {
                      lastUpdatedBookingId = bookingId;
                      lastUpdatedBookingStatus = status;
                      return FirebaseWriteResult(
                        success: bookingStatusSuccess,
                        errorMessage: bookingStatusSuccess
                            ? null
                            : 'Simulated booking update failure.',
                      );
                    },
                  ),
                ),
              ),
            );

        // CPT filter: disp_01 + alert_pin_01 visible; disp_02 (JHB) + abuse_noshow_01 (JHB) hidden.
        await tester.pumpWidget(buildView('CPT'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dispute_card_disp_01')), findsOneWidget);
        expect(find.byKey(const Key('dispute_card_disp_02')), findsNothing);
        expect(
          find.byKey(const Key('admin_security_alert_alert_pin_01')),
          findsOneWidget,
        );
        expect(
          find.byKey(const Key('admin_abuse_card_abuse_noshow_01')),
          findsNothing,
        );

        // Failing onResolveDispute -> aborts mutation before wallet credit.
        await tester.tap(find.byKey(const Key('dispute_refund_client_disp_01')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(wallet.getClientWallet('client_naledi').balanceCents, equals(0));
        expect(
          find.text('Simulated dispute persistence failure.'),
          findsOneWidget,
        );

        // JHB filter: disp_02 + abuse_noshow_01 visible; alert_pin_01 hidden.
        await tester.pumpWidget(buildView('JHB'));
        await tester.pumpAndSettle();
        expect(find.byKey(const Key('dispute_card_disp_02')), findsOneWidget);
        expect(find.byKey(const Key('dispute_card_disp_01')), findsNothing);
        expect(
          find.byKey(const Key('admin_security_alert_alert_pin_01')),
          findsNothing,
        );
        expect(
          find.byKey(const Key('admin_abuse_card_abuse_noshow_01')),
          findsOneWidget,
        );

        // Resolve No-Show fails -> rolls back in-memory bookingStatus to no_show_review.
        final noShowBtn =
            find.byKey(const Key('admin_noshow_resolve_abuse_noshow_01'));
        await tester.ensureVisible(noShowBtn);
        await tester.tap(noShowBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(lastUpdatedBookingId, equals('bk_noshow_404'));
        expect(lastUpdatedBookingStatus, equals('cancelled_by_client'));
        expect(
          admin.cancellationAbuseRecords.first.isNoShowReview,
          isTrue,
        );

        // Resolve No-Show succeeds -> updates to cancelled_by_client.
        bookingStatusSuccess = true;
        await tester.ensureVisible(noShowBtn);
        await tester.tap(noShowBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(
          admin.cancellationAbuseRecords.first.bookingStatus,
          equals('cancelled_by_client'),
        );
      },
    );

    testWidgets(
      'VouchersUacView filters staff by cityFilter, supports CPT/JHB invite selector, confirms Revoke/UAC toggles, and rolls back failures',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 900);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final uac = UacPermissionMatrix();
        final wallet = WalletAndLedgerService();
        final admin = AdminCommandService(uacMatrix: uac, walletService: wallet);
        final failingRepo = _FailingAdminRepository(
          failSaveUacGroup: true,
          failSaveStaff: true,
        );
        final initialGroupCount = admin.groups.length;
        final initialStaffCount = admin.staffMembers.length;

        // 1. Failing repo: Create Custom Group, Invite Staff, UAC toggle, and Revoke Staff all roll back.
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: VouchersUacView(
                  actorId: 'admin_rio',
                  adminService: admin,
                  cityFilter: 'JHB',
                  searchQuery: '',
                  repository: failingRepo,
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // City filter 'JHB' hides CPT staff (Aqeelah) and keeps JHB staff (Rio).
        expect(find.text('Rio (Co-Founder)'), findsOneWidget);
        expect(find.text('Aqeelah (Co-Founder)'), findsNothing);

        // Toggle UAC permission -> confirm -> repo fails -> permission unchanged.
        final permChip = find.byKey(
          const Key('perm_toggle_support_agent_techs.approve'),
        );
        await tester.ensureVisible(permChip);
        await tester.tap(permChip);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();
        expect(
          uac.permissionsForGroup('support_agent').contains('techs.approve'),
          isFalse,
        );

        // Create custom UAC group -> repo fails -> removed from admin.groups.
        await tester.enterText(
          find.byKey(const Key('admin_custom_group_input')),
          'Finance Temp',
        );
        await tester.tap(find.byKey(const Key('admin_create_uac_group_button')));
        await tester.pumpAndSettle();
        expect(admin.groups.length, equals(initialGroupCount));

        // Invite staff -> repo fails -> removed from admin.staffMembers.
        await tester.enterText(
          find.byKey(const Key('admin_invite_name_input')),
          'Thabo Ops',
        );
        await tester.enterText(
          find.byKey(const Key('admin_invite_email_input')),
          'thabo.ops@glossit.co.za',
        );
        await tester.tap(find.byKey(const Key('admin_invite_staff_button')));
        await tester.pumpAndSettle();
        expect(admin.staffMembers.length, equals(initialStaffCount));

        // 2. Passing repo: Invite Staff in JHB succeeds, and Revoke Staff confirms & works.
        await tester.pumpWidget(
          MaterialApp(
            theme: AbeTheme.lightTheme,
            home: Scaffold(
              body: SingleChildScrollView(
                padding: const EdgeInsets.all(16),
                child: VouchersUacView(
                  actorId: 'admin_rio',
                  adminService: admin,
                  cityFilter: 'JHB',
                  searchQuery: '',
                  repository: AdminFirestoreRepository(),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.enterText(
          find.byKey(const Key('admin_invite_name_input')),
          'Nomsa JHB',
        );
        await tester.enterText(
          find.byKey(const Key('admin_invite_email_input')),
          'nomsa@glossit.co.za',
        );
        await tester.tap(find.byKey(const Key('admin_invite_staff_button')));
        await tester.pumpAndSettle();

        final nomsa = admin.staffMembers.firstWhere(
          (m) => m.email == 'nomsa@glossit.co.za',
        );
        expect(nomsa.city, equals('JHB'));
        expect(nomsa.isActive, isTrue);

        final revokeBtn = find.byKey(Key('revoke_staff_${nomsa.userId}'));
        await tester.ensureVisible(revokeBtn);
        await tester.tap(revokeBtn);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('admin_confirm_proceed_button')));
        await tester.pumpAndSettle();

        expect(
          admin.staffMembers
              .firstWhere((m) => m.userId == nomsa.userId)
              .isActive,
          isFalse,
        );
      },
    );
  });
}
