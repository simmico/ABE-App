import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:cloud_functions/cloud_functions.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;

import '../config/app_environment.dart';

import '../../features/admin/domain/services/admin_command_service.dart';
import '../../features/auth/domain/models/tech_profile.dart';
import '../../features/booking/domain/models/booking_venue_models.dart';
import '../../features/booking/presentation/screens/client_bookings_screen.dart';
import '../../features/calendar/domain/models/calendar_models.dart';
import '../../features/disputes/domain/models/dispute_and_audit_models.dart';
import '../../features/portfolio/domain/models/visual_contract_item.dart';
import '../../features/venue/domain/models/commercial_venue.dart';
import '../../features/wallet/domain/models/wallet_ledger_models.dart';
import '../../firebase_options.dart';
import '../utils/input_sanitiser.dart';

/// Result returned from Firebase Auth sign-in or registration.
class FirebaseAuthResult {
  const FirebaseAuthResult({
    required this.success,
    this.uid,
    this.displayName,
    this.email,
    this.errorMessage,
    this.isNewUser = false,
  });

  final bool success;
  final String? uid;
  final String? displayName;
  final String? email;
  final String? errorMessage;
  final bool isNewUser;
}

/// Result returned when permanently deleting the signed-in account.
class FirebaseDeleteAccountResult {
  const FirebaseDeleteAccountResult({
    required this.success,
    this.requiresRecentLogin = false,
    this.errorMessage,
  });

  final bool success;
  final bool requiresRecentLogin;
  final String? errorMessage;
}

/// Result returned from a Firestore write operation.
class FirebaseWriteResult {
  const FirebaseWriteResult({
    required this.success,
    this.errorMessage,
  });

  final bool success;
  final String? errorMessage;
}

/// Lean Firebase Auth + Cloud Firestore service for ABE (`abe-beauty-sa-6cc5a`).
///
/// Safely falls back when Firebase is not initialised (such as inside offline
/// `flutter test` runs) so local unit/widget tests remain deterministic.
class FirebaseBackendService {
  FirebaseBackendService._();

  static final FirebaseBackendService instance = FirebaseBackendService._();

  bool _initialised = false;
  bool _emulatorsConnected = false;

  bool get isReady => _initialised && Firebase.apps.isNotEmpty;
  bool get emulatorsConnected => _emulatorsConnected;

  FirebaseAuth? get _auth => isReady ? FirebaseAuth.instance : null;
  FirebaseFirestore? get _db => isReady ? FirebaseFirestore.instance : null;

  User? get currentUser => _auth?.currentUser;

  /// Emits Firebase Auth session changes (empty when running offline tests).
  Stream<User?> get authStateChanges =>
      _auth?.authStateChanges() ?? const Stream<User?>.empty();

  /// Initialises Firebase for Web/Android/iOS. Safe to call multiple times.
  Future<bool> initialise({AbeEnvironmentConfig? environment}) async {
    if (!(_initialised && Firebase.apps.isNotEmpty)) {
      try {
        await Firebase.initializeApp(
          options: DefaultFirebaseOptions.currentPlatform,
        );
        _initialised = true;
      } catch (_) {
        _initialised = false;
        return false;
      }
    }
    if (environment != null && environment.useFirebaseEmulators) {
      await _connectEmulators(environment);
    }
    if (kIsWeb && isReady) {
      try {
        await FirebaseAuth.instance
            .authStateChanges()
            .first
            .timeout(const Duration(seconds: 2));
      } catch (_) {
        // Proceed cleanly if web persistence restore times out.
      }
    }
    return true;
  }

  Future<void> _connectEmulators(AbeEnvironmentConfig environment) async {
    if (_emulatorsConnected || !isReady || !environment.useFirebaseEmulators) {
      return;
    }
    final host = environment.emulatorHost;
    await FirebaseAuth.instance.useAuthEmulator(
      host,
      AbeEnvironmentConfig.authEmulatorPort,
    );
    FirebaseFirestore.instance.useFirestoreEmulator(
      host,
      AbeEnvironmentConfig.firestoreEmulatorPort,
    );
    await FirebaseStorage.instance.useStorageEmulator(
      host,
      AbeEnvironmentConfig.storageEmulatorPort,
    );
    FirebaseFunctions.instanceFor(region: 'africa-south1').useFunctionsEmulator(
      host,
      AbeEnvironmentConfig.functionsEmulatorPort,
    );
    _emulatorsConnected = true;
  }

