import 'dart:convert';
import 'dart:typed_data';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:image_picker/image_picker.dart';
import 'package:local_auth/local_auth.dart';

import '../../../../core/config/app_environment.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../domain/models/appointment_lock_models.dart';
import '../domain/services/appointment_completion_lock_service.dart';
import '../domain/services/appointment_start_lock_service.dart';

typedef BiometricAvailabilityProbe = Future<bool> Function();
typedef BiometricPromptRunner = Future<bool> Function(String reason);
typedef SelfieFallbackRunner = Future<bool> Function({
  required String techId,
  required String reason,
});
typedef LiveCameraPickRunner = Future<XFile?> Function(ImageSource source);
typedef StorageBytesUploadTransport = Future<String> Function({
  required String storagePath,
  required Uint8List bytes,
  required SettableMetadata metadata,
});
typedef CloudCallableTransport = Future<Map<String, dynamic>> Function(
  String functionName,
  Map<String, dynamic> payload,
);

/// Production biometric adapter backed by `local_auth` with a strict
/// live in-app camera selfie fallback for devices without biometrics or
/// nail technicians wearing nitrile gloves.
class LocalAuthBiometricAdapter implements BiometricVerificationAdapter {
  LocalAuthBiometricAdapter({
    this.localAuth,
    this.imagePicker,
    this.isBiometricAvailableOverride,
    this.authenticateWithBiometricsOverride,
    this.selfieFallback,
    this.allowSelfieFallbackOnFailure = true,
  });

  final LocalAuthentication? localAuth;
  final ImagePicker? imagePicker;
  final BiometricAvailabilityProbe? isBiometricAvailableOverride;
  final BiometricPromptRunner? authenticateWithBiometricsOverride;
  final SelfieFallbackRunner? selfieFallback;
  final bool allowSelfieFallbackOnFailure;

  bool _lastAttemptUsedSelfieFallback = false;
  bool get lastAttemptUsedSelfieFallback => _lastAttemptUsedSelfieFallback;

  @override
  Future<bool> authenticateTech({
    required String techId,
    required String reason,
  }) async {
    _lastAttemptUsedSelfieFallback = false;
    final cleanTechId = InputSanitiser.sanitiseText(techId, maxLength: 128);
    if (cleanTechId.isEmpty) return false;

    final cleanReason = InputSanitiser.sanitiseText(reason, maxLength: 200);
    final promptReason = cleanReason.isEmpty
        ? 'Confirm your identity before entering the client 4-digit PIN.'
        : cleanReason;

    var biometricSupported = false;
    try {
      final availabilityProbe = isBiometricAvailableOverride;
      if (availabilityProbe != null) {
        biometricSupported = await availabilityProbe();
      } else {
        final auth = localAuth ?? LocalAuthentication();
        final canCheck = await auth.canCheckBiometrics;
        final deviceSupported = await auth.isDeviceSupported();
        biometricSupported = canCheck || deviceSupported;
      }
    } catch (_) {
      biometricSupported = false;
    }

    if (biometricSupported) {
      try {
        final promptOverride = authenticateWithBiometricsOverride;
        final passed = promptOverride != null
            ? await promptOverride(promptReason)
            : await (localAuth ?? LocalAuthentication()).authenticate(
                localizedReason: promptReason,
                biometricOnly: false,
                persistAcrossBackgrounding: true,
              );
        if (passed) {
          return true;
        }
      } catch (_) {
        // Fall through to live selfie fallback if enabled.
      }
    }

    if (!allowSelfieFallbackOnFailure) {
      return false;
    }

    return authenticateWithSelfieFallback(
      techId: cleanTechId,
      reason: promptReason,
    );
  }

  /// Captures a live in-app front-camera selfie when biometrics fail or
  /// the nail technician is wearing nitrile gloves.
  Future<bool> authenticateWithSelfieFallback({
    required String techId,
    required String reason,
  }) async {
    final cleanTechId = InputSanitiser.sanitiseText(techId, maxLength: 128);
    if (cleanTechId.isEmpty) return false;

    final customSelfieFallback = selfieFallback;
    if (customSelfieFallback != null) {
      final passed = await customSelfieFallback(
        techId: cleanTechId,
        reason: reason,
      );
      _lastAttemptUsedSelfieFallback = passed;
      return passed;
    }

    final picker = imagePicker ?? ImagePicker();
    final XFile? selfie = await picker.pickImage(
      source: ImageSource.camera,
      preferredCameraDevice: CameraDevice.front,
      imageQuality: 80,
      maxWidth: 1080,
      maxHeight: 1080,
    );
    if (selfie == null) {
      _lastAttemptUsedSelfieFallback = false;
      return false;
    }
    final bytes = await selfie.readAsBytes();
    final passed = bytes.isNotEmpty;
    _lastAttemptUsedSelfieFallback = passed;
    return passed;
  }
}

