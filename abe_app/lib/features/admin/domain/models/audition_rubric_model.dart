import '../../../../core/utils/input_sanitiser.dart';

/// The 6 non-negotiable Glossit Certified Pro audition standards (`0..2` pts each, max `12`).
enum CertifiedProRubricStandard {
  cuticleNeatness(
    code: 'cuticle_neatness',
    title: 'Cuticle Neatness & Skin Safety',
    passCriteria:
        'Clean dry-prep cuticle line with zero gel flooded onto skin or sidewalls and no nicked eponychium.',
    autoFailCriteria:
        'Product touching living skin (allergy/lifting risk) or visibly cut cuticles.',
  ),
  apexBalance(
    code: 'apex_balance',
    title: 'Apex & Structural Balance',
    passCriteria:
        'Balanced apex placement for nail length, even C-curve, and smooth side profile.',
    autoFailCriteria:
        'Bulky, uneven, or flat extensions prone to snapping at the stress zone.',
  ),
  shapingConsistency(
    code: 'shaping_consistency',
    title: 'Shaping Consistency Across All 10 Nails',
    passCriteria:
        'Uniform length and symmetry across matched fingers with crisp sidewalls.',
    autoFailCriteria:
        'Mismatched lengths, crooked tips, or lumpy free edges.',
  ),
  surfaceFinish(
    code: 'surface_finish',
    title: 'Surface Finish & Art Precision',
    passCriteria:
        'Smooth light line without dust bumps, crisp art lines, and sealed free edges.',
    autoFailCriteria:
        'Bubbles, dust trapped in top coat, patchy colour, or unsealed tips.',
  ),
  hygieneVenue(
    code: 'hygiene_venue',
    title: 'Hygiene & Commercial Venue Verification',
    passCriteria:
        'Verified commercial studio or Partner Salon chair, sanitised metal tools, and fresh single-use files.',
    autoFailCriteria:
        'Residential bedroom/house call or visibly unhygienic workstation.',
  ),
  photoHonesty(
    code: 'photo_honesty',
    title: 'Photo Honesty & Retention Proof',
    passCriteria:
        'Natural lighting, sharp focus, zero heavy filters, and 3+ weeks retention proof.',
    autoFailCriteria:
        'Heavily filtered stock photos, stolen work, or repeated premature lifting.',
  );

  const CertifiedProRubricStandard({
    required this.code,
    required this.title,
    required this.passCriteria,
    required this.autoFailCriteria,
  });

  final String code;
  final String title;
  final String passCriteria;
  final String autoFailCriteria;
}

/// Immutable 6-standard, 12-point Certified Pro audition record (`tech_auditions/{auditionId}`).
class CertifiedProAuditionAssessment {
  CertifiedProAuditionAssessment({
    required String id,
    required String techId,
    required String assessorId,
    required int evaluatedSetCount,
    required int cuticleNeatnessScore,
    required int apexBalanceScore,
    required int shapingConsistencyScore,
    required int surfaceFinishScore,
    required int hygieneVenueScore,
    required int photoHonestyScore,
    required String createdAtIso,
    String feedback = '',
    String? resubmissionEligibleAtIso,
  })  : id = InputSanitiser.sanitiseText(id, maxLength: 128),
        techId = InputSanitiser.sanitiseText(techId, maxLength: 128),
        assessorId = InputSanitiser.sanitiseText(assessorId, maxLength: 128),
        evaluatedSetCount = _validateSetCount(evaluatedSetCount),
        cuticleNeatnessScore = _validateScore(cuticleNeatnessScore, 'cuticleNeatnessScore'),
        apexBalanceScore = _validateScore(apexBalanceScore, 'apexBalanceScore'),
        shapingConsistencyScore =
            _validateScore(shapingConsistencyScore, 'shapingConsistencyScore'),
        surfaceFinishScore = _validateScore(surfaceFinishScore, 'surfaceFinishScore'),
        hygieneVenueScore = _validateScore(hygieneVenueScore, 'hygieneVenueScore'),
        photoHonestyScore = _validateScore(photoHonestyScore, 'photoHonestyScore'),
        createdAtIso = InputSanitiser.sanitiseText(createdAtIso, maxLength: 64),
        feedback = InputSanitiser.sanitiseText(feedback, maxLength: 800),
        resubmissionEligibleAtIso = resubmissionEligibleAtIso != null &&
                resubmissionEligibleAtIso.trim().isNotEmpty
            ? InputSanitiser.sanitiseText(resubmissionEligibleAtIso, maxLength: 64)
            : null {
    if (this.id.isEmpty ||
        this.techId.isEmpty ||
        this.assessorId.isEmpty ||
        this.createdAtIso.isEmpty) {
      throw ArgumentError(
        'CertifiedProAuditionAssessment requires non-empty id, techId, assessorId, and createdAtIso.',
      );
    }
  }