  /// Signs in an existing user with Email + Password.
  Future<FirebaseAuthResult> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final auth = _auth;
    if (auth == null) {
      return FirebaseAuthResult(
        success: true,
        uid: 'demo_local_user',
        email: email.trim(),
      );
    }
    try {
      final cred = await auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      return FirebaseAuthResult(
        success: true,
        uid: user?.uid,
        displayName: user?.displayName,
        email: user?.email ?? email.trim(),
      );
    } on FirebaseAuthException catch (e) {
      return FirebaseAuthResult(
        success: false,
        errorMessage: _friendlyAuthError(e.code),
      );
    } catch (_) {
      return const FirebaseAuthResult(
        success: false,
        errorMessage: 'Could not sign in right now. Please try again.',
      );
    }
  }

  /// Creates a new Email + Password account and saves the user profile in Firestore.
  Future<FirebaseAuthResult> registerWithEmail({
    required String fullName,
    required String email,
    required String password,
    required String roleCode,
    String city = 'CPT',
  }) async {
    final auth = _auth;
    if (auth == null) {
      return FirebaseAuthResult(
        success: true,
        uid: 'demo_local_user',
        displayName: fullName.trim(),
        email: email.trim(),
      );
    }
    try {
      final cred = await auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final user = cred.user;
      if (user != null) {
        await user.updateDisplayName(fullName.trim());
        await createUserProfile(
          uid: user.uid,
          fullName: fullName.trim(),
          email: email.trim(),
          roleCode: roleCode,
          city: city,
        );
      }
      return FirebaseAuthResult(
        success: true,
        uid: user?.uid,
        displayName: fullName.trim(),
        email: email.trim(),
      );
    } on FirebaseAuthException catch (e) {
      return FirebaseAuthResult(
        success: false,
        errorMessage: _friendlyAuthError(e.code),
      );
    } catch (_) {
      return const FirebaseAuthResult(
        success: false,
        errorMessage: 'Could not create account right now. Please try again.',
      );
    }
  }

  /// Signs in or registers via Google OAuth (`GoogleAuthProvider`).
  Future<FirebaseAuthResult> signInWithGoogle({
    required String roleCode,
    String city = 'CPT',
    @visibleForTesting
    Future<FirebaseAuthResult> Function(AuthProvider provider)?
        providerExecutorOverride,
  }) async {
    final provider = GoogleAuthProvider()
      ..addScope('email')
      ..addScope('profile');
    return _signInWithOAuthProvider(
      provider: provider,
      roleCode: roleCode,
      city: city,
      providerLabel: 'Google',
      providerExecutorOverride: providerExecutorOverride,
    );
  }

  /// Signs in or registers via Apple OAuth (`AppleAuthProvider`), guarded by [enabled].
  Future<FirebaseAuthResult> signInWithApple({
    required String roleCode,
    String city = 'CPT',
    bool enabled = const bool.fromEnvironment(
      'ENABLE_APPLE_SSO',
      defaultValue: false,
    ),
    @visibleForTesting
    Future<FirebaseAuthResult> Function(AuthProvider provider)?
        providerExecutorOverride,
  }) async {
    if (!enabled) {
      return const FirebaseAuthResult(
        success: false,
        errorMessage: 'Sign in with Apple is not enabled yet.',
      );
    }
    final provider = AppleAuthProvider()
      ..addScope('email')
      ..addScope('name');
    return _signInWithOAuthProvider(
      provider: provider,
      roleCode: roleCode,
      city: city,
      providerLabel: 'Apple',
      providerExecutorOverride: providerExecutorOverride,
    );
  }

  Future<FirebaseAuthResult> _signInWithOAuthProvider({
    required AuthProvider provider,
    required String roleCode,
    required String city,
    required String providerLabel,
    Future<FirebaseAuthResult> Function(AuthProvider provider)?
        providerExecutorOverride,
  }) async {
    try {
      if (providerExecutorOverride != null) {
        return await providerExecutorOverride(provider);
      }
      final auth = _auth;
      if (auth == null) {
        return const FirebaseAuthResult(
          success: true,
          uid: 'demo_local_user',
          displayName: 'Glossit Member',
          email: 'member@glossit.co.za',
          isNewUser: false,
        );
      }
      final cred = kIsWeb
          ? await auth.signInWithPopup(provider)
          : await auth.signInWithProvider(provider);
      final user = cred.user;
      if (user == null) {
        return FirebaseAuthResult(
          success: false,
          errorMessage:
              'Could not complete $providerLabel sign-in. Please try again.',
        );
      }
      final cleanName = InputSanitiser.sanitiseText(
        user.displayName ?? '',
        maxLength: 120,
      );
      final resolvedName = cleanName.isEmpty ? 'Glossit Member' : cleanName;
      final cleanEmail = InputSanitiser.sanitiseText(
        user.email ?? '',
        maxLength: 160,
      );

      var isNewUser = cred.additionalUserInfo?.isNewUser ?? false;
      if (!isNewUser) {
        final db = _db;
        if (db != null) {
          try {
            final snap = await db.collection('users').doc(user.uid).get();
            if (!snap.exists) {
              isNewUser = true;
            }
          } catch (_) {
            // Proceed with sign-in if profile existence check fails transiently.
          }
        }
      }

      if (isNewUser) {
        await createUserProfile(
          uid: user.uid,
          fullName: resolvedName,
          email: cleanEmail,
          roleCode: roleCode,
          city: city,
        );
      }

      return FirebaseAuthResult(
        success: true,
        uid: user.uid,
        displayName: resolvedName,
        email: cleanEmail.isEmpty ? null : cleanEmail,
        isNewUser: isNewUser,
      );
    } on FirebaseAuthException catch (e) {
      return FirebaseAuthResult(
        success: false,
        errorMessage: _friendlyAuthError(e.code),
      );
    } catch (_) {
      return FirebaseAuthResult(
        success: false,
        errorMessage:
            'Could not sign in with $providerLabel right now. Please try again.',
      );
    }
  }

  /// Sends a Firebase password reset email (R0 cost).
  Future<String?> sendPasswordResetEmail(String email) async {
    final auth = _auth;
    if (auth == null) return null;
    try {
      await auth.sendPasswordResetEmail(email: email.trim());
      return null;
    } on FirebaseAuthException catch (e) {
      return _friendlyAuthError(e.code);
    } catch (_) {
      return 'Could not send password reset email right now.';
    }
  }

  /// Signs out the current Firebase Auth user.
  Future<void> signOut() async {
    await _auth?.signOut();
  }

  /// Permanently deletes the signed-in user's `users/{uid}` document and
  /// Firebase Auth account (with optional email/password re-authentication).
  Future<FirebaseDeleteAccountResult> deleteCurrentAccount({
    String? passwordForReauth,
  }) async {
    final auth = _auth;
    final user = auth?.currentUser;
    if (auth == null || user == null) {
      return const FirebaseDeleteAccountResult(success: true);
    }

    try {
      final cleanPassword = passwordForReauth?.trim();
      final email = user.email?.trim();
      if (cleanPassword != null &&
          cleanPassword.isNotEmpty &&
          email != null &&
          email.isNotEmpty) {
        await user.reauthenticateWithCredential(
          EmailAuthProvider.credential(
            email: email,
            password: cleanPassword,
          ),
        );
      }

      // Delete the Firestore profile doc while still authenticated (isOwner).
      final db = _db;
      if (db != null) {
        try {
          await db.collection('users').doc(user.uid).delete();
        } catch (_) {
          // Proceed with Auth deletion even if profile doc did not exist.
        }
      }

      await user.delete();
      return const FirebaseDeleteAccountResult(success: true);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'requires-recent-login') {
        return const FirebaseDeleteAccountResult(
          success: false,
          requiresRecentLogin: true,
          errorMessage: 'Please enter your password to confirm account deletion.',
        );
      }
      return FirebaseDeleteAccountResult(
        success: false,
        errorMessage: _friendlyAuthError(e.code),
      );
    } catch (_) {
      return const FirebaseDeleteAccountResult(
        success: false,
        errorMessage: 'Could not delete your account right now. Please try again.',
      );
    }
  }

  /// Reads `users/{uid}` from Cloud Firestore, or returns `null` if unavailable.
  Future<Map<String, dynamic>?> loadUserProfile(String uid) async {
    final db = _db;
    if (db == null) return null;
    try {
      final snap = await db.collection('users').doc(uid).get();
      return snap.data();
    } catch (_) {
      return null;
    }
  }

  /// Builds the initial `users/{uid}` registration payload matching `firestore.rules`.
  static Map<String, dynamic> buildCreateUserProfilePayload({
    required String uid,
    required String fullName,
    required String email,
    required String roleCode,
    required String city,
    String? phone,
    String? bio,
  }) {
    final cleanUid = InputSanitiser.sanitiseText(uid, maxLength: 128);
    final cleanName = InputSanitiser.sanitiseText(fullName, maxLength: 120);
    final cleanEmail = InputSanitiser.sanitiseText(email, maxLength: 160);
    final cleanPhone = phone != null
        ? InputSanitiser.sanitiseText(phone, maxLength: 32)
        : null;
    final cleanBio = bio != null
        ? InputSanitiser.sanitiseText(bio, maxLength: 500)
        : null;
    final normalizedGroup = switch (roleCode.trim()) {
      'tech' => 'tech',
      'salonPartner' || 'salon_partner' => 'salon_partner',
      _ => 'client',
    };
    return <String, dynamic>{
      'id': cleanUid,
      'name': cleanName,
      'email': cleanEmail,
      'uacGroupId': normalizedGroup,
      'city': city.trim().toUpperCase() == 'JHB' ? 'JHB' : 'CPT',
      'permissions': const <String>[],
      'isActive': true,
      'walletBalanceZar': 0,
      if (cleanPhone != null && cleanPhone.isNotEmpty) 'phone': cleanPhone,
      if (cleanBio != null && cleanBio.isNotEmpty) 'bio': cleanBio,
    };
  }

  /// Builds an owner-mutable update map for `users/{uid}` without touching
  /// `uacGroupId`, `permissions`, `isActive`, `walletBalanceZar`, or strike fields.
  static Map<String, dynamic> buildUpdateUserProfilePayload({
    String? fullName,
    String? email,
    String? city,
    String? phone,
    String? bio,
  }) {
    final payload = <String, dynamic>{};
    if (fullName != null) {
      final cleanName = InputSanitiser.sanitiseText(fullName, maxLength: 120);
      if (cleanName.isNotEmpty) payload['name'] = cleanName;
    }
    if (email != null) {
      final cleanEmail = InputSanitiser.sanitiseText(email, maxLength: 160);
      if (cleanEmail.isNotEmpty) payload['email'] = cleanEmail;
    }
    if (city != null) {
      payload['city'] = city.trim().toUpperCase() == 'JHB' ? 'JHB' : 'CPT';
    }
    if (phone != null) {
      payload['phone'] = InputSanitiser.sanitiseText(phone, maxLength: 32);
    }
    if (bio != null) {
      payload['bio'] = InputSanitiser.sanitiseText(bio, maxLength: 500);
    }
    return payload;
  }

  /// Creates the initial `users/{uid}` document during registration/onboarding.
  Future<FirebaseWriteResult> createUserProfile({
    required String uid,
    required String fullName,
    required String email,
    required String roleCode,
    required String city,
    String? phone,
    String? bio,
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'User ID cannot be empty.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    final payload = buildCreateUserProfilePayload(
      uid: cleanUid,
      fullName: fullName,
      email: email,
      roleCode: roleCode,
      city: city,
      phone: phone,
      bio: bio,
    );
    return runFirestoreWrite(
      () => db.collection('users').doc(cleanUid).set(payload),
      fallbackErrorMessage: 'Could not create user profile in Firestore.',
    );
  }

  /// Updates owner-mutable profile fields (`name`, `email`, `city`, `phone`, `bio`)
  /// on an existing `users/{uid}` document.
  Future<FirebaseWriteResult> updateUserProfile({
    required String uid,
    String? fullName,
    String? email,
    String? city,
    String? phone,
    String? bio,
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'User ID cannot be empty.',
      );
    }
    final payload = buildUpdateUserProfilePayload(
      fullName: fullName,
      email: email,
      city: city,
      phone: phone,
      bio: bio,
    );
    if (payload.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'No profile fields provided to update.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db.collection('users').doc(cleanUid).update(payload),
      fallbackErrorMessage: 'Could not update user profile in Firestore.',
    );
  }

  /// Backwards-compatible wrapper that creates `users/{uid}` when absent or
  /// updates only mutable fields when it already exists.
  Future<FirebaseWriteResult> saveUserProfile({
    required String uid,
    required String fullName,
    required String email,
    required String roleCode,
    required String city,
    String? phone,
    String? bio,
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'User ID cannot be empty.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    final bool exists;
    try {
      final snap = await db.collection('users').doc(cleanUid).get();
      exists = snap.exists;
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not save user profile to Firestore.',
      );
    }
    if (!exists) {
      return createUserProfile(
        uid: cleanUid,
        fullName: fullName,
        email: email,
        roleCode: roleCode,
        city: city,
        phone: phone,
        bio: bio,
      );
    }
    return updateUserProfile(
      uid: cleanUid,
      fullName: fullName,
      email: email,
      city: city,
      phone: phone,
      bio: bio,
    );
  }

  /// Builds the `firestore.rules`-compliant update map for FCM token sync.
  static Map<String, dynamic> buildFcmTokenUpdatePayload({
    required String fcmToken,
    bool? bookingRemindersEnabled,
  }) {
    final cleanToken = fcmToken.trim();
    return <String, dynamic>{
      'fcmToken': cleanToken.length > 512
          ? cleanToken.substring(0, 512)
          : cleanToken,
      'bookingRemindersEnabled': ?bookingRemindersEnabled,
    };
  }

  /// Updates `fcmToken` and `bookingRemindersEnabled` on `users/{uid}`.
  Future<FirebaseWriteResult> saveFcmToken({
    required String uid,
    required String fcmToken,
    bool? bookingRemindersEnabled,
  }) async {
    final cleanUid = uid.trim();
    if (cleanUid.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'User ID cannot be empty.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db.collection('users').doc(cleanUid).update(
            buildFcmTokenUpdatePayload(
              fcmToken: fcmToken,
              bookingRemindersEnabled: bookingRemindersEnabled,
            ),
          ),
      fallbackErrorMessage: 'Could not update notification token in Firestore.',
    );
  }

  /// Persists a published nail look to `visual_contract_items/{id}` in Cloud Firestore.
  Future<FirebaseWriteResult> savePublishedLook(VisualContractItem look) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db.collection('visual_contract_items').doc(look.id).set(
            look.toJson(),
            SetOptions(merge: true),
          ),
      fallbackErrorMessage: 'Could not save nail look to Firestore.',
    );
  }

  /// Builds a `firestore.rules`-compliant update map for tech-mutable fields on
  /// `visual_contract_items/{id}` (omits immutable fields such as `id`, `techId`,
  /// `techTierBadge`, `moderationStatus`, `moderationReason`, `seededBy`, `createdAtIso`).
  static Map<String, dynamic> buildUpdatePublishedLookPayload(
    VisualContractItem look,
  ) {
    return <String, dynamic>{
      'title': look.title,
      'photoUrl': look.photoUrl,
      'basePriceZar': look.basePriceZar,
      'baseDurationMinutes': look.baseDurationMinutes,
      'venueId': look.venueId,
      'venueName': look.venueName,
      'venueType': look.venueType.code,
      'city': look.city,
      'styleCategory': look.styleCategory,
      'allowedModifiers': look.allowedModifiers.map((m) => m.toJson()).toList(),
    };
  }

  /// Updates an existing published nail look in `visual_contract_items/{id}`
  /// without mutating protected tier or moderation fields.
  Future<FirebaseWriteResult> updatePublishedLook(
    VisualContractItem look,
  ) async {
    final cleanId = look.id.trim();
    if (cleanId.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Look ID cannot be empty.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db
          .collection('visual_contract_items')
          .doc(cleanId)
          .update(buildUpdatePublishedLookPayload(look)),
      fallbackErrorMessage: 'Could not update nail look in Firestore.',
    );
  }

  /// Deletes a published nail look from `visual_contract_items/{lookId}`.
  Future<FirebaseWriteResult> deletePublishedLook(String lookId) async {
    final cleanId = lookId.trim();
    if (cleanId.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Look ID cannot be empty.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db.collection('visual_contract_items').doc(cleanId).delete(),
      fallbackErrorMessage: 'Could not delete nail look from Firestore.',
    );
  }

  /// Loads published nail looks from `visual_contract_items` in Cloud Firestore.
  Future<List<VisualContractItem>> loadPublishedLooks() async {
    final db = _db;
    if (db == null) return const <VisualContractItem>[];
    try {
      final snap = await db.collection('visual_contract_items').get();
      final results = <VisualContractItem>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] = (data['id'] as String?)?.trim().isNotEmpty == true
              ? data['id']
              : doc.id;
          results.add(VisualContractItem.fromJson(data));
        } catch (_) {
          // Skip malformed documents without failing the entire feed.
        }
      }
      return results;
    } catch (_) {
      return const <VisualContractItem>[];
    }
  }

  /// Loads verified commercial studios and partner salons from `commercial_venues`.
  Future<List<CommercialVenue>> loadVerifiedVenues() async {
    final db = _db;
    if (db == null) return const <CommercialVenue>[];
    try {
      final snap = await db
          .collection('commercial_venues')
          .where('isVerified', isEqualTo: true)
          .get();
      final results = <CommercialVenue>[];
      for (final doc in snap.docs) {
        try {
          final data = normaliseCommercialVenueData(
            doc.data(),
            docId: doc.id,
          );
          results.add(CommercialVenue.fromJson(data));
        } catch (_) {
          // Skip malformed venue documents.
        }
      }
      return results;
    } catch (_) {
      return const <CommercialVenue>[];
    }
  }

  /// Loads bookings where [uid] is either the client or the nail artist.
  Future<List<ActiveBookingSummary>> loadUserBookings({
    required String uid,
    List<VisualContractItem> knownLooks = const <VisualContractItem>[],
    List<CommercialVenue> knownVenues = const <CommercialVenue>[],
    String defaultClientName = 'Client',
  }) async {
    final db = _db;
    if (db == null || uid.trim().isEmpty) return const <ActiveBookingSummary>[];
    try {
      final snaps = await Future.wait(<Future<QuerySnapshot<Map<String, dynamic>>>>[
        db.collection('bookings').where('clientId', isEqualTo: uid).get(),
        db.collection('bookings').where('techId', isEqualTo: uid).get(),
      ]);
      final seen = <String, Map<String, dynamic>>{};
      for (final snap in snaps) {
        for (final doc in snap.docs) {
          seen[doc.id] = doc.data();
        }
      }
      final entries = seen.entries.toList()
        ..sort((a, b) {
          final aIso = (a.value['scheduledAtIso'] ?? '').toString();
          final bIso = (b.value['scheduledAtIso'] ?? '').toString();
          return bIso.compareTo(aIso);
        });

      final results = <ActiveBookingSummary>[];
      for (final entry in entries) {
        final mapped = bookingFromFirestoreDoc(
          docId: entry.key,
          data: entry.value,
          knownLooks: knownLooks,
          knownVenues: knownVenues,
          defaultClientName: defaultClientName,
        );
        if (mapped != null) results.add(mapped);
      }
      return results;
    } catch (_) {
      return const <ActiveBookingSummary>[];
    }
  }

  /// Builds a strict `firestore.rules`-compliant booking payload for `bookings/{id}`.
  static Map<String, dynamic> buildBookingFirestorePayload(
    ValidatedBookingPayload payload, {
    String? venueName,
    String? venueAddress,
  }) {
    final map = payload.toJson();
    final cleanVenueName = venueName?.trim();
    final cleanVenueAddress = venueAddress?.trim();
    if (cleanVenueName != null && cleanVenueName.isNotEmpty) {
      map['venueName'] = cleanVenueName;
    }
    if (cleanVenueAddress != null && cleanVenueAddress.isNotEmpty) {
      map['venueAddress'] = cleanVenueAddress;
    }
    return map;
  }

  /// Maps a Firestore `bookings/{docId}` document to an [ActiveBookingSummary].
  static ActiveBookingSummary? bookingFromFirestoreDoc({
    required String docId,
    required Map<String, dynamic> data,
    List<VisualContractItem> knownLooks = const <VisualContractItem>[],
    List<CommercialVenue> knownVenues = const <CommercialVenue>[],
    String defaultClientName = 'Client',
  }) {
    final bookingId = ((data['id'] ?? docId).toString()).trim();
    final techId = (data['techId'] ?? '').toString().trim();
    final city = (data['city'] ?? 'CPT').toString().trim();
    final totalPriceZar = (data['totalPriceZar'] as num?)?.toInt() ?? 0;
    final durationMinutes =
        (data['totalDurationMinutes'] as num?)?.toInt() ?? 60;
    if (bookingId.isEmpty || techId.isEmpty || totalPriceZar <= 0) {
      return null;
    }

    final lookId = (data['visualContractItemId'] ?? '').toString().trim();
    VisualContractItem? matchedLook;
    for (final item in knownLooks) {
      if (item.id == lookId) {
        matchedLook = item;
        break;
      }
    }

    final venueId = (data['venueId'] ?? '').toString().trim();
    CommercialVenue? matchedVenue;
    for (final venue in knownVenues) {
      if (venue.id == venueId) {
        matchedVenue = venue;
        break;
      }
    }

    final rawStatus = (data['status'] ?? 'confirmed').toString().trim();
    final stage = switch (rawStatus) {
      'in_progress' => BookingLifecycleStage.inProgress,
      'completed' || 'disputed' => BookingLifecycleStage.completed,
      'cancelled_by_client' => BookingLifecycleStage.cancelledByClient,
      'cancelled_by_tech' => BookingLifecycleStage.cancelledByTech,
      _ => BookingLifecycleStage.confirmed,
    };

    final rawVenueType = (data['venueType'] ?? '').toString().trim();
    final isPartner = rawVenueType == 'partner_salon' ||
        rawVenueType == 'partner_salon_chair';
    final scheduledIso = (data['scheduledAtIso'] ?? '').toString().trim();
    final scheduledAtUtc = scheduledIso.isNotEmpty
        ? DateTime.tryParse(scheduledIso)?.toUtc()
        : null;
    final scheduledLabel = _formatScheduledIso(scheduledIso);

    final chairFeeCents = (data['chairFeeCents'] as num?)?.round();
    final chairFeeZar = chairFeeCents != null
        ? (chairFeeCents / 100).round()
        : (matchedVenue?.emptyChairFeeZar ?? 0);
    final rawVenueAddress = (data['venueAddress'] as String?)?.trim();
    final resolvedVenueAddress =
        (rawVenueAddress != null && rawVenueAddress.isNotEmpty)
            ? rawVenueAddress
            : matchedVenue?.address;
    final resolvedVenueId =
        venueId.isNotEmpty ? venueId : matchedVenue?.id;

    return ActiveBookingSummary(
      bookingId: bookingId,
      lookTitle: matchedLook?.title ?? 'Booked Nail Set',
      techId: techId,
      techName: matchedLook?.techDisplayName ?? 'Verified Nail Artist',
      clientName: defaultClientName,
      venueName: (data['venueName'] as String?)?.trim().isNotEmpty == true
          ? (data['venueName'] as String).trim()
          : (matchedVenue?.name ?? matchedLook?.venueName ?? 'Verified Studio'),
      city: city == 'JHB' ? 'JHB' : 'CPT',
      totalPriceZar: totalPriceZar,
      durationMinutes: durationMinutes,
      clientStartPin: '••••',
      scheduledLabel: scheduledLabel,
      stage: stage,
      statusNote: rawStatus == 'disputed'
          ? 'Dispute submitted for review.'
          : null,
      isPartnerChair: isPartner,
      chairFeeZar: chairFeeZar,
      scheduledAtUtc: scheduledAtUtc,
      venueId: resolvedVenueId,
      venueAddress: resolvedVenueAddress,
    );
  }

  static String _formatScheduledIso(String iso) {
    if (iso.isEmpty) return 'Upcoming Studio Slot';
    final parsed = DateTime.tryParse(iso)?.toLocal();
    if (parsed == null) return iso;
    final hh = parsed.hour.toString().padLeft(2, '0');
    final mm = parsed.minute.toString().padLeft(2, '0');
    final dd = parsed.day.toString().padLeft(2, '0');
    final mo = parsed.month.toString().padLeft(2, '0');
    return '${parsed.year}-$mo-$dd • $hh:$mm';
  }

  /// Persists a `firestore.rules`-compliant booking record to `bookings/{id}`.
  Future<FirebaseWriteResult> saveBookingPayload(
    ValidatedBookingPayload payload, {
    String? venueName,
    String? venueAddress,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db.collection('bookings').doc(payload.id).set(
            buildBookingFirestorePayload(
              payload,
              venueName: venueName,
              venueAddress: venueAddress,
            ),
          ),
      fallbackErrorMessage: 'Could not save booking to Firestore.',
    );
  }

  /// Updates an existing booking's lifecycle status (for example, cancellation).
  Future<FirebaseWriteResult> updateBookingStatus({
    required String bookingId,
    required String status,
  }) async {
    final cleanId = bookingId.trim();
    if (cleanId.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Booking ID cannot be empty.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db
          .collection('bookings')
          .doc(cleanId)
          .update(<String, dynamic>{'status': status.trim()}),
      fallbackErrorMessage: 'Could not update booking status in Firestore.',
    );
  }

  /// Normalises date-keyed blocked windows for `tech_profiles/{userId}`.
  static Map<String, dynamic> serialiseBlockedWindowsByDate(
    Map<String, List<TimeRange>> blockedWindowsByDate,
  ) {
    final result = <String, dynamic>{};
    for (final entry in blockedWindowsByDate.entries.take(60)) {
      final cleanKey = entry.key.trim();
      if (!RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(cleanKey)) continue;
      if (entry.value.isEmpty) continue;
      result[cleanKey] =
          entry.value.take(8).map((r) => r.toJson()).toList();
    }
    return result;
  }

  /// Builds a `firestore.rules`-compliant create payload for a newly onboarded
  /// artist in `tech_profiles/{userId}` with all 10 required fields.
  static Map<String, dynamic> buildCreateTechProfilePayload({
    required String userId,
    required String displayName,
    required String verifiedStudioId,
    required String city,
    List<String>? preferredVenueIds,
    List<TechExtraOption>? defaultExtras,
    String bio = '',
    Map<String, List<TimeRange>>? blockedWindowsByDate,
  }) {
    final cleanUid = InputSanitiser.sanitiseText(userId, maxLength: 128);
    final cleanName = InputSanitiser.sanitiseText(displayName, maxLength: 120);
    final cleanStudioId =
        InputSanitiser.sanitiseText(verifiedStudioId, maxLength: 128);
    final cleanCity = city.trim().toUpperCase() == 'JHB' ? 'JHB' : 'CPT';
    final cleanBio = InputSanitiser.sanitiseText(bio, maxLength: 500);
    final cleanPreferred = (preferredVenueIds ?? <String>[cleanStudioId])
        .map((v) => InputSanitiser.sanitiseText(v, maxLength: 128))
        .where((v) => v.isNotEmpty)
        .take(TechProfile.maxPreferredVenues)
        .toList();

    return <String, dynamic>{
      'userId': cleanUid,
      'displayName': cleanName.isNotEmpty ? cleanName : 'Glossit Artist',
      'tierBadge': 'rising',
      'verifiedStudioId': cleanStudioId,
      'city': cleanCity,
      'bio': cleanBio,
      'pendingStoreCreditZar': 0,
      'rating': 5.0,
      'completedBookingsCount': 0,
      'isApproved': false,
      if (cleanPreferred.isNotEmpty) 'preferredVenueIds': cleanPreferred,
      if (defaultExtras != null && defaultExtras.isNotEmpty)
        'defaultExtras':
            defaultExtras.take(15).map((e) => e.toJson()).toList(),
      if (blockedWindowsByDate != null)
        'blockedWindowsByDate':
            serialiseBlockedWindowsByDate(blockedWindowsByDate),
    };
  }

  /// Builds a `firestore.rules`-compliant update map for artist settings on
  /// `tech_profiles/{userId}` (`displayName`, `preferredVenueIds`,
  /// `defaultExtras`, `bio`, `blockedWindowsByDate`).
  static Map<String, dynamic> buildTechProfileSettingsPayload({
    String? displayName,
    List<String>? preferredVenueIds,
    List<TechExtraOption>? defaultExtras,
    String? bio,
    Map<String, List<TimeRange>>? blockedWindowsByDate,
  }) {
    final payload = <String, dynamic>{};
    if (displayName != null) {
      final cleanName =
          InputSanitiser.sanitiseText(displayName, maxLength: 120);
      if (cleanName.isNotEmpty) payload['displayName'] = cleanName;
    }
    if (preferredVenueIds != null) {
      final cleanVenues = preferredVenueIds
          .map((v) => InputSanitiser.sanitiseText(v, maxLength: 128))
          .where((v) => v.isNotEmpty)
          .take(TechProfile.maxPreferredVenues)
          .toList();
      payload['preferredVenueIds'] = cleanVenues;
    }
    if (defaultExtras != null) {
      payload['defaultExtras'] =
          defaultExtras.take(15).map((e) => e.toJson()).toList();
    }
    if (bio != null) {
      payload['bio'] = InputSanitiser.sanitiseText(bio, maxLength: 500);
    }
    if (blockedWindowsByDate != null) {
      payload['blockedWindowsByDate'] =
          serialiseBlockedWindowsByDate(blockedWindowsByDate);
    }
    return payload;
  }

  /// Safely creates `tech_profiles/{userId}` with all 10 required
  /// `firestore.rules` fields when absent, or updates owner-mutable fields
  /// when the document already exists.
  Future<FirebaseWriteResult> upsertTechOnboardingProfile({
    required String userId,
    required String displayName,
    required String verifiedStudioId,
    required String city,
    List<String>? preferredVenueIds,
    List<TechExtraOption>? defaultExtras,
    String bio = '',
    Map<String, List<TimeRange>>? blockedWindowsByDate,
  }) async {
    final cleanUid = userId.trim();
    final cleanStudio = verifiedStudioId.trim();
    if (cleanUid.isEmpty || cleanStudio.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Artist ID and verified studio are required.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);

    return runFirestoreWrite(
      () async {
        final docRef = db.collection('tech_profiles').doc(cleanUid);
        final snap = await docRef.get();
        if (!snap.exists) {
          await docRef.set(
            buildCreateTechProfilePayload(
              userId: cleanUid,
              displayName: displayName,
              verifiedStudioId: cleanStudio,
              city: city,
              preferredVenueIds: preferredVenueIds,
              defaultExtras: defaultExtras,
              bio: bio,
              blockedWindowsByDate: blockedWindowsByDate,
            ),
          );
          return;
        }
        final updatePayload = buildTechProfileSettingsPayload(
          displayName: displayName,
          preferredVenueIds: preferredVenueIds ?? <String>[cleanStudio],
          defaultExtras: defaultExtras,
          bio: bio.isNotEmpty ? bio : null,
          blockedWindowsByDate: blockedWindowsByDate,
        );
        if (updatePayload.isNotEmpty) {
          await docRef.update(updatePayload);
        }
      },
      fallbackErrorMessage: 'Could not save artist onboarding profile.',
    );
  }

  /// Persists artist studio preferences, global optional extras, bio, and
  /// blocked calendar windows on `tech_profiles/{userId}` without overwriting
  /// protected tier/rating fields. Creates the profile if absent and
  /// [verifiedStudioId] (or a preferred venue) is supplied.
  Future<FirebaseWriteResult> saveTechProfileSettings({
    required String userId,
    String? displayName,
    String? verifiedStudioId,
    String? city,
    List<String>? preferredVenueIds,
    List<TechExtraOption>? defaultExtras,
    String? bio,
    Map<String, List<TimeRange>>? blockedWindowsByDate,
  }) async {
    final cleanUid = userId.trim();
    if (cleanUid.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Artist ID cannot be empty.',
      );
    }
    final payload = buildTechProfileSettingsPayload(
      displayName: displayName,
      preferredVenueIds: preferredVenueIds,
      defaultExtras: defaultExtras,
      bio: bio,
      blockedWindowsByDate: blockedWindowsByDate,
    );
    if (payload.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'No artist settings provided to update.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);

    final fallbackStudio = (verifiedStudioId ?? '').trim().isNotEmpty
        ? verifiedStudioId!.trim()
        : (preferredVenueIds != null && preferredVenueIds.isNotEmpty
            ? preferredVenueIds.first.trim()
            : '');

    return runFirestoreWrite(
      () async {
        final docRef = db.collection('tech_profiles').doc(cleanUid);
        final snap = await docRef.get();
        if (!snap.exists) {
          if (fallbackStudio.isEmpty) {
            throw FirebaseException(
              plugin: 'cloud_firestore',
              code: 'not-found',
              message: 'Artist profile does not exist yet.',
            );
          }
          await docRef.set(
            buildCreateTechProfilePayload(
              userId: cleanUid,
              displayName: displayName ?? 'Glossit Artist',
              verifiedStudioId: fallbackStudio,
              city: city ?? 'CPT',
              preferredVenueIds: preferredVenueIds,
              defaultExtras: defaultExtras,
              bio: bio ?? '',
              blockedWindowsByDate: blockedWindowsByDate,
            ),
          );
          return;
        }
        await docRef.update(payload);
      },
      fallbackErrorMessage: 'Could not save artist settings to Firestore.',
    );
  }

  /// Builds a strict `firestore.rules`-compliant payload for `tech_profiles/{userId}`.
  static Map<String, dynamic> buildTechProfileFirestorePayload(
    TechProfile profile,
  ) {
    return <String, dynamic>{
      'userId': profile.userId,
      'displayName': profile.displayName,
      'tierBadge': profile.tierBadge.code,
      'verifiedStudioId': profile.verifiedStudioId,
      'city': profile.city,
      'bio': profile.bio,
      'pendingStoreCreditZar': profile.pendingStoreCreditZar,
      'rating': profile.rating,
      'completedBookingsCount': profile.completedBookingsCount,
      'isApproved': profile.isApproved,
      if (profile.preferredVenueIds.isNotEmpty)
        'preferredVenueIds': profile.preferredVenueIds,
      if (profile.defaultExtras.isNotEmpty)
        'defaultExtras':
            profile.defaultExtras.take(15).map((e) => e.toJson()).toList(),
      'cancellationsLast90Days': profile.cancellationsLast90Days,
      if (profile.adminTierOverride != null)
        'adminTierOverride': profile.adminTierOverride!.code,
      if (profile.adminTierOverrideReason != null &&
          profile.adminTierOverrideReason!.isNotEmpty)
        'adminTierOverrideReason': profile.adminTierOverrideReason,
      'isSuspended': profile.isSuspended,
      if (profile.blockedWindowsByDate != null)
        'blockedWindowsByDate':
            serialiseBlockedWindowsByDate(profile.blockedWindowsByDate!),
    };
  }

  /// Reads `app_config/runtime_flags.useDemoSeedFallback`.
  ///
  /// Defaults to `false` against live Cloud Firestore so production never
  /// silently leaks demo seed fixtures; returns `true` only when offline (`_db == null`).
  Future<bool> loadGlobalDemoFallback() async {
    final db = _db;
    if (db == null) return true;
    try {
      final snap =
          await db.collection('app_config').doc('runtime_flags').get();
      final data = snap.data();
      if (!snap.exists || data == null) return false;
      return (data['useDemoSeedFallback'] as bool?) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Persists `app_config/runtime_flags` in Cloud Firestore.
  Future<FirebaseWriteResult> saveGlobalDemoFallback({
    required bool useDemoSeedFallback,
    String? updatedBy,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    try {
      final cleanActor = updatedBy?.trim();
      await db.collection('app_config').doc('runtime_flags').set(<String, dynamic>{
        'useDemoSeedFallback': useDemoSeedFallback,
        'updatedAtIso': DateTime.now().toUtc().toIso8601String(),
        if (cleanActor != null && cleanActor.isNotEmpty)
          'updatedBy': cleanActor,
      });
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not update Global Demo Mode in Firestore.',
      );
    }
  }

  /// Loads all nail artist profiles from `tech_profiles`.
  Future<List<TechProfile>> loadTechProfiles() async {
    final db = _db;
    if (db == null) return const <TechProfile>[];
    try {
      final snap = await db.collection('tech_profiles').get();
      final results = <TechProfile>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['userId'] =
              (data['userId'] as String?)?.trim().isNotEmpty == true
                  ? data['userId']
                  : doc.id;
          results.add(TechProfile.fromJson(data));
        } catch (_) {
          // Skip malformed tech profile documents.
        }
      }
      return results;
    } catch (_) {
      return const <TechProfile>[];
    }
  }

  /// Saves a nail artist profile to `tech_profiles/{userId}`, merging so
  /// separately persisted `defaultExtras` are preserved.
  Future<FirebaseWriteResult> saveTechProfile(TechProfile profile) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db.collection('tech_profiles').doc(profile.userId).set(
            buildTechProfileFirestorePayload(profile),
            SetOptions(merge: true),
          ),
      fallbackErrorMessage: 'Could not save artist profile to Firestore.',
    );
  }

  /// Updates `tech_profiles/{userId}.isSuspended` and optionally `users/{userId}.isActive`.
  Future<FirebaseWriteResult> updateTechSuspension({
    required String userId,
    required bool isSuspended,
    bool updateUserIsActive = false,
  }) async {
    final db = _db;
    if (db == null || userId.trim().isEmpty) {
      return const FirebaseWriteResult(success: true);
    }
    try {
      await db
          .collection('tech_profiles')
          .doc(userId)
          .update(<String, dynamic>{'isSuspended': isSuspended});
      if (updateUserIsActive) {
        try {
          await db
              .collection('users')
              .doc(userId)
              .update(<String, dynamic>{'isActive': !isSuspended});
        } catch (_) {
          // Non-fatal if user doc does not exist or caller lacks uac.manage_roles.
        }
      }
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not update artist suspension status.',
      );
    }
  }

  /// Loads artist location move requests from `location_move_requests`.
  Future<List<LocationMoveRequest>> loadLocationMoveRequests() async {
    final db = _db;
    if (db == null) return const <LocationMoveRequest>[];
    try {
      final snap = await db.collection('location_move_requests').get();
      final results = <LocationMoveRequest>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] = (data['id'] as String?)?.trim().isNotEmpty == true
              ? data['id']
              : doc.id;
          results.add(LocationMoveRequest.fromJson(data));
        } catch (_) {
          // Skip malformed move request documents.
        }
      }
      return results;
    } catch (_) {
      return const <LocationMoveRequest>[];
    }
  }

  /// Submits a pending studio/salon location move request to `location_move_requests`.
  Future<FirebaseWriteResult> submitLocationMoveRequest({
    required LocationMoveRequest request,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    try {
      final payload = request.toJson()
        ..['status'] = 'pending'
        ..remove('reviewedBy')
        ..remove('reviewedAtIso');
      await db
          .collection('location_move_requests')
          .doc(request.id)
          .set(payload);
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not submit location move request.',
      );
    }
  }

  /// Approves or declines a `location_move_requests/{requestId}` document.
  Future<FirebaseWriteResult> resolveLocationMoveRequest({
    required String requestId,
    required bool approved,
    required String reviewerId,
    String? techId,
    String? toVenueId,
    String? city,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    try {
      await db.collection('location_move_requests').doc(requestId).update(
        <String, dynamic>{
          'status': approved ? 'approved' : 'declined',
          'reviewedBy': reviewerId.trim(),
          'reviewedAtIso': DateTime.now().toUtc().toIso8601String(),
        },
      );
      if (approved &&
          techId != null &&
          techId.trim().isNotEmpty &&
          toVenueId != null &&
          toVenueId.trim().isNotEmpty) {
        try {
          await db.collection('tech_profiles').doc(techId.trim()).update(
            <String, dynamic>{
              'verifiedStudioId': toVenueId.trim(),
              if (city == 'CPT' || city == 'JHB') 'city': city,
            },
          );
        } catch (_) {
          // Non-fatal if tech profile document does not yet exist.
        }
      }
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not resolve location move request.',
      );
    }
  }

  /// Normalises Firestore `commercial_venues/{id}` maps so both legacy
  /// `emptyChairFeeZar` and `hourlyChairRateCents` parse cleanly.
  static Map<String, dynamic> normaliseCommercialVenueData(
    Map<String, dynamic> raw, {
    String? docId,
  }) {
    final data = Map<String, dynamic>.of(raw);
    if ((data['id'] as String?)?.trim().isNotEmpty != true &&
        docId != null &&
        docId.trim().isNotEmpty) {
      data['id'] = docId.trim();
    }
    final rawHourlyCents = data['hourlyChairRateCents'] as num?;
    final rawEmptyZar = data['emptyChairFeeZar'] as num?;
    if (rawHourlyCents != null) {
      data['hourlyChairRateCents'] = rawHourlyCents.round();
      data['emptyChairFeeZar'] ??= (rawHourlyCents / 100).round();
    } else if (rawEmptyZar != null) {
      data['hourlyChairRateCents'] = (rawEmptyZar * 100).round();
    }
    return data;
  }

  /// Loads all commercial venues (verified and pending) for the Founder Admin Console.
  Future<List<CommercialVenue>> loadAllCommercialVenues() async {
    final db = _db;
    if (db == null) return const <CommercialVenue>[];
    try {
      final snap = await db.collection('commercial_venues').get();
      final results = <CommercialVenue>[];
      for (final doc in snap.docs) {
        try {
          final data = normaliseCommercialVenueData(
            doc.data(),
            docId: doc.id,
          );
          results.add(CommercialVenue.fromJson(data));
        } catch (_) {
          // Skip malformed venue documents.
        }
      }
      return results;
    } catch (_) {
      return const <CommercialVenue>[];
    }
  }

  /// Saves a commercial studio or partner salon to `commercial_venues/{id}`.
  Future<FirebaseWriteResult> saveCommercialVenue(CommercialVenue venue) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () async {
        final docRef = db.collection('commercial_venues').doc(venue.id);
        final payload = normaliseCommercialVenueData(venue.toJson());
        final existing = await docRef.get();
        final existingOwnerId = existing.data()?['ownerId']?.toString().trim();
        if (existingOwnerId != null && existingOwnerId.isNotEmpty) {
          payload['ownerId'] = existingOwnerId;
        }
        await docRef.set(payload);
      },
      fallbackErrorMessage: 'Could not save commercial venue to Firestore.',
    );
  }

  /// Builds a `firestore.rules`-compliant update map for `commercial_venues/{venueId}`
  /// strictly respecting the `commercial_venues` whitelist and `isVerified` locks.
  static Map<String, dynamic> buildPartnerVenueOperatingPayload({
    required bool isVerified,
    String? operatingHours,
    int? chairCount,
    int? abeChairAllocation,
    String? name,
    String? city,
    String? suburb,
    String? address,
    int? hourlyChairRateCents,
    bool? addendumAccepted,
    String? addendumAcceptedAtIso,
    String? addendumVersion,
  }) {
    final payload = <String, dynamic>{};
    if (operatingHours != null) {
      final cleanHours =
          InputSanitiser.sanitiseText(operatingHours, maxLength: 140);
      if (cleanHours.isNotEmpty) {
        payload['operatingHours'] = cleanHours;
      }
    }
    if (chairCount != null) {
      payload['chairCount'] = chairCount.clamp(0, 200);
    }
    if (abeChairAllocation != null) {
      final maxAlloc = chairCount != null ? chairCount.clamp(0, 200) : 200;
      payload['abeChairAllocation'] = abeChairAllocation.clamp(0, maxAlloc);
    }
    if (!isVerified) {
      if (name != null) {
        final cleanName = InputSanitiser.sanitiseText(name, maxLength: 140);
        if (cleanName.isNotEmpty) payload['name'] = cleanName;
      }
      if (city != null) {
        payload['city'] = city.trim().toUpperCase() == 'JHB' ? 'JHB' : 'CPT';
      }
      if (suburb != null) {
        final cleanSuburb =
            InputSanitiser.sanitiseText(suburb, maxLength: 100);
        if (cleanSuburb.isNotEmpty) payload['suburb'] = cleanSuburb;
      }
      if (address != null) {
        final cleanAddress =
            InputSanitiser.sanitiseText(address, maxLength: 240);
        if (cleanAddress.isNotEmpty) payload['address'] = cleanAddress;
      }
      if (hourlyChairRateCents != null) {
        final clampedCents = hourlyChairRateCents.clamp(0, 100000);
        payload['hourlyChairRateCents'] = clampedCents;
        payload['emptyChairFeeZar'] = (clampedCents / 100).round();
      }
      if (addendumAccepted != null) {
        payload['addendumAccepted'] = addendumAccepted;
      }
      if (addendumAcceptedAtIso != null &&
          addendumAcceptedAtIso.trim().isNotEmpty) {
        payload['addendumAcceptedAtIso'] = addendumAcceptedAtIso.trim();
      }
      if (addendumVersion != null && addendumVersion.trim().isNotEmpty) {
        payload['addendumVersion'] =
            InputSanitiser.sanitiseText(addendumVersion, maxLength: 40);
      }
    }
    return payload;
  }

  /// Updates owner-editable operating fields (`operatingHours`, `chairCount`,
  /// `abeChairAllocation`, and unverified-only details when `isVerified == false`)
  /// on `commercial_venues/{venueId}` without triggering `permission-denied`.
  Future<FirebaseWriteResult> updatePartnerVenueOperatingFields({
    required String venueId,
    required bool isVerified,
    String? operatingHours,
    int? chairCount,
    int? abeChairAllocation,
    String? name,
    String? city,
    String? suburb,
    String? address,
    int? hourlyChairRateCents,
    bool? addendumAccepted,
    String? addendumAcceptedAtIso,
    String? addendumVersion,
  }) async {
    final cleanId = venueId.trim();
    if (cleanId.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Venue ID cannot be empty.',
      );
    }
    final payload = buildPartnerVenueOperatingPayload(
      isVerified: isVerified,
      operatingHours: operatingHours,
      chairCount: chairCount,
      abeChairAllocation: abeChairAllocation,
      name: name,
      city: city,
      suburb: suburb,
      address: address,
      hourlyChairRateCents: hourlyChairRateCents,
      addendumAccepted: addendumAccepted,
      addendumAcceptedAtIso: addendumAcceptedAtIso,
      addendumVersion: addendumVersion,
    );
    if (payload.isEmpty) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'No venue operating fields provided to update.',
      );
    }
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return runFirestoreWrite(
      () => db.collection('commercial_venues').doc(cleanId).update(payload),
      fallbackErrorMessage: 'Could not update partner salon operating details.',
    );
  }

  /// Loads promo vouchers from `vouchers` (for staff with `vouchers.manage`).
  Future<List<PromoCouponRecord>> loadVouchers() async {
    final db = _db;
    if (db == null) return const <PromoCouponRecord>[];
    try {
      final snap = await db.collection('vouchers').get();
      final results = <PromoCouponRecord>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] = (data['id'] as String?)?.trim().isNotEmpty == true
              ? data['id']
              : doc.id;
          results.add(PromoCouponRecord.fromJson(data));
        } catch (_) {
          // Skip malformed voucher documents.
        }
      }
      return results;
    } catch (_) {
      return const <PromoCouponRecord>[];
    }
  }

  /// Saves a promo voucher to `vouchers/{id}`.
  Future<FirebaseWriteResult> saveVoucher(PromoCouponRecord coupon) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    try {
      await db.collection('vouchers').doc(coupon.id).set(coupon.toJson());
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not save voucher to Firestore.',
      );
    }
  }

  /// Activates or revokes a promo voucher (`vouchers/{voucherId}.isActive`).
  Future<FirebaseWriteResult> setVoucherActive({
    required String voucherId,
    required bool isActive,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    try {
      await db
          .collection('vouchers')
          .doc(voucherId)
          .update(<String, dynamic>{'isActive': isActive});
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not update voucher status in Firestore.',
      );
    }
  }

  /// Loads 3-photo dispute tickets from `dispute_tickets`.
  Future<List<DisputeTicket>> loadDisputeTickets() async {
    final db = _db;
    if (db == null) return const <DisputeTicket>[];
    try {
      final snap = await db.collection('dispute_tickets').get();
      final results = <DisputeTicket>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] = (data['id'] as String?)?.trim().isNotEmpty == true
              ? data['id']
              : doc.id;
          results.add(DisputeTicket.fromJson(data));
        } catch (_) {
          // Skip malformed dispute documents.
        }
      }
      return results;
    } catch (_) {
      return const <DisputeTicket>[];
    }
  }

  /// Resolves a dispute ticket in `dispute_tickets/{ticketId}` (Spark-plan safe:
  /// never attempts client-side writes to `wallets` or `financial_ledger`).
  Future<FirebaseWriteResult> resolveDisputeTicket({
    required String ticketId,
    required String status,
    required String resolutionNotes,
    String? bookingId,
    String? bookingStatus,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    try {
      final cleanNotes =
          InputSanitiser.sanitiseText(resolutionNotes, maxLength: 800);
      await db.collection('dispute_tickets').doc(ticketId).update(
        <String, dynamic>{
          'status': status,
          'resolutionNotes': cleanNotes,
        },
      );
      if (bookingId != null &&
          bookingId.trim().isNotEmpty &&
          bookingStatus != null &&
          bookingStatus.trim().isNotEmpty) {
        try {
          final bookingRef = db.collection('bookings').doc(bookingId.trim());
          final bookingSnap = await bookingRef.get();
          if (bookingSnap.exists &&
              bookingSnap.data()?['status'] == 'disputed') {
            await bookingRef.update(<String, dynamic>{'status': bookingStatus});
          }
        } catch (_) {
          // Non-fatal if booking is absent or already transitioned.
        }
      }
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not resolve dispute ticket in Firestore.',
      );
    }
  }

  /// Best-effort append to immutable `staff_audit_logs/{logId}` when signed in as matching staff.
  Future<FirebaseWriteResult> appendStaffAuditLog(StaffAuditLog log) async {
    final db = _db;
    final uid = _auth?.currentUser?.uid;
    if (db == null || uid == null || log.actorId != uid) {
      return const FirebaseWriteResult(success: true);
    }
    try {
      await db.collection('staff_audit_logs').doc(log.id).set(log.toJson());
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not write staff audit log to Firestore.',
      );
    }
  }

  /// Executes a Firestore write and propagates [FirebaseWriteResult] errors
  /// cleanly without swallowing exceptions.
  @visibleForTesting
  Future<FirebaseWriteResult> runFirestoreWrite(
    Future<void> Function() action, {
    required String fallbackErrorMessage,
  }) async {
    try {
      await action();
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: fallbackErrorMessage,
      );
    }
  }

  static String _friendlyFirestoreError(FirebaseException e) {
    if (e.code == 'permission-denied') {
      return 'Permission denied by Firestore rules. Ensure your staff account is active with the required UAC permission.';
    }
    if (e.code == 'unavailable') {
      return 'Cloud Firestore is temporarily unavailable. Please try again.';
    }
    return e.message ?? 'Firestore operation failed (${e.code}).';
  }

  static String _friendlyAuthError(String code) {
    switch (code) {
      case 'invalid-email':
        return 'Please enter a valid email address.';
      case 'user-not-found':
      case 'wrong-password':
      case 'invalid-credential':
        return 'Incorrect email or password. Please check and try again.';
      case 'email-already-in-use':
        return 'An account with this email already exists. Try signing in instead.';
      case 'weak-password':
        return 'Please choose a stronger password (at least 6 characters).';
      case 'too-many-requests':
        return 'Too many attempts. Please wait a minute and try again.';
      case 'account-exists-with-different-credential':
        return 'An account already exists with this email using a different sign-in method. Please sign in with your original method.';
      case 'popup-closed-by-user':
      case 'cancelled-popup-request':
      case 'web-context-cancelled':
      case 'user-cancelled':
        return 'Sign-in was cancelled before completion. Please try again when ready.';
      case 'popup-blocked':
        return 'Your browser blocked the sign-in window. Please allow pop-ups for Glossit and try again.';
      case 'operation-not-allowed':
        return 'This sign-in method is not enabled yet. Please use email and password or another option.';
      case 'unauthorized-domain':
        return 'This domain is not yet authorised for sign-in. Please contact Glossit support.';
      case 'network-request-failed':
        return 'Network error during sign-in. Please check your connection and try again.';
      default:
        return 'Authentication failed ($code). Please try again.';
    }
  }

  /// Exposes [_friendlyAuthError] for deterministic unit tests.
  @visibleForTesting
  static String friendlyAuthError(String code) => _friendlyAuthError(code);
}