/// Production live-camera adapter strictly enforcing `ImageSource.camera`
/// (gallery selection is absent and rejected).
class ImagePickerCameraAdapter implements LiveCameraCaptureAdapter {
  ImagePickerCameraAdapter({
    this.picker,
    this.captureImageOverride,
    DateTime Function()? clock,
    this.imageQuality = 85,
    this.maxWidth = 1600,
    this.maxHeight = 1600,
  }) : _clock = clock ?? DateTime.now;

  final ImagePicker? picker;
  final LiveCameraPickRunner? captureImageOverride;
  final DateTime Function() _clock;
  final int imageQuality;
  final double maxWidth;
  final double maxHeight;

  /// Guard asserting that only `ImageSource.camera` is ever permitted.
  static void assertCameraSource(ImageSource source) {
    if (source != ImageSource.camera) {
      throw ArgumentError.value(
        source,
        'source',
        'Live Completion Lock: ImageSource.gallery is strictly disabled; only ImageSource.camera is permitted.',
      );
    }
  }

  @override
  Future<LiveCapturedNailPhoto?> captureFromLiveCamera({
    required String bookingId,
    required String techId,
  }) async {
    final cleanBookingId =
        InputSanitiser.sanitiseText(bookingId, maxLength: 128);
    final cleanTechId = InputSanitiser.sanitiseText(techId, maxLength: 128);
    if (cleanBookingId.isEmpty || cleanTechId.isEmpty) {
      throw ArgumentError('bookingId and techId are required for live capture.');
    }

    const source = ImageSource.camera;
    assertCameraSource(source);

    final override = captureImageOverride;
    final XFile? picked = override != null
        ? await override(source)
        : await (picker ?? ImagePicker()).pickImage(
            source: source,
            preferredCameraDevice: CameraDevice.rear,
            imageQuality: imageQuality,
            maxWidth: maxWidth,
            maxHeight: maxHeight,
          );

    if (picked == null) {
      return null;
    }

    final bytes = await picked.readAsBytes();
    if (bytes.isEmpty) {
      throw StateError('Captured live camera photo contains no image bytes.');
    }

    final now = _clock().toUtc();
    return LiveCapturedNailPhoto(
      localCaptureId: 'cam_${cleanBookingId}_${now.millisecondsSinceEpoch}',
      rawImageBytesBase64: base64Encode(bytes),
      capturedAtUtc: now,
      source: 'camera',
    );
  }
}

/// Uploads live camera completion photos to Firebase Storage under
/// `completions/{bookingId}/{captureId}.jpg` with `captureSource: 'camera'`
/// custom metadata.
class FirebaseStorageCompletionPhotoUploadGateway
    implements CompletionPhotoUploadGateway {
  FirebaseStorageCompletionPhotoUploadGateway({
    this.storage,
    this.uploadTransport,
    this.allowEmulatorUrls = false,
  });

  final FirebaseStorage? storage;
  final StorageBytesUploadTransport? uploadTransport;
  final bool allowEmulatorUrls;

  @override
  Future<String> uploadLivePhoto({
    required String bookingId,
    required String techId,
    required LiveCapturedNailPhoto photo,
  }) async {
    LiveCaptureSource.requireCamera(photo.source.code);

    final cleanBookingId =
        InputSanitiser.sanitiseText(bookingId, maxLength: 128);
    final cleanTechId = InputSanitiser.sanitiseText(techId, maxLength: 128);
    final cleanCaptureId =
        InputSanitiser.sanitiseText(photo.localCaptureId, maxLength: 128);

    if (cleanBookingId.isEmpty ||
        cleanTechId.isEmpty ||
        cleanCaptureId.isEmpty) {
      throw ArgumentError(
        'bookingId, techId, and localCaptureId are required to upload completion photo.',
      );
    }

    final Uint8List bytes = base64Decode(photo.rawImageBytesBase64);
    if (bytes.isEmpty) {
      throw ArgumentError('Completion photo image payload cannot be empty.');
    }

    final storagePath = 'completions/$cleanBookingId/$cleanCaptureId.jpg';
    final metadata = SettableMetadata(
      contentType: 'image/jpeg',
      customMetadata: <String, String>{
        'captureSource': 'camera',
        'bookingId': cleanBookingId,
        'techId': cleanTechId,
        'capturedAtIso': photo.capturedAtUtc.toUtc().toIso8601String(),
      },
    );

    final transport = uploadTransport;
    if (transport != null) {
      final url = await transport(
        storagePath: storagePath,
        bytes: bytes,
        metadata: metadata,
      );
      if (!AbeEnvironmentConfig.isAllowedStorageUrl(
        url,
        allowEmulatorUrls: allowEmulatorUrls,
      )) {
        throw StateError('Completion photo upload must return an HTTPS URL.');
      }
      return url;
    }

    if (Firebase.apps.isEmpty) {
      throw StateError(
        'Firebase Storage unavailable in offline mode; upload deferred.',
      );
    }

    final resolvedStorage = storage ?? FirebaseStorage.instance;
    final ref = resolvedStorage.ref(storagePath);
    await ref.putData(bytes, metadata);
    final downloadUrl = await ref.getDownloadURL();
    if (!AbeEnvironmentConfig.isAllowedStorageUrl(
      downloadUrl,
      allowEmulatorUrls: allowEmulatorUrls,
    )) {
      throw StateError('Firebase Storage returned a non-HTTPS URL.');
    }
    return downloadUrl;
  }
}

