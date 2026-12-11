import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_core/firebase_core.dart';

import '../../../core/services/firebase_backend_service.dart';
import '../../auth/domain/models/tech_profile.dart';
import '../../booking/domain/models/appointment_lock_models.dart';
import '../../disputes/domain/models/dispute_and_audit_models.dart';
import '../../portfolio/domain/models/visual_contract_item.dart';
import '../../venue/domain/models/commercial_venue.dart';
import '../../wallet/domain/models/wallet_ledger_models.dart';
import '../domain/models/audition_rubric_model.dart';
import '../domain/models/salon_addendum_model.dart';
import '../domain/models/cancellation_abuse_model.dart';
import '../domain/services/admin_command_service.dart';

/// Callable transport signature injected from `main.dart` in `PB-M4`
/// (keeps `package:cloud_functions` decoupled during `PB-M1`).
typedef AdminCloudFunctionTransport = Future<Map<String, dynamic>> Function(
  String functionName,
  Map<String, dynamic> payload,
);

/// Firestore & Cloud Function persistence repository for the 6-workspace Admin Studio.
///
/// Accepts an optional [FirebaseFirestore] instance (defaulting to
/// `FirebaseFirestore.instance` when Firebase is initialised, or `null` during
/// offline `flutter test` runs where all reads/writes safely no-op).
class AdminFirestoreRepository {
  AdminFirestoreRepository({
    FirebaseFirestore? firestore,
    this.callFunction,
  }) : _firestoreOverride = firestore;

  final FirebaseFirestore? _firestoreOverride;
  final AdminCloudFunctionTransport? callFunction;

