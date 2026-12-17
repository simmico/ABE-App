import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/firebase_backend_service.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../data/admin_firestore_repository.dart';
import '../../domain/models/cancellation_abuse_model.dart';
import '../../domain/services/admin_command_service.dart';
import '../widgets/admin_inspector_drawer.dart';
import '../widgets/certified_pro_rubric_sheet.dart';
import '../widgets/warm_metric_card.dart';

typedef InspectorOpenCallback = void Function({
  required String title,
  String? subtitle,
  required WidgetBuilder builder,
});

/// Workspace 2: Artists & Auditions
///
/// Manages `tech_onboarding_applications`, `tech_profiles` directory (displaying
/// human-friendly studio names), 6-standard 12-point Certified Pro auditions,
/// and `location_move_requests`.
class ArtistsAuditionsView extends StatefulWidget {
  const ArtistsAuditionsView({
    super.key,
    required this.actorId,
    required this.adminService,
    required this.cityFilter,
    required this.searchQuery,
    required this.openInspector,
    required this.closeInspector,
    this.repository,
    this.onSaveArtist,
    this.onUpdateArtistSuspension,
    this.onResolveLocationMove,
    this.onSyncWrite,
    this.onNotifyFeedback,
  });

  final String actorId;
  final AdminCommandService adminService;
  final String cityFilter;
  final String searchQuery;
  final InspectorOpenCallback openInspector;
  final VoidCallback closeInspector;
  final AdminFirestoreRepository? repository;
  final Future<FirebaseWriteResult> Function(TechProfile artist)? onSaveArtist;
  final Future<FirebaseWriteResult> Function({
    required String userId,
    required bool isSuspended,
  })? onUpdateArtistSuspension;
  final Future<FirebaseWriteResult> Function(LocationMoveRequest resolved)?
      onResolveLocationMove;
  final Future<void> Function({
    required Future<FirebaseWriteResult> Function()? persist,
    required String successMessage,
    VoidCallback? onFailureRollback,
  })? onSyncWrite;
  final void Function(String message, {bool isError})? onNotifyFeedback;

  @override
  State<ArtistsAuditionsView> createState() => _ArtistsAuditionsViewState();
}

class _ArtistsAuditionsViewState extends State<ArtistsAuditionsView> {
  String _artistFilter = 'all';

  bool _can(String key) =>
      widget.adminService.hasActivePermission(widget.actorId, key);

  bool _matchesFilter(String city, String searchableText) {
    if (widget.cityFilter != 'ALL' && city != widget.cityFilter) return false;
    final q = widget.searchQuery.trim().toLowerCase();
    if (q.isEmpty) return true;
    return searchableText.toLowerCase().contains(q);
  }

  void _openArtistInspector({TechProfile? existing}) {
    final isNew = existing == null;
    widget.openInspector(
      title: isNew ? 'Add Nail Artist' : 'Edit Nail Artist',
      subtitle: 'Strict Venue-Only Policy: assign a verified CPT or JHB studio.',
      builder: (context) => _ArtistInspectorForm(
        existing: existing,
        venues: widget.adminService.venues,
        onCancel: widget.closeInspector,
        onSave: (profile) async {
          try {
            final saved = widget.adminService.upsertArtist(
              actorId: widget.actorId,
              artist: profile,
            );
            final res = widget.onSaveArtist != null
                ? await widget.onSaveArtist!(saved)
                : const FirebaseWriteResult(success: true);
            if (!res.success) {
              if (existing != null) {
                widget.adminService.upsertArtist(
                  actorId: widget.actorId,
                  artist: existing,
                );
              }
              if (mounted) setState(() {});
              widget.onNotifyFeedback?.call(
                res.errorMessage ?? 'Could not save artist.',
                isError: true,
              );
              return;
            }
            widget.closeInspector();
            if (mounted) setState(() {});
            final successMessage =
                '${isNew ? 'Added' : 'Updated'} artist ${saved.displayName}.';
            if (widget.onSyncWrite != null) {
              await widget.onSyncWrite!(
                persist: null,
                successMessage: successMessage,
              );
            } else {
              widget.onNotifyFeedback?.call(successMessage);
            }
          } catch (e) {
            widget.onNotifyFeedback?.call(
              'Could not save artist: $e',
              isError: true,
            );
          }
        },
      ),
    );
  }