/// Typed Cloud Functions v2 client (`africa-south1`) for server-authoritative
/// checkout, start-lock verification, and completion settlement.
class CloudFunctionsService {
  CloudFunctionsService({
    this.functions,
    this.callableTransport,
    this.allowEmulatorUrls = false,
  });

  static const String region = 'africa-south1';

  final FirebaseFunctions? functions;
  final CloudCallableTransport? callableTransport;
  final bool allowEmulatorUrls;

  bool get isAvailable =>
      callableTransport != null || Firebase.apps.isNotEmpty;

  Future<Map<String, dynamic>> call(
    String functionName,
    Map<String, dynamic> payload,
  ) async {
    final cleanName = InputSanitiser.sanitiseText(functionName, maxLength: 64);
    if (cleanName.isEmpty) {
      throw ArgumentError('Cloud Function name is required.');
    }

    final transport = callableTransport;
    if (transport != null) {
      return transport(cleanName, payload);
    }

    if (Firebase.apps.isEmpty) {
      throw StateError('Firebase is not initialised for Cloud Functions call.');
    }

    final resolvedFunctions =
        functions ?? FirebaseFunctions.instanceFor(region: region);
    final callable = resolvedFunctions.httpsCallable(cleanName);
    final result = await callable.call<dynamic>(payload);
    final rawData = result.data;
    if (rawData is Map) {
      return rawData.map(
        (key, value) => MapEntry(key.toString(), value),
      );
    }
    return <String, dynamic>{};
  }

  Future<Map<String, dynamic>> createCheckoutSession(
    Map<String, dynamic> payload,
  ) {
    return call('createCheckoutSession', payload);
  }

  Future<AppointmentStartOutcome> verifyAppointmentStartLock({
    required String bookingId,
    required String enteredPin,
    required bool biometricVerified,
  }) async {
    final cleanBookingId =
        InputSanitiser.sanitiseText(bookingId, maxLength: 128);
    final cleanPin = enteredPin.trim();

    final data = await call(
      'verifyAppointmentStartLock',
      <String, dynamic>{
        'bookingId': cleanBookingId,
        'enteredPin': cleanPin,
        'biometricVerified': biometricVerified,
      },
    );

    final lockedUntilRaw = data['lockedUntilIso']?.toString();
    final lockedUntilUtc = (lockedUntilRaw != null && lockedUntilRaw.isNotEmpty)
        ? DateTime.tryParse(lockedUntilRaw)?.toUtc()
        : null;

    return AppointmentStartOutcome(
      success: data['success'] == true,
      bookingStatus: (data['bookingStatus'] ?? 'confirmed').toString(),
      message: (data['message'] ?? '').toString(),
      remainingAttempts: (data['remainingAttempts'] as num?)?.toInt() ?? 0,
      isLocked: data['isLocked'] == true,
      lockedUntilUtc: lockedUntilUtc,
      supportAlertTriggered: data['supportAlertTriggered'] == true,
    );
  }

  Future<AppointmentCompletionOutcome> completeAppointmentAndSettle({
    required String bookingId,
    required String liveCompletionPhotoUrl,
    String photoSource = 'camera',
  }) async {
    LiveCaptureSource.requireCamera(photoSource);
    final cleanBookingId =
        InputSanitiser.sanitiseText(bookingId, maxLength: 128);
    final cleanUrl =
        InputSanitiser.sanitiseText(liveCompletionPhotoUrl, maxLength: 500);
    if (cleanUrl.isEmpty ||
        !AbeEnvironmentConfig.isAllowedStorageUrl(
          cleanUrl,
          allowEmulatorUrls: allowEmulatorUrls,
        )) {
      throw ArgumentError(
        'A verified HTTPS liveCompletionPhotoUrl is required.',
      );
    }

    final data = await call(
      'completeAppointmentAndSettle',
      <String, dynamic>{
        'bookingId': cleanBookingId,
        'liveCompletionPhotoUrl': cleanUrl,
        'photoSource': 'camera',
      },
    );

    final completed = data['completed'] == true;
    final resolvedUrl =
        (data['liveCompletionPhotoUrl'] ?? cleanUrl).toString();
    return AppointmentCompletionOutcome(
      completed: completed,
      queuedOffline: false,
      bookingStatus:
          (data['bookingStatus'] ?? (completed ? 'completed' : 'in_progress'))
              .toString(),
      payoutMovedToPendingLedger: completed,
      completionPhotoUrl: resolvedUrl,
      message: (data['message'] ??
              (completed
                  ? 'Live completion photo verified. Appointment completed and earnings moved to pending payout ledger.'
                  : 'Could not verify completion status.'))
          .toString(),
    );
  }
}
