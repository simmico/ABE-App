import 'dart:convert';
import 'dart:typed_data';

import 'package:abe_app/features/booking/data/hardware_security_adapters.dart';
import 'package:abe_app/features/booking/domain/services/appointment_completion_lock_service.dart';
import 'package:abe_app/features/booking/presentation/screens/tech_complete_appointment_screen.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('AppointmentCompletionLockService (Item 13)', () {
    test('rejects gallery uploads and accepts only camera source', () {
      expect(
        () => LiveCaptureSource.requireCamera('gallery'),
        throwsArgumentError,
      );
      expect(
        () => LiveCaptureSource.requireCamera('file_picker'),
        throwsArgumentError,
      );
      expect(
        () => LiveCapturedNailPhoto(
          localCaptureId: 'img_1',
          rawImageBytesBase64: 'YWJj',
          capturedAtUtc: DateTime.utc(2026, 11, 14, 12, 0),
          source: 'gallery',
        ),
        throwsArgumentError,
      );
      expect(
        LiveCaptureSource.requireCamera('camera'),
        equals(LiveCaptureSource.camera),
      );
    });

    test('blocks transition to completed without in_progress status or verified completionPhotoUrl', () {
      final service = AppointmentCompletionLockService();
      service.setBookingStatus('bk_200', 'confirmed');

      expect(
        () => service.completeBookingDirectlyWithVerifiedUrl(
          bookingId: 'bk_200',
          completionPhotoUrl: 'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_200.jpg?alt=media',
          photoSource: 'camera',
        ),
        throwsStateError,
      );

      service.setBookingStatus('bk_200', 'in_progress');
      expect(
        () => service.completeBookingDirectlyWithVerifiedUrl(
          bookingId: 'bk_200',
          completionPhotoUrl: '',
          photoSource: 'camera',
        ),
        throwsArgumentError,
      );
      expect(
        () => service.completeBookingDirectlyWithVerifiedUrl(
          bookingId: 'bk_200',
          completionPhotoUrl: 'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_200.jpg?alt=media',
          photoSource: 'gallery',
        ),
        throwsArgumentError,
      );
    });

    test('completes online booking and triggers pending payout ledger move', () async {
      final service = AppointmentCompletionLockService();
      service.setBookingStatus('bk_201', 'in_progress');
      String? unlockedBooking;

      final photo = await service.captureLiveCompletionPhoto(
        bookingId: 'bk_201',
        techId: 'tech_cpt_1',
      );
      expect(photo, isNotNull);

      final outcome = await service.submitLiveCompletionPhoto(
        bookingId: 'bk_201',
        techId: 'tech_cpt_1',
        photo: photo!,
        onPayoutUnlocked: (bookingId, url) {
          unlockedBooking = bookingId;
        },
      );

      expect(outcome.completed, isTrue);
      expect(outcome.bookingStatus, equals('completed'));
      expect(outcome.payoutMovedToPendingLedger, isTrue);
      expect(outcome.completionPhotoUrl, isNotNull);
      expect(unlockedBooking, equals('bk_201'));
      expect(service.isPayoutMovedToPendingLedger('bk_201'), isTrue);
    });

    test('queues encrypted offline live photo when signal drops and syncs on recovery', () async {
      final gateway = SimulatedCompletionPhotoUploadGateway(isOnline: false);
      final service = AppointmentCompletionLockService(uploadGateway: gateway);
      service.setBookingStatus('bk_202', 'in_progress');

      final photo = await service.captureLiveCompletionPhoto(
        bookingId: 'bk_202',
        techId: 'tech_jhb_1',
      );

      final offlineOutcome = await service.submitLiveCompletionPhoto(
        bookingId: 'bk_202',
        techId: 'tech_jhb_1',
        photo: photo!,
      );

      expect(offlineOutcome.completed, isFalse);
      expect(offlineOutcome.queuedOffline, isTrue);
      expect(offlineOutcome.bookingStatus, equals('in_progress'));
      expect(offlineOutcome.payoutMovedToPendingLedger, isFalse);
      expect(service.offlineQueue.pendingItems, hasLength(1));

      // Verify payload is encrypted (does not contain raw base64 plaintext)
      final queuedItem = service.offlineQueue.pendingItems.first;
      expect(
        queuedItem.encryptedPayloadBase64.contains(photo.rawImageBytesBase64),
        isFalse,
      );

      // Signal returns
      gateway.isOnline = true;
      final flushed = await service.flushOfflineQueue();
      expect(flushed, hasLength(1));
      expect(flushed.first.completed, isTrue);
      expect(flushed.first.bookingStatus, equals('completed'));
      expect(flushed.first.payoutMovedToPendingLedger, isTrue);
      expect(service.offlineQueue.pendingItems, isEmpty);
    });

    test('rejects http:// URLs, tampered offline queue payloads, and avoids duplicate payout triggers', () async {
      final service = AppointmentCompletionLockService();
      service.setBookingStatus('bk_203', 'in_progress', techId: 'tech_203');

      expect(
        () => service.completeBookingDirectlyWithVerifiedUrl(
          bookingId: 'bk_203',
          completionPhotoUrl: 'http://insecure.glossit.co.za/photo.jpg',
          photoSource: 'camera',
        ),
        throwsArgumentError,
      );

      final photo = await service.captureLiveCompletionPhoto(
        bookingId: 'bk_203',
        techId: 'tech_203',
      );

      var payoutCallbacks = 0;
      await service.submitLiveCompletionPhoto(
        bookingId: 'bk_203',
        techId: 'tech_203',
        photo: photo!,
        onPayoutUnlocked: (_, _) => payoutCallbacks++,
      );
      await service.submitLiveCompletionPhoto(
        bookingId: 'bk_203',
        techId: 'tech_203',
        photo: photo,
        onPayoutUnlocked: (_, _) => payoutCallbacks++,
      );
      expect(payoutCallbacks, equals(1));

      final queue = OfflineEncryptedPhotoQueue();
      final item = queue.enqueue(
        bookingId: 'bk_204',
        techId: 'tech_204',
        photo: photo,
      );
      final tampered = QueuedOfflineCompletionPhoto(
        queueId: item.queueId,
        bookingId: item.bookingId,
        techId: item.techId,
        encryptedPayloadBase64: item.encryptedPayloadBase64,
        integrityTag: '00000000',
        capturedAtUtc: item.capturedAtUtc,
        source: item.source,
      );
      expect(() => queue.decryptItem(tampered), throwsStateError);
    });
  });

  group('TechCompleteAppointmentScreen Widget Tests', () {
    testWidgets('captures live photo, handles offline queue, and syncs to complete', (tester) async {
      final gateway = SimulatedCompletionPhotoUploadGateway(isOnline: false);
      final service = AppointmentCompletionLockService(uploadGateway: gateway);
      service.setBookingStatus('bk_ui_comp', 'in_progress');
      AppointmentCompletionOutcome? completedOutcome;

      await tester.pumpWidget(
        MaterialApp(
          home: TechCompleteAppointmentScreen(
            bookingId: 'bk_ui_comp',
            techId: 'tech_ui',
            clientName: 'Amahle D.',
            lookTitle: 'Soft Gel Extensions + Soak-Off',
            netEarningsZar: 476,
            completionService: service,
            onAppointmentCompleted: (outcome) => completedOutcome = outcome,
          ),
        ),
      );

      expect(find.text('Take a photo of the finished nails'), findsOneWidget);

      final captureBtn = find.byKey(const Key('capture_live_photo_button'));
      await tester.ensureVisible(captureBtn);
      await tester.pumpAndSettle();
      await tester.tap(captureBtn);
      await tester.pumpAndSettle();

      final submitBtn = find.byKey(const Key('submit_completion_photo_button'));
      await tester.ensureVisible(submitBtn);
      await tester.pumpAndSettle();
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      expect(find.byKey(const Key('offline_queue_banner')), findsOneWidget);
      expect(completedOutcome, isNull);

      gateway.isOnline = true;
      final flushBtn = find.byKey(const Key('flush_offline_queue_button'));
      await tester.ensureVisible(flushBtn);
      await tester.pumpAndSettle();
      await tester.tap(flushBtn);
      await tester.pumpAndSettle();

      expect(completedOutcome?.completed, isTrue);
      expect(completedOutcome?.bookingStatus, equals('completed'));
      expect(find.text('Booking Completed'), findsOneWidget);
      expect(find.byKey(const Key('camera_only_badge')), findsOneWidget);
    });

    testWidgets('supports tap-to-zoom lightbox, post-completion Done/View Earnings CTAs, and matches bookingId on offline flush', (tester) async {
      final gateway = SimulatedCompletionPhotoUploadGateway(isOnline: false);
      final service = AppointmentCompletionLockService(uploadGateway: gateway);
      service.setBookingStatus('bk_other', 'in_progress', techId: 'tech_ui');
      service.setBookingStatus('bk_target', 'in_progress', techId: 'tech_ui');

      // Queue an earlier offline photo for a different booking.
      final otherPhoto = await service.captureLiveCompletionPhoto(
        bookingId: 'bk_other',
        techId: 'tech_ui',
      );
      await service.submitLiveCompletionPhoto(
        bookingId: 'bk_other',
        techId: 'tech_ui',
        photo: otherPhoto!,
      );

      var doneTapped = false;
      var earningsTapped = false;
      AppointmentCompletionOutcome? completedOutcome;

      await tester.pumpWidget(
        MaterialApp(
          home: TechCompleteAppointmentScreen(
            bookingId: 'bk_target',
            techId: 'tech_ui',
            clientName: 'Amahle D.',
            lookTitle: 'Soft Gel Extensions + Soak-Off',
            netEarningsZar: 476,
            completionService: service,
            onAppointmentCompleted: (outcome) => completedOutcome = outcome,
            onDone: () => doneTapped = true,
            onViewEarnings: () => earningsTapped = true,
          ),
        ),
      );

      final captureBtn = find.byKey(const Key('capture_live_photo_button'));
      await tester.ensureVisible(captureBtn);
      await tester.pumpAndSettle();
      await tester.tap(captureBtn);
      await tester.pumpAndSettle();

      // Tap photo preview to open zoomable lightbox and close it cleanly.
      final previewTap = find.byKey(const Key('completion_photo_preview_tap'));
      await tester.ensureVisible(previewTap);
      await tester.pumpAndSettle();
      await tester.tap(previewTap);
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('completion_photo_lightbox')), findsOneWidget);
      await tester.tap(find.byKey(const Key('completion_photo_lightbox_close')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('completion_photo_lightbox')), findsNothing);

      // Submit offline -> queues bk_target alongside bk_other
      final submitBtn = find.byKey(const Key('submit_completion_photo_button'));
      await tester.ensureVisible(submitBtn);
      await tester.tap(submitBtn);
      await tester.pumpAndSettle();

      // Flush offline queue -> must match bk_target's own synced record
      gateway.isOnline = true;
      final flushBtn = find.byKey(const Key('flush_offline_queue_button'));
      await tester.ensureVisible(flushBtn);
      await tester.tap(flushBtn);
      await tester.pumpAndSettle();

      expect(completedOutcome?.completed, isTrue);
      expect(
        completedOutcome?.completionPhotoUrl,
        equals(service.completionPhotoUrlForBooking('bk_target')),
      );

      final doneBtn = find.byKey(const Key('complete_appointment_done_button'));
      await tester.ensureVisible(doneBtn);
      await tester.tap(doneBtn);
      await tester.pumpAndSettle();
      expect(doneTapped, isTrue);

      final earningsBtn =
          find.byKey(const Key('complete_appointment_view_earnings_button'));
      await tester.ensureVisible(earningsBtn);
      await tester.tap(earningsBtn);
      await tester.pumpAndSettle();
      expect(earningsTapped, isTrue);
    });
  });

  group('Hardware Camera, Firebase Storage & Cloud Functions Completion Adapters (PB-M2)', () {
    test('ImagePickerCameraAdapter enforces ImageSource.camera and rejects gallery source', () async {
      expect(
        () => ImagePickerCameraAdapter.assertCameraSource(ImageSource.gallery),
        throwsArgumentError,
      );

      ImageSource? capturedSource;
      final sampleBytes = Uint8List.fromList(<int>[0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
      final adapter = ImagePickerCameraAdapter(
        clock: () => DateTime.utc(2026, 12, 11, 10, 15),
        captureImageOverride: (source) async {
          capturedSource = source;
          return XFile.fromData(
            sampleBytes,
            name: 'finished_nails.jpg',
            mimeType: 'image/jpeg',
          );
        },
      );

      final photo = await adapter.captureFromLiveCamera(
        bookingId: 'bk_cam_1',
        techId: 'tech_cam_1',
      );

      expect(capturedSource, equals(ImageSource.camera));
      expect(photo, isNotNull);
      expect(photo!.source, equals(LiveCaptureSource.camera));
      expect(base64Decode(photo.rawImageBytesBase64), equals(sampleBytes));

      final cancelledAdapter = ImagePickerCameraAdapter(
        captureImageOverride: (_) async => null,
      );
      expect(
        await cancelledAdapter.captureFromLiveCamera(
          bookingId: 'bk_cam_1',
          techId: 'tech_cam_1',
        ),
        isNull,
      );
    });

    test('FirebaseStorageCompletionPhotoUploadGateway uploads to completions/{bookingId}/{captureId}.jpg with captureSource metadata', () async {
      String? uploadedPath;
      Uint8List? uploadedBytes;
      SettableMetadata? uploadedMeta;

      final gateway = FirebaseStorageCompletionPhotoUploadGateway(
        uploadTransport: ({
          required String storagePath,
          required Uint8List bytes,
          required SettableMetadata metadata,
        }) async {
          uploadedPath = storagePath;
          uploadedBytes = bytes;
          uploadedMeta = metadata;
          return 'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/$storagePath?alt=media';
        },
      );

      final sampleBytes = Uint8List.fromList(<int>[10, 20, 30, 40]);
      final photo = LiveCapturedNailPhoto(
        localCaptureId: 'cam_bk_up_1_170000',
        rawImageBytesBase64: base64Encode(sampleBytes),
        capturedAtUtc: DateTime.utc(2026, 12, 11, 11, 0),
        source: 'camera',
      );

      final url = await gateway.uploadLivePhoto(
        bookingId: 'bk_up_1',
        techId: 'tech_up_1',
        photo: photo,
      );

      expect(uploadedPath, equals('completions/bk_up_1/cam_bk_up_1_170000.jpg'));
      expect(uploadedBytes, equals(sampleBytes));
      expect(uploadedMeta?.contentType, equals('image/jpeg'));
      expect(uploadedMeta?.customMetadata?['captureSource'], equals('camera'));
      expect(uploadedMeta?.customMetadata?['bookingId'], equals('bk_up_1'));
      expect(uploadedMeta?.customMetadata?['techId'], equals('tech_up_1'));
      expect(url, startsWith('https://firebasestorage.googleapis.com/'));
    });

    test('CloudFunctionsService.completeAppointmentAndSettle integrates with AppointmentCompletionLockService', () async {
      final calls = <String>[];
      Map<String, dynamic>? settlePayload;

      final functionsService = CloudFunctionsService(
        callableTransport: (functionName, payload) async {
          calls.add(functionName);
          if (functionName == 'completeAppointmentAndSettle') {
            settlePayload = payload;
            return <String, dynamic>{
              'completed': true,
              'bookingStatus': 'completed',
              'liveCompletionPhotoUrl': payload['liveCompletionPhotoUrl'],
            };
          }
          return <String, dynamic>{'bookingId': 'bk_fn_1', 'status': 'pending_payment'};
        },
      );

      expect(
        () => functionsService.completeAppointmentAndSettle(
          bookingId: 'bk_fn_1',
          liveCompletionPhotoUrl: 'https://firebasestorage.googleapis.com/photo.jpg',
          photoSource: 'gallery',
        ),
        throwsArgumentError,
      );
      expect(
        () => functionsService.completeAppointmentAndSettle(
          bookingId: 'bk_fn_1',
          liveCompletionPhotoUrl: 'http://insecure.glossit.co.za/photo.jpg',
          photoSource: 'camera',
        ),
        throwsArgumentError,
      );

      final cameraAdapter = ImagePickerCameraAdapter(
        clock: () => DateTime.utc(2026, 12, 11, 12, 0),
        captureImageOverride: (_) async => XFile.fromData(
          Uint8List.fromList(<int>[1, 2, 3, 4]),
          name: 'nails.jpg',
        ),
      );
      final uploadGateway = FirebaseStorageCompletionPhotoUploadGateway(
        uploadTransport: ({
          required String storagePath,
          required Uint8List bytes,
          required SettableMetadata metadata,
        }) async {
          return 'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_fn_1.jpg?alt=media';
        },
      );

      final service = AppointmentCompletionLockService(
        cameraAdapter: cameraAdapter,
        uploadGateway: uploadGateway,
        remoteSettleHandler: functionsService.completeAppointmentAndSettle,
      );
      service.setBookingStatus('bk_fn_1', 'in_progress', techId: 'tech_fn_1');

      final captured = await service.captureLiveCompletionPhoto(
        bookingId: 'bk_fn_1',
        techId: 'tech_fn_1',
      );
      expect(captured, isNotNull);

      String? unlockedUrl;
      final outcome = await service.submitLiveCompletionPhoto(
        bookingId: 'bk_fn_1',
        techId: 'tech_fn_1',
        photo: captured!,
        onPayoutUnlocked: (_, url) => unlockedUrl = url,
      );

      expect(calls, equals(<String>['completeAppointmentAndSettle']));
      expect(settlePayload?['photoSource'], equals('camera'));
      expect(outcome.completed, isTrue);
      expect(outcome.bookingStatus, equals('completed'));
      expect(outcome.payoutMovedToPendingLedger, isTrue);
      expect(unlockedUrl, startsWith('https://firebasestorage.googleapis.com/'));

      final checkoutResp = await functionsService.createCheckoutSession(<String, dynamic>{
        'lookId': 'look_1',
      });
      expect(checkoutResp['bookingId'], equals('bk_fn_1'));
      expect(calls, contains('createCheckoutSession'));
    });
  });
}
