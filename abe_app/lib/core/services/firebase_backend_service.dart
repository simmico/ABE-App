import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../features/admin/domain/services/admin_command_service.dart';
import '../../features/auth/domain/models/tech_profile.dart';
import '../../features/booking/domain/models/booking_venue_models.dart';
import '../../features/booking/presentation/screens/client_bookings_screen.dart';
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
  });

  final bool success;
  final String? uid;
  final String? displayName;
  final String? email;
  final String? errorMessage;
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

  bool get isReady => _initialised && Firebase.apps.isNotEmpty;

  FirebaseAuth? get _auth => isReady ? FirebaseAuth.instance : null;
  FirebaseFirestore? get _db => isReady ? FirebaseFirestore.instance : null;

  User? get currentUser => _auth?.currentUser;

  /// Initialises Firebase for Web/Android/iOS. Safe to call multiple times.
  Future<bool> initialise() async {
    if (_initialised && Firebase.apps.isNotEmpty) return true;
    try {
      await Firebase.initializeApp(
        options: DefaultFirebaseOptions.currentPlatform,
      );
      _initialised = true;
      return true;
    } catch (_) {
      _initialised = false;
      return false;
    }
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
        await saveUserProfile(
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

  /// Creates or updates `users/{uid}` in Cloud Firestore matching `firestore.rules`.
  Future<void> saveUserProfile({
    required String uid,
    required String fullName,
    required String email,
    required String roleCode,
    required String city,
    String? phone,
    String? bio,
  }) async {
    final db = _db;
    if (db == null) return;
    final normalizedGroup = switch (roleCode) {
      'tech' => 'tech',
      'salonPartner' || 'salon_partner' => 'salon_partner',
      _ => 'client',
    };
    try {
      await db.collection('users').doc(uid).set(
        <String, dynamic>{
          'id': uid,
          'name': fullName,
          'email': email,
          'uacGroupId': normalizedGroup,
          'city': city == 'JHB' ? 'JHB' : 'CPT',
          'permissions': const <String>[],
          'isActive': true,
          'walletBalanceZar': 0,
        },
        SetOptions(merge: true),
      );
    } catch (_) {
      // Non-fatal while offline or if restricted fields already exist.
    }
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
  Future<void> saveFcmToken({
    required String uid,
    required String fcmToken,
    bool? bookingRemindersEnabled,
  }) async {
    final db = _db;
    if (db == null || uid.trim().isEmpty) return;
    try {
      await db.collection('users').doc(uid).update(
            buildFcmTokenUpdatePayload(
              fcmToken: fcmToken,
              bookingRemindersEnabled: bookingRemindersEnabled,
            ),
          );
    } catch (_) {
      // Non-fatal while offline or before user profile exists.
    }
  }

  /// Persists a published nail look to `visual_contract_items/{id}` in Cloud Firestore.
  Future<void> savePublishedLook(VisualContractItem look) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('visual_contract_items').doc(look.id).set(
        look.toJson(),
        SetOptions(merge: true),
      );
    } catch (_) {
      // Non-fatal while offline.
    }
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
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] = (data['id'] as String?)?.trim().isNotEmpty == true
              ? data['id']
              : doc.id;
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
    final scheduledLabel = _formatScheduledIso(scheduledIso);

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
      chairFeeZar: matchedVenue?.emptyChairFeeZar ?? 0,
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
  Future<void> saveBookingPayload(
    ValidatedBookingPayload payload, {
    String? venueName,
    String? venueAddress,
  }) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('bookings').doc(payload.id).set(
        buildBookingFirestorePayload(
          payload,
          venueName: venueName,
          venueAddress: venueAddress,
        ),
      );
    } catch (_) {
      // Non-fatal while offline or if venue doc is not yet seeded in Firestore.
    }
  }

  /// Updates an existing booking's lifecycle status (for example, cancellation).
  Future<void> updateBookingStatus({
    required String bookingId,
    required String status,
  }) async {
    final db = _db;
    if (db == null || bookingId.trim().isEmpty) return;
    try {
      await db
          .collection('bookings')
          .doc(bookingId)
          .update(<String, dynamic>{'status': status});
    } catch (_) {
      // Non-fatal while offline.
    }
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
      'cancellationsLast90Days': profile.cancellationsLast90Days,
      if (profile.adminTierOverride != null)
        'adminTierOverride': profile.adminTierOverride!.code,
      if (profile.adminTierOverrideReason != null &&
          profile.adminTierOverrideReason!.isNotEmpty)
        'adminTierOverrideReason': profile.adminTierOverrideReason,
      'isSuspended': profile.isSuspended,
    };
  }

  /// Reads `app_config/runtime_flags.useDemoSeedFallback` (defaults to `true`).
  Future<bool> loadGlobalDemoFallback() async {
    final db = _db;
    if (db == null) return true;
    try {
      final snap =
          await db.collection('app_config').doc('runtime_flags').get();
      final data = snap.data();
      if (!snap.exists || data == null) return true;
      return (data['useDemoSeedFallback'] as bool?) ?? true;
    } catch (_) {
      return true;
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

  /// Saves a nail artist profile to `tech_profiles/{userId}`.
  Future<FirebaseWriteResult> saveTechProfile(TechProfile profile) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    try {
      await db
          .collection('tech_profiles')
          .doc(profile.userId)
          .set(buildTechProfileFirestorePayload(profile));
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not save artist profile to Firestore.',
      );
    }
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

  /// Loads all commercial venues (verified and pending) for the Founder Admin Console.
  Future<List<CommercialVenue>> loadAllCommercialVenues() async {
    final db = _db;
    if (db == null) return const <CommercialVenue>[];
    try {
      final snap = await db.collection('commercial_venues').get();
      final results = <CommercialVenue>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] = (data['id'] as String?)?.trim().isNotEmpty == true
              ? data['id']
              : doc.id;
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
    try {
      final docRef = db.collection('commercial_venues').doc(venue.id);
      final payload = venue.toJson();
      final existing = await docRef.get();
      final existingOwnerId = existing.data()?['ownerId']?.toString().trim();
      if (existingOwnerId != null && existingOwnerId.isNotEmpty) {
        payload['ownerId'] = existingOwnerId;
      }
      await docRef.set(payload);
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: _friendlyFirestoreError(e),
      );
    } catch (_) {
      return const FirebaseWriteResult(
        success: false,
        errorMessage: 'Could not save commercial venue to Firestore.',
      );
    }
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
      default:
        return 'Authentication failed ($code). Please try again.';
    }
  }
}