  void _openAuditionInspector(TechProfile artist) {
    widget.openInspector(
      title: 'Certified Pro Rubric: ${artist.displayName}',
      subtitle:
          'Score 6 standards (0..2 each). Requires >= 10/12 across 5 sets with zero 0s.',
      builder: (context) => CertifiedProRubricSheet(
        artist: artist,
        onCancel: widget.closeInspector,
        onSubmit: (submission) async {
          try {
            final assessment = widget.adminService.submitCertifiedProAudition(
              actorId: widget.actorId,
              techId: artist.userId,
              evaluatedSetCount: submission.evaluatedSetCount,
              cuticleNeatnessScore: submission.cuticleNeatnessScore,
              apexBalanceScore: submission.apexBalanceScore,
              shapingConsistencyScore: submission.shapingConsistencyScore,
              surfaceFinishScore: submission.surfaceFinishScore,
              hygieneVenueScore: submission.hygieneVenueScore,
              photoHonestyScore: submission.photoHonestyScore,
              feedback: submission.feedback,
            );
            final audRes = await widget.repository?.saveTechAudition(assessment);
            if (audRes != null && !audRes.success) {
              if (assessment.passed) {
                widget.adminService.upsertArtist(
                  actorId: widget.actorId,
                  artist: artist,
                );
              }
              if (mounted) setState(() {});
              widget.onNotifyFeedback?.call(
                audRes.errorMessage ??
                    'Could not save Certified Pro audition record.',
                isError: true,
              );
              return;
            }
            final updatedArtist = widget.adminService.artists
                .firstWhere((a) => a.userId == artist.userId);
            if (assessment.passed && widget.onSaveArtist != null) {
              final artistRes = await widget.onSaveArtist!(updatedArtist);
              if (!artistRes.success) {
                widget.adminService.upsertArtist(
                  actorId: widget.actorId,
                  artist: artist,
                );
                if (mounted) setState(() {});
                widget.onNotifyFeedback?.call(
                  artistRes.errorMessage ?? 'Could not update artist tier.',
                  isError: true,
                );
                return;
              }
            }
            widget.closeInspector();
            if (mounted) setState(() {});
            widget.onNotifyFeedback?.call(
              assessment.passed
                  ? 'Awarded Certified Pro to ${artist.displayName} (${assessment.averageScore.toStringAsFixed(0)}/12).'
                  : 'Recorded audition (${assessment.averageScore.toStringAsFixed(0)}/12). Resubmission eligible in 14 days.',
            );
          } catch (e) {
            widget.onNotifyFeedback?.call(
              'Could not save audition: $e',
              isError: true,
            );
          }
        },
      ),
    );
  }

  void _openTierOverrideInspector(TechProfile artist) {
    widget.openInspector(
      title: 'Tier Fast-Track: ${artist.displayName}',
      subtitle: 'Audit-logged merit override (`techs.award_pro`).',
      builder: (context) => _TierOverrideInspectorForm(
        artist: artist,
        onCancel: widget.closeInspector,
        onSubmit: (tier, reason) async {
          try {
            final updated = widget.adminService.applyTierOverride(
              actorId: widget.actorId,
              techId: artist.userId,
              newTier: tier,
              reason: reason,
            );
            final res = widget.onSaveArtist != null
                ? await widget.onSaveArtist!(updated)
                : const FirebaseWriteResult(success: true);
            if (!res.success) {
              widget.adminService.upsertArtist(
                actorId: widget.actorId,
                artist: artist,
              );
              if (mounted) setState(() {});
              widget.onNotifyFeedback?.call(
                res.errorMessage ?? 'Could not save tier override.',
                isError: true,
              );
              return;
            }
            widget.closeInspector();
            if (mounted) setState(() {});
            final successMessage =
                'Fast-tracked ${updated.displayName} to ${tier.label}.';
            if (widget.onSyncWrite != null) {
              await widget.onSyncWrite!(
                persist: null,
                successMessage: successMessage,
              );
            } else {
              widget.onNotifyFeedback?.call(successMessage);
            }
          } catch (e) {
            widget.onNotifyFeedback?.call(
              'Could not apply tier override: $e',
              isError: true,
            );
          }
        },
      ),
    );
  }

