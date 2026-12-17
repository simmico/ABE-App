import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../domain/models/audition_rubric_model.dart';

/// Result returned when an assessor submits the 6-standard 12-point Certified Pro rubric.
class CertifiedProRubricSubmission {
  const CertifiedProRubricSubmission({
    required this.evaluatedSetCount,
    required this.cuticleNeatnessScore,
    required this.apexBalanceScore,
    required this.shapingConsistencyScore,
    required this.surfaceFinishScore,
    required this.hygieneVenueScore,
    required this.photoHonestyScore,
    required this.feedback,
  });

  final int evaluatedSetCount;
  final int cuticleNeatnessScore;
  final int apexBalanceScore;
  final int shapingConsistencyScore;
  final int surfaceFinishScore;
  final int hygieneVenueScore;
  final int photoHonestyScore;
  final String feedback;
}

/// Interactive 6-Standard, 12-Point Certified Pro Audition Assessor.
///
/// Enforces Glossit's official rubric:
/// - `>= 10/12` average across `evaluatedSetCount = 5` recent unedited sets
/// - Zero `0` automatic fail scores on any standard
/// - Displays `+14 days` resubmission notice when failing
class CertifiedProRubricSheet extends StatefulWidget {
  const CertifiedProRubricSheet({
    super.key,
    required this.artist,
    required this.onSubmit,
    this.onCancel,
  });

  final TechProfile artist;
  final ValueChanged<CertifiedProRubricSubmission> onSubmit;
  final VoidCallback? onCancel;

  @override
  State<CertifiedProRubricSheet> createState() =>
      _CertifiedProRubricSheetState();
}

class _CertifiedProRubricSheetState extends State<CertifiedProRubricSheet> {
  final Map<CertifiedProRubricStandard, int?> _scores =
      <CertifiedProRubricStandard, int?>{
    for (final s in CertifiedProRubricStandard.values) s: null,
  };
  final TextEditingController _feedbackCtrl = TextEditingController();
  final TextEditingController _setCountCtrl = TextEditingController(text: '5');

  int get _scoredCount => _scores.values.where((v) => v != null).length;
  bool get _allScored => _scoredCount == CertifiedProRubricStandard.values.length;
  int get _totalScore =>
      _scores.values.fold<int>(0, (sum, v) => sum + (v ?? 0));
  bool get _hasAutoFail => _scores.values.any((v) => v == 0);
  bool get _passes =>
      _allScored &&
      !_hasAutoFail &&
      _totalScore >= CertifiedProAuditionAssessment.requiredPassingScore;

  @override
  void dispose() {
    _feedbackCtrl.dispose();
    _setCountCtrl.dispose();
    super.dispose();
  }

  void _handleSubmit() {
    if (!_allScored) return;
    final parsedCount = int.tryParse(_setCountCtrl.text.trim()) ?? 5;
    widget.onSubmit(
      CertifiedProRubricSubmission(
        evaluatedSetCount: parsedCount.clamp(1, 50),
        cuticleNeatnessScore:
            _scores[CertifiedProRubricStandard.cuticleNeatness]!,
        apexBalanceScore: _scores[CertifiedProRubricStandard.apexBalance]!,
        shapingConsistencyScore:
            _scores[CertifiedProRubricStandard.shapingConsistency]!,
        surfaceFinishScore: _scores[CertifiedProRubricStandard.surfaceFinish]!,
        hygieneVenueScore: _scores[CertifiedProRubricStandard.hygieneVenue]!,
        photoHonestyScore: _scores[CertifiedProRubricStandard.photoHonesty]!,
        feedback: _feedbackCtrl.text.trim(),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final bannerColor = !_allScored
        ? BrandConfig.blushSoft
        : (_passes ? BrandConfig.sageSoft : BrandConfig.errorSoft);
    final bannerBorder = !_allScored
        ? BrandConfig.champagne
        : (_passes ? BrandConfig.sageSuccess : BrandConfig.errorTerracotta);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: bannerColor,
            borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
            border: Border.all(color: bannerBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: <Widget>[
              Text(
                !_allScored
                    ? 'Live Score: $_totalScore / 12 • $_scoredCount / ${CertifiedProRubricStandard.values.length} STANDARDS SCORED'
                    : 'Live Score: $_totalScore / 12 • ${_passes ? 'PASSES CERTIFIED PRO' : 'DOES NOT PASS'}',
                key: const Key('rubric_live_score_text'),
                style: textTheme.titleSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: BrandConfig.espresso,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                !_allScored
                    ? 'Select a score (0, 1, or 2) across all 6 standards before submitting.'
                    : (_hasAutoFail
                        ? 'Automatic fail triggered: at least one standard is scored 0. Artist may resubmit 5 new sets after 14 days.'
                        : (_passes
                            ? 'Meets the minimum 10/12 average with zero automatic fails across evaluated nail sets.'
                            : 'Below 10/12 required average. Artist may resubmit 5 new sets after 14 days.')),
                style: textTheme.bodySmall?.copyWith(color: BrandConfig.espresso),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          key: const Key('rubric_set_count_input'),
          controller: _setCountCtrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Evaluated Recent Nail Sets (Default: 5)',
          ),
        ),
        const SizedBox(height: 12),
        for (final standard in CertifiedProRubricStandard.values) ...<Widget>[
          Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: BrandConfig.bgCream,
              borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
              border: Border.all(
                color: _scores[standard] == 0
                    ? BrandConfig.errorTerracotta
                    : (_scores[standard] == null
                        ? BrandConfig.champagne
                        : BrandConfig.borderWarm),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  standard.title,
                  style: textTheme.titleSmall?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  standard.passCriteria,
                  style: textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: <Widget>[
                    for (final entry in const <(int, String)>[
                      (0, '0 • Auto-Fail'),
                      (1, '1 • Minor Fix'),
                      (2, '2 • Pro Pass'),
                    ])
                      ChoiceChip(
                        key: Key('rubric_${standard.code}_${entry.$1}'),
                        label: Text(entry.$2),
                        selected: _scores[standard] == entry.$1,
                        onSelected: (_) =>
                            setState(() => _scores[standard] = entry.$1),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
        TextField(
          key: const Key('rubric_feedback_input'),
          controller: _feedbackCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Written Assessor Feedback',
            hintText:
                'Specific cuticle, apex, shaping, or hygiene notes for the artist...',
          ),
        ),
        if (!_allScored) ...<Widget>[
          const SizedBox(height: 10),
          Text(
            'Score all 6 standards ($_scoredCount/${CertifiedProRubricStandard.values.length} complete) to enable submission.',
            key: const Key('rubric_incomplete_hint'),
            style: textTheme.bodySmall?.copyWith(
              color: BrandConfig.roseDark,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            if (widget.onCancel != null) ...<Widget>[
              Expanded(
                child: OutlinedButton(
                  onPressed: widget.onCancel,
                  child: const Text('Cancel'),
                ),
              ),
              const SizedBox(width: 10),
            ],
            Expanded(
              flex: 2,
              child: ElevatedButton(
                key: const Key('rubric_submit_button'),
                onPressed: _allScored ? _handleSubmit : null,
                child: Text(
                  !_allScored
                      ? 'Score All 6 Standards ($_scoredCount/6)'
                      : (_passes
                          ? 'Award Certified Pro'
                          : 'Record Audition (+14d Retry)'),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
