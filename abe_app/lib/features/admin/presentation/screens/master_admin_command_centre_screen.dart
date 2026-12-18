import 'package:material_ui/material_ui.dart';

import '../../../../core/services/firebase_backend_service.dart';
import '../../../auth/domain/models/tech_profile.dart';
import '../../../disputes/domain/models/dispute_and_audit_models.dart';
import '../../../disputes/domain/services/dispute_resolution_service.dart';
import '../../../venue/domain/models/commercial_venue.dart';
import '../../../wallet/domain/models/wallet_ledger_models.dart';
import '../../data/admin_firestore_repository.dart';
import '../../domain/services/admin_command_service.dart';
import '../admin_shell_scaffold.dart';

/// Thin compatibility entrypoint for Rio & Aqeelah's 6-Workspace Admin Studio.
///
/// Preserves constructor compatibility for `main.dart` and `widget_test.dart`
/// while delegating all UI & responsive layout to [AdminShellScaffold].
class MasterAdminCommandCentreScreen extends StatelessWidget {
  const MasterAdminCommandCentreScreen({
    super.key,
    required this.actorId,
    required this.adminService,
    this.actorUacGroup,
    this.disputeService,
    this.repository,
    this.onBack,
    @Deprecated('Retired in Wave 1 #16; Disputes live in Workspace 5.')
    this.onOpenDisputeQueue,
    this.onToggleGlobalDemoMode,
    this.onSaveArtist,
    this.onUpdateArtistSuspension,
    this.onResolveLocationMove,
    this.onSaveVenue,
    this.onSaveCoupon,
    this.onSetCouponActive,
    this.onResolveDispute,
    this.onAuditLog,
    this.onSignOut,
    this.appBarActions,
  });

  final String actorId;
  final AdminCommandService adminService;
  final String? actorUacGroup;
  final DisputeResolutionService? disputeService;
  final AdminFirestoreRepository? repository;
  final VoidCallback? onBack;
  final VoidCallback? onOpenDisputeQueue;
  final Future<FirebaseWriteResult> Function(bool enabled)?
      onToggleGlobalDemoMode;
  final Future<FirebaseWriteResult> Function(TechProfile artist)? onSaveArtist;
  final Future<FirebaseWriteResult> Function({
    required String userId,
    required bool isSuspended,
  })? onUpdateArtistSuspension;
  final Future<FirebaseWriteResult> Function(LocationMoveRequest resolved)?
      onResolveLocationMove;
  final Future<FirebaseWriteResult> Function(CommercialVenue venue)?
      onSaveVenue;
  final Future<FirebaseWriteResult> Function(PromoCouponRecord coupon)?
      onSaveCoupon;
  final Future<FirebaseWriteResult> Function({
    required String voucherId,
    required bool isActive,
  })? onSetCouponActive;
  final Future<FirebaseWriteResult> Function({
    required DisputeTicket ticket,
    required String bookingStatus,
  })? onResolveDispute;
  final Future<void> Function(StaffAuditLog log)? onAuditLog;
  final VoidCallback? onSignOut;
  final List<Widget>? appBarActions;

  @override
  Widget build(BuildContext context) {
    return AdminShellScaffold(
      actorId: actorId,
      actorUacGroup: actorUacGroup,
      adminService: adminService,
      disputeService: disputeService,
      repository: repository,
      onBack: onBack,
      onToggleGlobalDemoMode: onToggleGlobalDemoMode,
      onSaveArtist: onSaveArtist,
      onUpdateArtistSuspension: onUpdateArtistSuspension,
      onResolveLocationMove: onResolveLocationMove,
      onSaveVenue: onSaveVenue,
      onSaveCoupon: onSaveCoupon,
      onSetCouponActive: onSetCouponActive,
      onResolveDispute: onResolveDispute,
      onAuditLog: onAuditLog,
      onSignOut: onSignOut,
      appBarActions: appBarActions,
    );
  }
}