  Future<void> _handleApplication(
    TechOnboardingApplicationRecord app, {
    required bool approved,
  }) async {
    final confirmed = await AdminInspectorDrawer.confirmAction(
      context: context,
      title: approved
          ? 'Approve Artist Application?'
          : 'Decline Artist Application?',
      message: approved
          ? 'Approve ${app.fullName} (${app.city}) and create their Rising Artist profile?'
          : 'Decline ${app.fullName} (${app.city})? Their onboarding status will be marked rejected.',
      confirmLabel: approved ? 'Approve Artist' : 'Decline',
      isDestructive: !approved,
    );
    if (!confirmed || !mounted) return;

    final prevApp = app;
    try {
      final resolved = widget.adminService.resolveTechApplication(
        actorId: widget.actorId,
        applicationId: app.id,
        approved: approved,
      );
      final newProfile = approved
          ? widget.adminService.artists
              .where((a) => a.userId == 'tech_${app.id}')
              .firstOrNull
          : null;
      final res = await widget.repository?.updateTechApplicationStatus(
        applicationId: app.id,
        status: resolved.status,
        createdProfile: newProfile,
        auditLog: widget.adminService.auditLogs.lastOrNull,
      );
      if (res != null && !res.success) {
        widget.adminService.rollbackTechApplication(
          previousApplication: prevApp,
          removeCreatedTechId: approved ? 'tech_${app.id}' : null,
        );
        if (mounted) setState(() {});
        widget.onNotifyFeedback?.call(
          res.errorMessage ?? 'Could not update onboarding application.',
          isError: true,
        );
        return;
      }
      if (mounted) setState(() {});
      widget.onNotifyFeedback?.call(
        '${approved ? 'Approved' : 'Declined'} onboarding application for ${app.fullName}.',
      );
    } catch (e) {
      widget.onNotifyFeedback?.call(
        'Could not process onboarding application: $e',
        isError: true,
      );
    }
  }

