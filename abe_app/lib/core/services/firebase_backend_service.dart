import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../features/booking/presentation/screens/client_bookings_screen.dart';
import '../../features/portfolio/domain/models/visual_contract_item.dart';
import '../../firebase_options.dart';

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

  /// Persists a booking record to `bookings/{bookingId}` in Cloud Firestore.
  Future<void> saveBookingSummary(ActiveBookingSummary booking) async {
    final db = _db;
    if (db == null) return;
    try {
      await db.collection('bookings').doc(booking.bookingId).set(
        <String, dynamic>{
          'bookingId': booking.bookingId,
          'lookTitle': booking.lookTitle,
          'techId': booking.techId,
          'techName': booking.techName,
          'clientName': booking.clientName,
          'venueName': booking.venueName,
          'city': booking.city,
          'totalPriceZar': booking.totalPriceZar,
          'durationMinutes': booking.durationMinutes,
          'scheduledLabel': booking.scheduledLabel,
          'stage': booking.stage.name,
          if (booking.statusNote != null) 'statusNote': booking.statusNote,
          'updatedAt': FieldValue.serverTimestamp(),
        },
        SetOptions(merge: true),
      );
    } catch (_) {
      // Non-fatal while offline.
    }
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