  Future<FirebaseWriteResult> _runWrite(
    Future<void> Function() action, {
    required String fallbackErrorMessage,
  }) async {
    try {
      await action();
      return const FirebaseWriteResult(success: true);
    } on FirebaseException catch (e) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: e.message ?? fallbackErrorMessage,
      );
    } catch (_) {
      return FirebaseWriteResult(
        success: false,
        errorMessage: fallbackErrorMessage,
      );
    }
  }

  FirebaseFirestore? get _db {
    if (_firestoreOverride != null) return _firestoreOverride;
    if (Firebase.apps.isEmpty) return null;
    try {
      return FirebaseFirestore.instance;
    } catch (_) {
      return null;
    }
  }

  Future<List<TechOnboardingApplicationRecord>>
      loadTechOnboardingApplications() async {
    final db = _db;
    if (db == null) return const <TechOnboardingApplicationRecord>[];
    try {
      final snap = await db.collection('tech_onboarding_applications').get();
      final results = <TechOnboardingApplicationRecord>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] ??= doc.id;
          results.add(TechOnboardingApplicationRecord.fromJson(data));
        } catch (_) {}
      }
      return results;
    } catch (_) {
      return const <TechOnboardingApplicationRecord>[];
    }
  }

  Future<FirebaseWriteResult> updateTechApplicationStatus({
    required String applicationId,
    required String status,
    TechProfile? createdProfile,
    StaffAuditLog? auditLog,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return _runWrite(
      () async {
        final batch = db.batch();
        batch.update(
          db.collection('tech_onboarding_applications').doc(applicationId),
          <String, dynamic>{'status': status},
        );
        if (createdProfile != null) {
          batch.set(
            db.collection('tech_profiles').doc(createdProfile.userId),
            FirebaseBackendService.buildTechProfileFirestorePayload(
              createdProfile,
            ),
          );
        }
        if (auditLog != null) {
          batch.set(
            db.collection('staff_audit_logs').doc(auditLog.id),
            auditLog.toJson(),
          );
        }
        await batch.commit();
      },
      fallbackErrorMessage: 'Could not update onboarding application.',
    );
  }

  Future<List<SalonPartnerApplicationRecord>>
      loadSalonPartnerApplications() async {
    final db = _db;
    if (db == null) return const <SalonPartnerApplicationRecord>[];
    try {
      final snap = await db.collection('salon_partner_applications').get();
      final results = <SalonPartnerApplicationRecord>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] ??= doc.id;
          results.add(SalonPartnerApplicationRecord.fromJson(data));
        } catch (_) {}
      }
      return results;
    } catch (_) {
      return const <SalonPartnerApplicationRecord>[];
    }
  }

  Future<FirebaseWriteResult> updateSalonApplicationStatus({
    required String applicationId,
    required String status,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return _runWrite(
      () => db
          .collection('salon_partner_applications')
          .doc(applicationId)
          .update(<String, dynamic>{'status': status}),
      fallbackErrorMessage: 'Could not update salon partner application.',
    );
  }

  Future<FirebaseWriteResult> saveTechAudition(
    CertifiedProAuditionAssessment assessment,
  ) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return _runWrite(
      () => db
          .collection('tech_auditions')
          .doc(assessment.id)
          .set(assessment.toJson()),
      fallbackErrorMessage: 'Could not save Certified Pro audition record.',
    );
  }

  Future<List<CertifiedProAuditionAssessment>> loadTechAuditions() async {
    final db = _db;
    if (db == null) return const <CertifiedProAuditionAssessment>[];
    try {
      final snap = await db.collection('tech_auditions').get();
      final results = <CertifiedProAuditionAssessment>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] ??= doc.id;
          results.add(CertifiedProAuditionAssessment.fromJson(data));
        } catch (_) {}
      }
      return results;
    } catch (_) {
      return const <CertifiedProAuditionAssessment>[];
    }
  }

  Future<FirebaseWriteResult> saveLookModeration({
    required String itemId,
    required String moderationStatus,
    String? moderationReason,
    int? basePriceZar,
    int? baseDurationMinutes,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return _runWrite(
      () => db.collection('visual_contract_items').doc(itemId).update(
        <String, dynamic>{
          'moderationStatus': moderationStatus,
          'moderationReason': ?moderationReason,
          'basePriceZar': ?basePriceZar,
          'baseDurationMinutes': ?baseDurationMinutes,
        },
      ),
      fallbackErrorMessage: 'Could not update look moderation status.',
    );
  }

  Future<FirebaseWriteResult> seedFoundingLook({
    required VisualContractItem look,
    required String seededBy,
    required String createdAtIso,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    final payload = look.toJson()
      ..addAll(<String, dynamic>{
        'moderationStatus': 'approved',
        'seededBy': seededBy,
        'createdAtIso': createdAtIso,
      });
    return _runWrite(
      () => db.collection('visual_contract_items').doc(look.id).set(payload),
      fallbackErrorMessage: 'Could not seed founding nail look.',
    );
  }

  Future<List<PayoutBatchSummary>> loadPayoutBatches() async {
    final db = _db;
    if (db == null) return const <PayoutBatchSummary>[];
    try {
      final snap = await db.collection('payout_batches').get();
      final results = <PayoutBatchSummary>[];
      for (final doc in snap.docs) {
        try {
          final data = Map<String, dynamic>.of(doc.data());
          data['id'] ??= doc.id;
          results.add(PayoutBatchSummary.fromJson(data));
        } catch (_) {}
      }
      return results;
    } catch (_) {
      return const <PayoutBatchSummary>[];
    }
  }

  Future<int?> loadBookingAmountCents(String bookingId) async {
    final db = _db;
    if (db == null) return null;
    try {
      final doc = await db.collection('bookings').doc(bookingId).get();
      final data = doc.data();
      if (data == null) return null;
      final grossCents = (data['grossTotalCents'] as num?)?.toInt();
      if (grossCents != null && grossCents > 0) return grossCents;
      final totalZar = data['totalPriceZar'] as num?;
      if (totalZar != null && totalZar > 0) return (totalZar * 100).round();
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<List<SupportSecurityAlert>> loadSupportSecurityAlerts() async {
    final db = _db;
    if (db == null) return const <SupportSecurityAlert>[];
    try {
      final snap = await db.collection('support_security_alerts').get();
      final results = <SupportSecurityAlert>[];
      for (final doc in snap.docs) {
        try {
          final data = doc.data();
          results.add(
            SupportSecurityAlert(
              id: (data['id'] ?? doc.id).toString(),
              bookingId: (data['bookingId'] ?? '').toString(),
              clientId: (data['clientId'] ?? '').toString(),
              techId: (data['techId'] ?? '').toString(),
              alertType: (data['alertType'] ?? 'pin_lockout').toString(),
              message: (data['message'] ?? '').toString(),
              createdAtUtc: DateTime.tryParse(
                    (data['createdAtIso'] ?? '').toString(),
                  ) ??
                  DateTime.now().toUtc(),
              isResolved: data['isResolved'] as bool? ?? false,
            ),
          );
        } catch (_) {}
      }
      return results;
    } catch (_) {
      return const <SupportSecurityAlert>[];
    }
  }

  Future<FirebaseWriteResult> resolveSecurityAlert({
    required String alertId,
    required bool isResolved,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return _runWrite(
      () => db
          .collection('support_security_alerts')
          .doc(alertId)
          .update(<String, dynamic>{'isResolved': isResolved}),
      fallbackErrorMessage: 'Could not update security alert.',
    );
  }

  Future<FirebaseWriteResult> saveUacGroup({
    required String groupId,
    required String name,
    required List<String> permissions,
    bool isActive = true,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return _runWrite(
      () => db.collection('uac_groups').doc(groupId).set(<String, dynamic>{
        'id': groupId,
        'name': name,
        'permissions': permissions,
        'isActive': isActive,
      }),
      fallbackErrorMessage: 'Could not persist UAC group to Firestore.',
    );
  }

  Future<FirebaseWriteResult> saveStaffMember(
    StaffDirectoryMember member,
  ) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return _runWrite(
      () async {
        final docRef = db.collection('users').doc(member.userId);
        final existing = await docRef.get();
        await docRef.set(
          <String, dynamic>{
            'id': member.userId,
            'name': member.displayName,
            'email': member.email,
            'uacGroupId': member.uacGroupId,
            'city': member.city,
            'permissions': const <String>[],
            'isActive': member.isActive,
            if (!existing.exists) 'walletBalanceZar': 0,
          },
          SetOptions(merge: true),
        );
      },
      fallbackErrorMessage: 'Could not save staff directory member.',
    );
  }

  Future<FirebaseWriteResult> setUserPromoRestricted({
    required String userId,
    required bool promoRestricted,
  }) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return _runWrite(
      () => db
          .collection('users')
          .doc(userId)
          .update(<String, dynamic>{'promoRestricted': promoRestricted}),
      fallbackErrorMessage: 'Could not update promo restriction status.',
    );
  }

  Future<FirebaseWriteResult> saveVenue(CommercialVenue venue) async {
    final db = _db;
    if (db == null) return const FirebaseWriteResult(success: true);
    return FirebaseBackendService.instance.saveCommercialVenue(venue);
  }

  Future<Map<String, dynamic>> resolveDisputeViaFunction({
    required String ticketId,
    required String resolution,
    int? refundSplitClientPct,
    String? notes,
  }) async {
    final transport = callFunction;
    if (transport == null) {
      return <String, dynamic>{'ok': true, 'mode': 'local_domain'};
    }
    return transport('resolveDispute', <String, dynamic>{
      'ticketId': ticketId,
      'resolution': resolution,
      'refundSplitClientPct': ?refundSplitClientPct,
      'resolutionNotes': ?notes,
    });
  }

  Future<Map<String, dynamic>> runWeeklyPayoutBatchViaFunction() async {
    final transport = callFunction;
    if (transport == null) {
      return <String, dynamic>{'ok': true, 'mode': 'local_domain'};
    }
    return transport('triggerWeeklyPayoutBatch', const <String, dynamic>{});
  }
}