  Future<void> _handleResolveMove(
    LocationMoveRequest req, {
    required bool approved,
  }) async {
    if (!approved) {
      final confirmed = await AdminInspectorDrawer.confirmAction(
        context: context,
        title: 'Decline Location Move?',
        message:
            'Decline ${req.techName}\'s move request to ${req.toVenueName}?',
        confirmLabel: 'Decline Move',
        isDestructive: true,
      );
      if (!confirmed || !mounted) return;
    }

    final prevArtist = widget.adminService.artists
        .where((a) => a.userId == req.techId)
        .firstOrNull;
    try {
      final resolved = widget.adminService.resolveLocationMoveRequest(
        actorId: widget.actorId,
        requestId: req.id,
        approved: approved,
      );
      setState(() {});
      final msg =
          '${approved ? 'Approved' : 'Declined'} location move to ${req.toVenueName} for ${req.techName}.';
      void rollback() {
        widget.adminService.restoreLocationMoveRequest(
          previousRequest: req,
          previousArtist: prevArtist,
        );
      }

      if (widget.onSyncWrite != null) {
        await widget.onSyncWrite!(
          persist: widget.onResolveLocationMove != null
              ? () => widget.onResolveLocationMove!(resolved)
              : null,
          successMessage: msg,
          onFailureRollback: rollback,
        );
      } else if (widget.onResolveLocationMove != null) {
        final res = await widget.onResolveLocationMove!(resolved);
        if (!res.success) {
          rollback();
          if (mounted) setState(() {});
          widget.onNotifyFeedback?.call(
            res.errorMessage ?? 'Could not save location move decision.',
            isError: true,
          );
          return;
        }
        widget.onNotifyFeedback?.call(msg);
      } else {
        widget.onNotifyFeedback?.call(msg);
      }
    } catch (e) {
      widget.onNotifyFeedback?.call(
        'Could not process location move: $e',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canApprove = _can(AbePermissions.techsApprove);
    final canAwardPro = _can(AbePermissions.techsAwardPro);
    if (!canApprove && !canAwardPro) {
      return AdminSurfaceCard(
        borderColor: BrandConfig.errorTerracotta,
        child: Text(
          'Requires techs.approve or techs.award_pro permission.',
          style: textTheme.bodyMedium?.copyWith(color: BrandConfig.espresso),
        ),
      );
    }

    final venueNames = <String, String>{
      for (final v in widget.adminService.venues) v.id: v.name,
    };

    final applications = widget.adminService.techApplications
        .where(
          (a) => _matchesFilter(
            a.city,
            '${a.fullName} ${a.instagramHandle} ${a.venueName} ${a.specialty}',
          ),
        )
        .toList();

    final artists = widget.adminService.artists.where((a) {
      final studioName = venueNames[a.verifiedStudioId] ?? a.verifiedStudioId;
      if (!_matchesFilter(a.city, '${a.displayName} $studioName ${a.bio}')) {
        return false;
      }
      switch (_artistFilter) {
        case 'approved':
          return a.isApproved && !a.isSuspended;
        case 'pending':
          return !a.isApproved && !a.isSuspended;
        case 'suspended':
          return a.isSuspended;
        default:
          return true;
      }
    }).toList();

    final moveRequests = widget.adminService.locationMoveRequests
        .where(
          (r) => _matchesFilter(
            r.city,
            '${r.techName} ${r.fromVenueName} ${r.toVenueName}',
          ),
        )
        .toList();

    final auditions = widget.adminService.auditions.where((aud) {
      if (widget.cityFilter == 'ALL') return true;
      return widget.adminService.resolveCityForTech(aud.techId) ==
          widget.cityFilter;
    }).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Text(
          'Onboarding Applications (${applications.length})',
          style: textTheme.headlineMedium,
        ),
        const SizedBox(height: 10),
        if (applications.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No nail artist onboarding applications match the current filter.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final app in applications)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AdminSurfaceCard(
                key: Key('admin_tech_app_card_${app.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${app.fullName} (${app.instagramHandle}) • ${app.city}',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        AdminStatusPill(
                          label: app.status.toUpperCase(),
                          background: app.status == 'approved'
                              ? BrandConfig.sageSoft
                              : (app.status == 'rejected'
                                  ? BrandConfig.errorSoft
                                  : BrandConfig.blushSoft),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${app.specialty} • ${app.venueName} • ${app.basePriceRangeZar}',
                      style: textTheme.bodySmall,
                    ),
                    if (app.status == 'pending_aqeelah_review' &&
                        canApprove) ...<Widget>[
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              key: Key('admin_app_decline_${app.id}'),
                              onPressed: () =>
                                  _handleApplication(app, approved: false),
                              child: const Text('Decline'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              key: Key('admin_app_approve_${app.id}'),
                              onPressed: () =>
                                  _handleApplication(app, approved: true),
                              child: const Text('Approve Artist'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
        const SizedBox(height: 16),
        Wrap(
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          spacing: 12,
          runSpacing: 8,
          children: <Widget>[
            Text(
              'Nail Artists Directory (${artists.length})',
              style: textTheme.headlineMedium,
            ),
            if (canApprove)
              ElevatedButton.icon(
                key: const Key('admin_add_artist_button'),
                onPressed: () => _openArtistInspector(),
                icon: const Icon(Icons.person_add_outlined, size: 18),
                label: const Text('Add Artist'),
              ),
          ],
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: <Widget>[
            for (final entry in const <(String, String)>[
              ('all', 'All'),
              ('approved', 'Approved'),
              ('pending', 'Pending'),
              ('suspended', 'Suspended'),
            ])
              ChoiceChip(
                key: Key('admin_artist_filter_${entry.$1}'),
                label: Text(entry.$2),
                selected: _artistFilter == entry.$1,
                onSelected: (_) => setState(() => _artistFilter = entry.$1),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (artists.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No nail artists match this filter right now.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final artist in artists)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AdminSurfaceCard(
                key: Key('admin_artist_card_${artist.userId}'),
                borderColor: artist.isSuspended
                    ? BrandConfig.errorTerracotta
                    : BrandConfig.borderWarm,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: <Widget>[
                              Text(
                                '${artist.displayName} • ${artist.city}',
                                style: textTheme.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '${artist.tierBadge.label} • ${venueNames[artist.verifiedStudioId] ?? artist.verifiedStudioId}',
                                style: textTheme.bodySmall?.copyWith(
                                  color: BrandConfig.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                        AdminStatusPill(
                          label: artist.isSuspended
                              ? 'Suspended'
                              : (artist.isApproved ? 'Approved' : 'Pending'),
                          background: artist.isSuspended
                              ? BrandConfig.errorSoft
                              : (artist.isApproved
                                  ? BrandConfig.sageSoft
                                  : BrandConfig.blushSoft),
                        ),
                      ],
                    ),
                    if (artist.bio.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(artist.bio, style: textTheme.bodySmall),
                    ],
                    if (artist.adminTierOverride != null) ...<Widget>[
                      const SizedBox(height: 6),
                      Text(
                        'Tier note: ${artist.adminTierOverride!.label} (${artist.adminTierOverrideReason ?? 'Admin vetted'})',
                        style: textTheme.bodySmall?.copyWith(
                          color: BrandConfig.roseDark,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        if (canApprove)
                          OutlinedButton(
                            key: Key('admin_edit_artist_${artist.userId}'),
                            onPressed: () =>
                                _openArtistInspector(existing: artist),
                            child: const Text('Edit'),
                          ),
                        if (canApprove &&
                            !artist.isApproved &&
                            !artist.isSuspended)
                          ElevatedButton(
                            key: Key('admin_approve_artist_${artist.userId}'),
                            onPressed: () async {
                              final prev = artist;
                              final updated = widget.adminService.setArtistApproved(
                                actorId: widget.actorId,
                                techId: artist.userId,
                                isApproved: true,
                              );
                              setState(() {});
                              if (widget.onSyncWrite != null) {
                                await widget.onSyncWrite!(
                                  persist: widget.onSaveArtist != null
                                      ? () => widget.onSaveArtist!(updated)
                                      : null,
                                  successMessage:
                                      'Approved ${updated.displayName}.',
                                  onFailureRollback: () {
                                    widget.adminService.upsertArtist(
                                      actorId: widget.actorId,
                                      artist: prev,
                                    );
                                  },
                                );
                              }
                            },
                            child: const Text('Approve'),
                          ),
                        if (canApprove)
                          OutlinedButton(
                            key: Key('admin_suspend_artist_${artist.userId}'),
                            onPressed: () async {
                              final nextSuspended = !artist.isSuspended;
                              final confirmed =
                                  await AdminInspectorDrawer.confirmAction(
                                context: context,
                                title: nextSuspended
                                    ? 'Suspend ${artist.displayName}?'
                                    : 'Reactivate ${artist.displayName}?',
                                message: nextSuspended
                                    ? 'Suspending ${artist.displayName} pauses their bookings and removes their looks from client discovery.'
                                    : 'Reactivating ${artist.displayName} restores their active artist access.',
                                confirmLabel:
                                    nextSuspended ? 'Suspend' : 'Reactivate',
                                isDestructive: nextSuspended,
                              );
                              if (!confirmed || !mounted) return;

                              final updated =
                                  widget.adminService.setArtistSuspended(
                                actorId: widget.actorId,
                                techId: artist.userId,
                                isSuspended: nextSuspended,
                              );
                              setState(() {});
                              void rollback() {
                                widget.adminService.setArtistSuspended(
                                  actorId: widget.actorId,
                                  techId: artist.userId,
                                  isSuspended: !nextSuspended,
                                );
                              }

                              final msg = nextSuspended
                                  ? 'Suspended ${updated.displayName}.'
                                  : 'Reactivated ${updated.displayName}.';
                              if (widget.onSyncWrite != null) {
                                await widget.onSyncWrite!(
                                  persist: widget.onUpdateArtistSuspension != null
                                      ? () => widget.onUpdateArtistSuspension!(
                                            userId: updated.userId,
                                            isSuspended: nextSuspended,
                                          )
                                      : null,
                                  successMessage: msg,
                                  onFailureRollback: rollback,
                                );
                              } else if (widget.onUpdateArtistSuspension != null) {
                                final res =
                                    await widget.onUpdateArtistSuspension!(
                                  userId: updated.userId,
                                  isSuspended: nextSuspended,
                                );
                                if (!res.success) {
                                  rollback();
                                  if (mounted) setState(() {});
                                  widget.onNotifyFeedback?.call(
                                    res.errorMessage ??
                                        'Could not update artist status.',
                                    isError: true,
                                  );
                                  return;
                                }
                                widget.onNotifyFeedback?.call(msg);
                              } else {
                                widget.onNotifyFeedback?.call(msg);
                              }
                            },
                            child: Text(
                              artist.isSuspended ? 'Reactivate' : 'Suspend',
                            ),
                          ),
                        if (canAwardPro)
                          OutlinedButton.icon(
                            key: Key('admin_audition_artist_${artist.userId}'),
                            onPressed: () => _openAuditionInspector(artist),
                            icon: const Icon(Icons.verified_outlined, size: 16),
                            label: const Text('12-Pt Rubric'),
                          ),
                        if (canAwardPro)
                          OutlinedButton(
                            key: Key('admin_tier_override_${artist.userId}'),
                            onPressed: () => _openTierOverrideInspector(artist),
                            child: const Text('Tier Override'),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
        if (auditions.isNotEmpty) ...<Widget>[
          const SizedBox(height: 16),
          Text(
            'Certified Pro Auditions (${auditions.length})',
            style: textTheme.headlineMedium,
          ),
          const SizedBox(height: 10),
          for (final aud in auditions.reversed)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: AdminSurfaceCard(
                key: Key('admin_audition_record_${aud.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            'Artist ${aud.techId} • ${aud.averageScore.toStringAsFixed(0)}/12 (${aud.evaluatedSetCount} sets)',
                            style: textTheme.titleSmall,
                          ),
                        ),
                        AdminStatusPill(
                          label: aud.passed ? 'PASSED' : 'RETRY +14D',
                          background: aud.passed
                              ? BrandConfig.sageSoft
                              : BrandConfig.errorSoft,
                        ),
                      ],
                    ),
                    if (!aud.passed &&
                        aud.computedResubmissionEligibleAtIso != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'Resubmission eligible: ${aud.computedResubmissionEligibleAtIso}',
                        style: textTheme.bodySmall,
                      ),
                    ],
                  ],
                ),
              ),
            ),
        ],
        const SizedBox(height: 16),
        Text(
          'Location Move Requests (${moveRequests.length})',
          style: textTheme.headlineMedium,
        ),
        const SizedBox(height: 10),
        if (moveRequests.isEmpty)
          AdminSurfaceCard(
            child: Text(
              'No artist location move requests in the queue.',
              style: textTheme.bodySmall,
            ),
          )
        else
          for (final req in moveRequests)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AdminSurfaceCard(
                key: Key('admin_move_card_${req.id}'),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Row(
                      children: <Widget>[
                        Expanded(
                          child: Text(
                            '${req.techName} (${req.city})',
                            style: textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        AdminStatusPill(
                          label: req.status.toUpperCase(),
                          background: req.status == 'approved'
                              ? BrandConfig.sageSoft
                              : (req.status == 'declined'
                                  ? BrandConfig.errorSoft
                                  : BrandConfig.blushSoft),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Move from ${req.fromVenueName} to ${req.toVenueName}',
                      style: textTheme.bodySmall,
                    ),
                    if (req.reason != null && req.reason!.isNotEmpty) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(req.reason!, style: textTheme.bodySmall),
                    ],
                    if (req.status == 'pending' && canApprove) ...<Widget>[
                      const SizedBox(height: 10),
                      Row(
                        children: <Widget>[
                          Expanded(
                            child: OutlinedButton(
                              key: Key('admin_move_decline_${req.id}'),
                              onPressed: () =>
                                  _handleResolveMove(req, approved: false),
                              child: const Text('Decline'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: ElevatedButton(
                              key: Key('admin_move_approve_${req.id}'),
                              onPressed: () =>
                                  _handleResolveMove(req, approved: true),
                              child: const Text('Approve'),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
      ],
    );
  }
}

class _ArtistInspectorForm extends StatefulWidget {
  const _ArtistInspectorForm({
    required this.existing,
    required this.venues,
    required this.onSave,
    required this.onCancel,
  });

  final TechProfile? existing;
  final List<CommercialVenue> venues;
  final Future<void> Function(TechProfile profile) onSave;
  final VoidCallback onCancel;

  @override
  State<_ArtistInspectorForm> createState() => _ArtistInspectorFormState();
}

class _ArtistInspectorFormState extends State<_ArtistInspectorForm> {
  late final TextEditingController _userIdCtrl;
  late final TextEditingController _nameCtrl;
  late final TextEditingController _bioCtrl;
  late final TextEditingController _manualStudioCtrl;
  late String _city;
  late TechTierBadge _tier;
  late bool _isApproved;
  late String _studioId;
  String? _inlineError;

  bool get _isNew => widget.existing == null;

  List<CommercialVenue> _cityVenues(String c) {
    final matching = widget.venues.where((v) => v.city == c).toList();
    return matching.isNotEmpty ? matching : widget.venues;
  }

  @override
  void initState() {
    super.initState();
    final existing = widget.existing;
    _userIdCtrl = TextEditingController(
      text: existing?.userId ?? 'tech_${DateTime.now().millisecondsSinceEpoch}',
    );
    _nameCtrl = TextEditingController(text: existing?.displayName ?? '');
    _bioCtrl = TextEditingController(text: existing?.bio ?? '');
    _city = existing?.city ?? 'CPT';
    _tier = existing?.tierBadge ?? TechTierBadge.rising;
    _isApproved = existing?.isApproved ?? true;

    final available = _cityVenues(_city);
    _studioId = existing?.verifiedStudioId ??
        (available.isNotEmpty ? available.first.id : '');
    if (available.isNotEmpty && !available.any((v) => v.id == _studioId)) {
      _studioId = available.first.id;
    }
    _manualStudioCtrl = TextEditingController(text: _studioId);
  }

  @override
  void dispose() {
    _userIdCtrl.dispose();
    _nameCtrl.dispose();
    _bioCtrl.dispose();
    _manualStudioCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final availableVenues = _cityVenues(_city);
    final existing = widget.existing;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        TextField(
          key: const Key('admin_artist_userid_input'),
          controller: _userIdCtrl,
          enabled: _isNew,
          decoration: const InputDecoration(
            labelText: 'Artist User ID',
            hintText: 'e.g. uid_nadia_01',
          ),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_artist_name_input'),
          controller: _nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Display Name',
            hintText: 'e.g. Nadia Jacobs',
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: <Widget>[
            for (final c in const <String>['CPT', 'JHB'])
              ChoiceChip(
                label: Text(c),
                selected: _city == c,
                onSelected: (_) {
                  setState(() {
                    _city = c;
                    final nextVenues = _cityVenues(c);
                    if (nextVenues.isNotEmpty) {
                      _studioId = nextVenues.first.id;
                      _manualStudioCtrl.text = _studioId;
                    }
                  });
                },
              ),
          ],
        ),
        const SizedBox(height: 10),
        if (availableVenues.isNotEmpty)
          DropdownButtonFormField<String>(
            key: const Key('admin_artist_studio_dropdown'),
            initialValue: availableVenues.any((v) => v.id == _studioId)
                ? _studioId
                : availableVenues.first.id,
            isExpanded: true,
            decoration: const InputDecoration(
              labelText: 'Commercial Studio / Partner Salon',
            ),
            items: <DropdownMenuItem<String>>[
              for (final v in availableVenues)
                DropdownMenuItem<String>(
                  value: v.id,
                  child: Text(
                    '${v.name} (${v.city})',
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
            onChanged: (val) {
              if (val != null) {
                setState(() {
                  _studioId = val;
                  _manualStudioCtrl.text = val;
                });
              }
            },
          )
        else
          TextField(
            key: const Key('admin_artist_studio_input'),
            controller: _manualStudioCtrl,
            decoration: const InputDecoration(
              labelText: 'Verified Studio ID',
              hintText: 'venue_cpt_seapoint_01',
            ),
          ),
        const SizedBox(height: 10),
        DropdownButtonFormField<TechTierBadge>(
          key: const Key('admin_artist_tier_dropdown'),
          initialValue: _tier,
          decoration: const InputDecoration(labelText: 'Merit Tier'),
          items: <DropdownMenuItem<TechTierBadge>>[
            for (final t in TechTierBadge.values)
              DropdownMenuItem<TechTierBadge>(
                value: t,
                child: Text(t.label),
              ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _tier = val);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_artist_bio_input'),
          controller: _bioCtrl,
          maxLines: 2,
          decoration: const InputDecoration(
            labelText: 'Bio',
            hintText: 'Structured BIAB and micro French specialist',
          ),
        ),
        const SizedBox(height: 8),
        SwitchListTile.adaptive(
          contentPadding: EdgeInsets.zero,
          activeTrackColor: BrandConfig.roseDark,
          title: const Text('Approved to accept bookings'),
          value: _isApproved,
          onChanged: (val) => setState(() => _isApproved = val),
        ),
        if (_inlineError != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _inlineError!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: BrandConfig.errorTerracotta,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                onPressed: widget.onCancel,
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                key: const Key('admin_artist_save_button'),
                onPressed: () {
                  final cleanId = _userIdCtrl.text.trim();
                  final cleanName = _nameCtrl.text.trim();
                  final chosenStudio = availableVenues.isNotEmpty
                      ? _studioId
                      : _manualStudioCtrl.text.trim();
                  if (cleanId.isEmpty ||
                      cleanName.isEmpty ||
                      chosenStudio.isEmpty) {
                    setState(() {
                      _inlineError =
                          'User ID, display name, and a commercial studio are required.';
                    });
                    return;
                  }
                  try {
                    final profile = TechProfile(
                      userId: cleanId,
                      displayName: cleanName,
                      tierBadge: _tier,
                      verifiedStudioId: chosenStudio,
                      city: _city,
                      preferredVenueIds: <String>[chosenStudio],
                      bio: _bioCtrl.text.trim(),
                      pendingStoreCreditZar:
                          existing?.pendingStoreCreditZar ?? 0,
                      rating: existing?.rating ?? 5.0,
                      completedBookingsCount:
                          existing?.completedBookingsCount ?? 0,
                      cancellationsLast90Days:
                          existing?.cancellationsLast90Days ?? 0,
                      adminTierOverride: existing?.adminTierOverride,
                      adminTierOverrideReason:
                          existing?.adminTierOverrideReason,
                      isApproved: _isApproved,
                      isSuspended: existing?.isSuspended ?? false,
                    );
                    widget.onSave(profile);
                  } catch (e) {
                    setState(() => _inlineError = e.toString());
                  }
                },
                child: const Text('Save Artist'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _TierOverrideInspectorForm extends StatefulWidget {
  const _TierOverrideInspectorForm({
    required this.artist,
    required this.onSubmit,
    required this.onCancel,
  });

  final TechProfile artist;
  final Future<void> Function(TechTierBadge tier, String reason) onSubmit;
  final VoidCallback onCancel;

  @override
  State<_TierOverrideInspectorForm> createState() =>
      _TierOverrideInspectorFormState();
}

class _TierOverrideInspectorFormState
    extends State<_TierOverrideInspectorForm> {
  late TechTierBadge _selectedTier;
  late final TextEditingController _reasonCtrl;
  String? _inlineError;

  @override
  void initState() {
    super.initState();
    _selectedTier = widget.artist.tierBadge;
    _reasonCtrl = TextEditingController(
      text: widget.artist.adminTierOverrideReason ?? '',
    );
  }

  @override
  void dispose() {
    _reasonCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        DropdownButtonFormField<TechTierBadge>(
          key: const Key('admin_tier_override_dropdown'),
          initialValue: _selectedTier,
          decoration: const InputDecoration(labelText: 'New Tier'),
          items: <DropdownMenuItem<TechTierBadge>>[
            for (final t in TechTierBadge.values)
              DropdownMenuItem<TechTierBadge>(
                value: t,
                child: Text(t.label),
              ),
          ],
          onChanged: (val) {
            if (val != null) setState(() => _selectedTier = val);
          },
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('admin_tier_override_reason_input'),
          controller: _reasonCtrl,
          maxLines: 3,
          decoration: const InputDecoration(
            labelText: 'Override Reason',
            hintText: 'Audition passed with Aqeelah in Cape Town',
          ),
        ),
        if (_inlineError != null) ...<Widget>[
          const SizedBox(height: 8),
          Text(
            _inlineError!,
            style: Theme.of(context).textTheme.bodySmall?.copyWith(
                  color: BrandConfig.errorTerracotta,
                  fontWeight: FontWeight.w700,
                ),
          ),
        ],
        const SizedBox(height: 14),
        Row(
          children: <Widget>[
            Expanded(
              child: OutlinedButton(
                onPressed: widget.onCancel,
                child: const Text('Cancel'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              flex: 2,
              child: ElevatedButton(
                key: const Key('admin_tier_override_save_button'),
                onPressed: () {
                  final reason = _reasonCtrl.text.trim();
                  if (reason.isEmpty) {
                    setState(() {
                      _inlineError = 'A reason is required for tier override.';
                    });
                    return;
                  }
                  widget.onSubmit(_selectedTier, reason);
                },
                child: const Text('Apply Tier'),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
