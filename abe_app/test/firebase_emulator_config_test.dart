import 'dart:convert';
import 'dart:typed_data';

import 'package:abe_app/core/config/app_environment.dart';
import 'package:abe_app/features/booking/data/hardware_security_adapters.dart';
import 'package:abe_app/features/booking/domain/services/appointment_completion_lock_service.dart';
import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Firebase Emulator Config & Host Resolution', () {
    test('defaults USE_FIREBASE_EMULATORS to false and supports true override in dev/staging', () {
      final defaultConfig = AbeEnvironmentConfig.fromDartDefines(envOverride: 'dev');
      expect(defaultConfig.useFirebaseEmulators, isFalse);

      final devEmulator = AbeEnvironmentConfig.fromDartDefines(
        envOverride: 'dev',
        useFirebaseEmulatorsOverride: true,
      );
      expect(devEmulator.useFirebaseEmulators, isTrue);
      expect(AbeEnvironmentConfig.authEmulatorPort, 9099);
      expect(AbeEnvironmentConfig.firestoreEmulatorPort, 8080);
      expect(AbeEnvironmentConfig.storageEmulatorPort, 9199);
      expect(AbeEnvironmentConfig.functionsEmulatorPort, 5001);

      final stagingEmulator = AbeEnvironmentConfig.fromDartDefines(
        envOverride: 'staging',
        useFirebaseEmulatorsOverride: true,
      );
      expect(stagingEmulator.useFirebaseEmulators, isTrue);
    });

    test('resolves 10.0.2.2 on Android native and localhost on Web, Desktop, and iOS', () {
      expect(
        AbeEnvironmentConfig.resolveEmulatorHost(
          isWebOverride: false,
          platformOverride: TargetPlatform.android,
        ),
        '10.0.2.2',
      );
      expect(
        AbeEnvironmentConfig.resolveEmulatorHost(
          isWebOverride: true,
          platformOverride: TargetPlatform.android,
        ),
        'localhost',
      );
      expect(
        AbeEnvironmentConfig.resolveEmulatorHost(
          isWebOverride: true,
          platformOverride: TargetPlatform.windows,
        ),
        'localhost',
      );
      expect(
        AbeEnvironmentConfig.resolveEmulatorHost(
          isWebOverride: false,
          platformOverride: TargetPlatform.windows,
        ),
        'localhost',
      );
      expect(
        AbeEnvironmentConfig.resolveEmulatorHost(
          isWebOverride: false,
          platformOverride: TargetPlatform.macOS,
        ),
        'localhost',
      );
      expect(
        AbeEnvironmentConfig.resolveEmulatorHost(
          isWebOverride: false,
          platformOverride: TargetPlatform.linux,
        ),
        'localhost',
      );
      expect(
        AbeEnvironmentConfig.resolveEmulatorHost(
          isWebOverride: false,
          platformOverride: TargetPlatform.iOS,
        ),
        'localhost',
      );
    });

    test('rejects USE_FIREBASE_EMULATORS=true in production builds', () {
      expect(
        () => AbeEnvironmentConfig.fromDartDefines(
          envOverride: 'prod',
          peachEntityIdOverride: '8ac9a4ca_abe_prod_entity',
          reCaptchaSiteKeyOverride: '6Lc_abe_prod_site_key',
          useFirebaseEmulatorsOverride: true,
        ),
        throwsStateError,
      );
    });

    test('allows Storage emulator URLs only when allowEmulatorUrls is true', () async {
      const emulatorLocalhostUrl =
          'http://localhost:9199/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_1%2Fcam_1.jpg?alt=media';
      const emulatorAndroidUrl =
          'http://10.0.2.2:9199/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_1%2Fcam_1.jpg?alt=media';
      const arbitraryHttpUrl = 'http://evil.example.com/photo.jpg';
      const wrongPortUrl = 'http://localhost:8080/photo.jpg';
      const prodHttpsUrl =
          'https://firebasestorage.googleapis.com/v0/b/abe-beauty-sa-6cc5a.firebasestorage.app/o/completions%2Fbk_1%2Fcam_1.jpg?alt=media';

      expect(AbeEnvironmentConfig.isAllowedStorageUrl(prodHttpsUrl), isTrue);
      expect(
        AbeEnvironmentConfig.isAllowedStorageUrl(emulatorLocalhostUrl),
        isFalse,
      );
      expect(
        AbeEnvironmentConfig.isAllowedStorageUrl(emulatorAndroidUrl),
        isFalse,
      );
      expect(
        AbeEnvironmentConfig.isAllowedStorageUrl(
          emulatorLocalhostUrl,
          allowEmulatorUrls: true,
        ),
        isTrue,
      );
      expect(
        AbeEnvironmentConfig.isAllowedStorageUrl(
          emulatorAndroidUrl,
          allowEmulatorUrls: true,
        ),
        isTrue,
      );
      expect(
        AbeEnvironmentConfig.isAllowedStorageUrl(
          arbitraryHttpUrl,
          allowEmulatorUrls: true,
        ),
        isFalse,
      );
      expect(
        AbeEnvironmentConfig.isAllowedStorageUrl(
          wrongPortUrl,
          allowEmulatorUrls: true,
        ),
        isFalse,
      );

      final photo = LiveCapturedNailPhoto(
        localCaptureId: 'cam_1',
        rawImageBytesBase64: base64Encode(Uint8List.fromList(<int>[1, 2, 3])),
        capturedAtUtc: DateTime.utc(2026, 12, 17, 18, 0),
        source: 'camera',
      );

      final strictGateway = FirebaseStorageCompletionPhotoUploadGateway(
        uploadTransport: ({required storagePath, required bytes, required metadata}) async =>
            emulatorLocalhostUrl,
      );
      await expectLater(
        () => strictGateway.uploadLivePhoto(
          bookingId: 'bk_1',
          techId: 'tech_1',
          photo: photo,
        ),
        throwsStateError,
      );

      final emulatorGateway = FirebaseStorageCompletionPhotoUploadGateway(
        allowEmulatorUrls: true,
        uploadTransport: ({required storagePath, required bytes, required metadata}) async =>
            emulatorAndroidUrl,
      );
      final uploadedUrl = await emulatorGateway.uploadLivePhoto(
        bookingId: 'bk_1',
        techId: 'tech_1',
        photo: photo,
      );
      expect(uploadedUrl, emulatorAndroidUrl);

      final strictFunctions = CloudFunctionsService(
        callableTransport: (name, payload) async => <String, dynamic>{
          'completed': true,
          'bookingStatus': 'completed',
        },
      );
      await expectLater(
        () => strictFunctions.completeAppointmentAndSettle(
          bookingId: 'bk_1',
          liveCompletionPhotoUrl: emulatorLocalhostUrl,
        ),
        throwsArgumentError,
      );

      final emulatorFunctions = CloudFunctionsService(
        allowEmulatorUrls: true,
        callableTransport: (name, payload) async => <String, dynamic>{
          'completed': true,
          'bookingStatus': 'completed',
          'liveCompletionPhotoUrl': payload['liveCompletionPhotoUrl'],
        },
      );
      final outcome = await emulatorFunctions.completeAppointmentAndSettle(
        bookingId: 'bk_1',
        liveCompletionPhotoUrl: emulatorLocalhostUrl,
      );
      expect(outcome.completed, isTrue);
      expect(outcome.completionPhotoUrl, emulatorLocalhostUrl);
    });
  });
}