  static const int requiredPassingScore = 10;
  static const int requiredSetCount = 5;
  static const int resubmissionCooldownDays = 14;

  static int _validateSetCount(int count) {
    final valid = InputSanitiser.requireNonNegativeInt(
      count,
      fieldName: 'evaluatedSetCount',
      strictlyPositive: true,
    );
    if (valid > 50) {
      throw ArgumentError.value(
        count,
        'evaluatedSetCount',
        'evaluatedSetCount cannot exceed 50.',
      );
    }
    return valid;
  }

  static int _validateScore(int score, String fieldName) {
    final valid = InputSanitiser.requireNonNegativeInt(score, fieldName: fieldName);
    if (valid > 2) {
      throw ArgumentError.value(
        score,
        fieldName,
        '$fieldName must be between 0 and 2.',
      );
    }
    return valid;
  }

  final String id;
  final String techId;
  final String assessorId;
  final int evaluatedSetCount;
  final int cuticleNeatnessScore;
  final int apexBalanceScore;
  final int shapingConsistencyScore;
  final int surfaceFinishScore;
  final int hygieneVenueScore;
  final int photoHonestyScore;
  final String createdAtIso;
  final String feedback;
  final String? resubmissionEligibleAtIso;

  List<int> get scores => <int>[
        cuticleNeatnessScore,
        apexBalanceScore,
        shapingConsistencyScore,
        surfaceFinishScore,
        hygieneVenueScore,
        photoHonestyScore,
      ];

  double get averageScore => scores.fold<int>(0, (sum, s) => sum + s).toDouble();

  bool get hasAutoFail => scores.any((s) => s == 0);

  bool get passed => !hasAutoFail && averageScore >= requiredPassingScore;

  String? get computedResubmissionEligibleAtIso {
    if (passed) return null;
    if (resubmissionEligibleAtIso != null) return resubmissionEligibleAtIso;
    final parsed = DateTime.tryParse(createdAtIso)?.toUtc();
    if (parsed == null) return null;
    return parsed
        .add(const Duration(days: resubmissionCooldownDays))
        .toIso8601String();
  }

  factory CertifiedProAuditionAssessment.fromJson(Map<String, dynamic> json) {
    return CertifiedProAuditionAssessment(
      id: (json['id'] ?? '').toString(),
      techId: (json['techId'] ?? '').toString(),
      assessorId: (json['assessorId'] ?? '').toString(),
      evaluatedSetCount: (json['evaluatedSetCount'] as num?)?.toInt() ?? 5,
      cuticleNeatnessScore:
          (json['cuticleNeatnessScore'] as num?)?.toInt() ?? 0,
      apexBalanceScore: (json['apexBalanceScore'] as num?)?.toInt() ?? 0,
      shapingConsistencyScore:
          (json['shapingConsistencyScore'] as num?)?.toInt() ?? 0,
      surfaceFinishScore: (json['surfaceFinishScore'] as num?)?.toInt() ?? 0,
      hygieneVenueScore: (json['hygieneVenueScore'] as num?)?.toInt() ?? 0,
      photoHonestyScore: (json['photoHonestyScore'] as num?)?.toInt() ?? 0,
      createdAtIso: (json['createdAtIso'] ?? '').toString(),
      feedback: (json['feedback'] ?? '').toString(),
      resubmissionEligibleAtIso:
          json['resubmissionEligibleAtIso']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    final retryIso = computedResubmissionEligibleAtIso;
    return <String, dynamic>{
      'id': id,
      'techId': techId,
      'assessorId': assessorId,
      'evaluatedSetCount': evaluatedSetCount,
      'cuticleNeatnessScore': cuticleNeatnessScore,
      'apexBalanceScore': apexBalanceScore,
      'shapingConsistencyScore': shapingConsistencyScore,
      'surfaceFinishScore': surfaceFinishScore,
      'hygieneVenueScore': hygieneVenueScore,
      'photoHonestyScore': photoHonestyScore,
      'averageScore': averageScore,
      'hasAutoFail': hasAutoFail,
      'passed': passed,
      'createdAtIso': createdAtIso,
      'resubmissionEligibleAtIso': ?retryIso,
      if (feedback.isNotEmpty) 'feedback': feedback,
    };
  }
}
