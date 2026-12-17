import 'package:material_ui/material_ui.dart';

import '../../../../core/config/brand_config.dart';
import '../../../../core/services/firebase_backend_service.dart';
import '../../../../core/uac/uac_permission_matrix.dart';
import '../../../../core/utils/input_sanitiser.dart';
import '../../../wallet/domain/models/wallet_ledger_models.dart';
import '../../data/admin_firestore_repository.dart';
import '../../domain/services/admin_command_service.dart';
import '../widgets/admin_inspector_drawer.dart';
import '../widgets/warm_metric_card.dart';

/// Workspace 6: Vouchers, Team & Access
///
/// Combines promo voucher CRUD (`vouchers`), Dynamic UAC group permission matrix
/// (`uac_groups`), Staff & Partner directory (`users`), and immutable `staff_audit_logs`.
class VouchersUacView extends StatefulWidget {
  const VouchersUacView({
    super.key,
    required this.actorId,
    required this.adminService,
    this.cityFilter = 'ALL',
    required this.searchQuery,
    this.repository,
    this.onSaveCoupon,
    this.onSetCouponActive,
    this.onSyncWrite,
    this.onAuditTriggered,
    this.onNotifyFeedback,
  });

  final String actorId;
  final AdminCommandService adminService;
  final String cityFilter;
  final String searchQuery;
  final AdminFirestoreRepository? repository;
  final Future<FirebaseWriteResult> Function(PromoCouponRecord coupon)?
      onSaveCoupon;
  final Future<FirebaseWriteResult> Function({
    required String voucherId,
    required bool isActive,
  })? onSetCouponActive;
  final Future<void> Function({
    required Future<FirebaseWriteResult> Function()? persist,
    required String successMessage,
    VoidCallback? onFailureRollback,
  })? onSyncWrite;
  final VoidCallback? onAuditTriggered;
  final void Function(String message, {bool isError})? onNotifyFeedback;

  @override
  State<VouchersUacView> createState() => _VouchersUacViewState();
}

class _VouchersUacViewState extends State<VouchersUacView> {
  String _selectedGroupId = AbeUacGroupId.supportAgent.code;
  late String _inviteCity;
  VoucherDiscountType _couponDiscountType = VoucherDiscountType.fixedZar;

  @override
  void initState() {
    super.initState();
    _inviteCity = widget.cityFilter == 'JHB' ? 'JHB' : 'CPT';
  }

  @override
  void didUpdateWidget(covariant VouchersUacView oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.cityFilter != widget.cityFilter &&
        (widget.cityFilter == 'CPT' || widget.cityFilter == 'JHB')) {
      _inviteCity = widget.cityFilter;
    }
  }

  final TextEditingController _customGroupNameController =
      TextEditingController();
  final TextEditingController _inviteNameController = TextEditingController();
  final TextEditingController _inviteEmailController = TextEditingController();
  final TextEditingController _couponCodeController = TextEditingController();
  final TextEditingController _couponValueController =
      TextEditingController(text: '100');
  final TextEditingController _couponMinSpendController =
      TextEditingController(text: '250');
  final TextEditingController _couponMaxRedemptionsController =
      TextEditingController(text: '250');

  @override
  void dispose() {
    _customGroupNameController.dispose();
    _inviteNameController.dispose();
    _inviteEmailController.dispose();
    _couponCodeController.dispose();
    _couponValueController.dispose();
    _couponMinSpendController.dispose();
    _couponMaxRedemptionsController.dispose();
    super.dispose();
  }

  bool _can(String key) =>
      widget.adminService.hasActivePermission(widget.actorId, key);

  Future<void> _handleCreateCoupon() async {
    final rawCode = _couponCodeController.text.trim();
    final value = int.tryParse(_couponValueController.text.trim()) ?? 0;
    final minSpend = int.tryParse(_couponMinSpendController.text.trim()) ?? 0;
    final maxRedemptions =
        int.tryParse(_couponMaxRedemptionsController.text.trim()) ?? 0;
    if (rawCode.isEmpty || value <= 0 || maxRedemptions <= 0 || minSpend < 0) {
      widget.onNotifyFeedback?.call(
        'Enter a valid promo code, positive discount, non-negative minimum spend, and max redemptions.',
        isError: true,
      );
      return;
    }
    if (_couponDiscountType == VoucherDiscountType.percentage && value > 100) {
      widget.onNotifyFeedback?.call(
        'Percentage discount cannot exceed 100%.',
        isError: true,
      );
      return;
    }
    try {
      final created = widget.adminService.createSingleUsePromo(
        actorId: widget.actorId,
        id: 'vch_${DateTime.now().millisecondsSinceEpoch}',
        code: rawCode,
        discountType: _couponDiscountType,
        discountValue: value,
        minSpendZar: minSpend,
        maxRedemptions: maxRedemptions,
        issuedForReason: 'admin_campaign',
      );
      _couponCodeController.clear();
      setState(() {});
      final label = created.discountType == VoucherDiscountType.fixedZar
          ? 'R${created.discountValue}'
          : '${created.discountValue}%';
      final msg =
          'Created single-use promo code ${created.code} ($label off, min R${created.minSpendZar}).';
      if (widget.onSyncWrite != null) {
        await widget.onSyncWrite!(
          persist: widget.onSaveCoupon != null
              ? () => widget.onSaveCoupon!(created)
              : null,
          successMessage: msg,
        );
      } else {
        widget.onNotifyFeedback?.call(msg);
      }
    } catch (e) {
      widget.onNotifyFeedback?.call(
        'Could not create promo code: $e',
        isError: true,
      );
    }
  }

  Future<void> _handleCreateCustomGroup() async {
    final name = InputSanitiser.sanitiseText(
      _customGroupNameController.text,
      maxLength: 80,
    );
    if (name.isEmpty) {
      widget.onNotifyFeedback?.call(
        'Enter a name for the custom UAC group.',
        isError: true,
      );
      return;
    }
    final groupId = name.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), '_');
    try {
      final created = widget.adminService.createCustomUacGroup(
        actorId: widget.actorId,
        groupId: groupId,
        displayName: name,
        permissions: const <String>[AbePermissions.disputesView],
      );
      final res = await widget.repository?.saveUacGroup(
        groupId: created.groupId,
        name: created.displayName,
        permissions: widget.adminService.uacMatrix
            .permissionsForGroup(created.groupId)
            .toList(),
      );
      if (res != null && !res.success) {
        widget.adminService.removeCustomUacGroup(created.groupId);
        if (mounted) setState(() {});
        widget.onNotifyFeedback?.call(
          res.errorMessage ?? 'Could not persist UAC group to Firestore.',
          isError: true,
        );
        return;
      }
      widget.onAuditTriggered?.call();
      _customGroupNameController.clear();
      if (mounted) setState(() => _selectedGroupId = created.groupId);
      widget.onNotifyFeedback?.call(
        'Created custom UAC group "${created.displayName}".',
      );
    } catch (_) {
      widget.onNotifyFeedback?.call(
        'Could not create custom UAC group.',
        isError: true,
      );
    }
  }

  Future<void> _handleInviteStaff() async {
    final name = InputSanitiser.sanitiseText(
      _inviteNameController.text,
      maxLength: 80,
    );
    final email = InputSanitiser.sanitiseText(
      _inviteEmailController.text,
      maxLength: 160,
    );
    if (name.isEmpty || email.isEmpty) {
      widget.onNotifyFeedback?.call(
        'Enter staff name and email address.',
        isError: true,
      );
      return;
    }
    try {
      final slug = name
          .toLowerCase()
          .replaceAll(RegExp(r'[^a-z0-9]+'), '_')
          .replaceAll(RegExp(r'^_+|_+$'), '');
      final userId =
          'staff_${slug.isEmpty ? 'member' : slug}_${DateTime.now().millisecondsSinceEpoch}';
      final invited = widget.adminService.inviteStaffMember(
        actorId: widget.actorId,
        userId: userId,
        displayName: name,
        email: email,
        uacGroupId: _selectedGroupId,
        city: _inviteCity,
      );
      final res = await widget.repository?.saveStaffMember(invited);
      if (res != null && !res.success) {
        widget.adminService.removeStaffMember(invited.userId);
        if (mounted) setState(() {});
        widget.onNotifyFeedback?.call(
          res.errorMessage ?? 'Could not save staff directory member.',
          isError: true,
        );
        return;
      }
      widget.onAuditTriggered?.call();
      _inviteNameController.clear();
      _inviteEmailController.clear();
      if (mounted) setState(() {});
      widget.onNotifyFeedback?.call(
        'Invited ${invited.displayName} (${invited.city}) into $_selectedGroupId.',
      );
    } on ArgumentError {
      widget.onNotifyFeedback?.call(
        'Enter a valid staff name and email address.',
        isError: true,
      );
    } catch (_) {
      widget.onNotifyFeedback?.call(
        'Could not invite staff member.',
        isError: true,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final textTheme = Theme.of(context).textTheme;
    final canManageVouchers = _can(AbePermissions.vouchersManage);
    final canManageUac = _can(AbePermissions.uacManageRoles);

    if (!canManageVouchers && !canManageUac) {
      return AdminSurfaceCard(
        borderColor: BrandConfig.errorTerracotta,
        child: Text(
          'Requires vouchers.manage or uac.manage_roles permission.',
          style: textTheme.bodyMedium?.copyWith(color: BrandConfig.espresso),
        ),
      );
    }

    final q = widget.searchQuery.trim().toLowerCase();
    final coupons = widget.adminService.voucherService.allCoupons
        .where(
          (c) =>
              q.isEmpty ||
              c.code.toLowerCase().contains(q) ||
              c.issuedForReason.toLowerCase().contains(q),
        )
        .toList();

    final groups = widget.adminService.groups;
    final staff = widget.adminService.staffMembers.where((m) {
      if (widget.cityFilter != 'ALL' && m.city != widget.cityFilter) {
        return false;
      }
      if (q.isEmpty) return true;
      return m.displayName.toLowerCase().contains(q) ||
          m.email.toLowerCase().contains(q) ||
          m.uacGroupId.toLowerCase().contains(q);
    }).toList();
    final logs = widget.adminService.auditLogs.reversed.toList();
    final activeGroupPerms =
        widget.adminService.uacMatrix.permissionsForGroup(_selectedGroupId);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (canManageVouchers) ...<Widget>[
          Text('Promo Vouchers', style: textTheme.headlineMedium),
          const SizedBox(height: 6),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: BrandConfig.champagneSoft,
              borderRadius: BorderRadius.circular(BrandConfig.inputRadius),
              border: Border.all(color: BrandConfig.champagne),
            ),
            child: Text(
              'Single-use per account (1 use per client, no stacking at checkout). Minimum spend defaults to R250.',
              style: textTheme.bodySmall?.copyWith(
                color: BrandConfig.espresso,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: <Widget>[
              ChoiceChip(
                key: const Key('admin_coupon_type_fixed'),
                label: const Text('Fixed ZAR Off'),
                selected: _couponDiscountType == VoucherDiscountType.fixedZar,
                onSelected: (_) => setState(
                  () => _couponDiscountType = VoucherDiscountType.fixedZar,
                ),
              ),
              ChoiceChip(
                key: const Key('admin_coupon_type_pct'),
                label: const Text('Percentage %'),
                selected: _couponDiscountType == VoucherDiscountType.percentage,
                onSelected: (_) => setState(
                  () => _couponDiscountType = VoucherDiscountType.percentage,
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final codeField = TextField(
                key: const Key('admin_coupon_code_input'),
                controller: _couponCodeController,
                decoration: const InputDecoration(labelText: 'Promo Code'),
              );
              final valueField = TextField(
                key: const Key('admin_coupon_value_input'),
                controller: _couponValueController,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  labelText: _couponDiscountType == VoucherDiscountType.fixedZar
                      ? 'ZAR Off'
                      : '% Off',
                ),
              );
              final minSpendField = TextField(
                key: const Key('admin_coupon_min_spend_input'),
                controller: _couponMinSpendController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Min Spend (ZAR)'),
              );
              final maxUsesField = TextField(
                key: const Key('admin_coupon_max_redemptions_input'),
                controller: _couponMaxRedemptionsController,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Max Uses'),
              );
              final createBtn = ElevatedButton(
                key: const Key('admin_create_coupon_button'),
                onPressed: _handleCreateCoupon,
                child: const Text('Create'),
              );
              if (constraints.maxWidth < 540) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    codeField,
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(child: valueField),
                        const SizedBox(width: 8),
                        Expanded(child: minSpendField),
                        const SizedBox(width: 8),
                        Expanded(child: maxUsesField),
                      ],
                    ),
                    const SizedBox(height: 8),
                    createBtn,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(flex: 2, child: codeField),
                  const SizedBox(width: 8),
                  Expanded(child: valueField),
                  const SizedBox(width: 8),
                  Expanded(child: minSpendField),
                  const SizedBox(width: 8),
                  Expanded(child: maxUsesField),
                  const SizedBox(width: 8),
                  createBtn,
                ],
              );
            },
          ),
          const SizedBox(height: 14),
          if (coupons.isEmpty)
            AdminSurfaceCard(
              child: Text(
                'No promo vouchers created yet.',
                style: textTheme.bodySmall,
              ),
            )
          else
            for (final coupon in coupons)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: AdminSurfaceCard(
                  child: Row(
                    children: <Widget>[
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: <Widget>[
                            Text(coupon.code, style: textTheme.titleSmall),
                            Text(
                              '${coupon.discountType == VoucherDiscountType.fixedZar ? 'R${coupon.discountValue}' : '${coupon.discountValue}%'} off • '
                              'Min R${coupon.minSpendZar} • '
                              '${coupon.perUserLimit} use/account • '
                              'Used ${coupon.currentRedemptions}/${coupon.maxRedemptions}',
                              style: textTheme.bodySmall,
                            ),
                          ],
                        ),
                      ),
                      Semantics(
                        label: 'Toggle promo code ${coupon.code}',
                        toggled: coupon.isActive,
                        child: Switch(
                          key: Key('coupon_active_switch_${coupon.code}'),
                          value: coupon.isActive,
                          onChanged: (next) async {
                            if (!next) {
                              final confirmed =
                                  await AdminInspectorDrawer.confirmAction(
                                context: context,
                                title: 'Deactivate Promo Code?',
                                message:
                                    'Deactivate ${coupon.code} so clients can no longer redeem it at checkout?',
                                confirmLabel: 'Deactivate',
                                isDestructive: true,
                              );
                              if (!confirmed || !mounted) return;
                            }
                            try {
                              final updated = next
                                  ? widget.adminService.toggleCouponActive(
                                      actorId: widget.actorId,
                                      code: coupon.code,
                                      isActive: true,
                                    )
                                  : widget.adminService.revokeCoupon(
                                      actorId: widget.actorId,
                                      code: coupon.code,
                                    );
                              setState(() {});
                              void rollback() {
                                widget.adminService.toggleCouponActive(
                                  actorId: widget.actorId,
                                  code: coupon.code,
                                  isActive: !next,
                                );
                              }

                              final msg =
                                  '${next ? 'Activated' : 'Revoked'} ${updated.code}.';
                              if (widget.onSyncWrite != null) {
                                await widget.onSyncWrite!(
                                  persist: widget.onSetCouponActive != null
                                      ? () => widget.onSetCouponActive!(
                                            voucherId: updated.id,
                                            isActive: next,
                                          )
                                      : null,
                                  successMessage: msg,
                                  onFailureRollback: rollback,
                                );
                              } else if (widget.onSetCouponActive != null) {
                                final res = await widget.onSetCouponActive!(
                                  voucherId: updated.id,
                                  isActive: next,
                                );
                                if (!res.success) {
                                  rollback();
                                  if (mounted) setState(() {});
                                  widget.onNotifyFeedback?.call(
                                    res.errorMessage ??
                                        'Could not update coupon.',
                                    isError: true,
                                  );
                                  return;
                                }
                                widget.onNotifyFeedback?.call(msg);
                              } else {
                                widget.onNotifyFeedback?.call(msg);
                              }
                            } catch (_) {
                              widget.onNotifyFeedback?.call(
                                'Could not update coupon.',
                                isError: true,
                              );
                            }
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          const SizedBox(height: 18),
        ],
        if (canManageUac) ...<Widget>[
          Text('Dynamic UAC Groups & Matrix', style: textTheme.headlineMedium),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              for (final group in groups)
                ChoiceChip(
                  key: Key('uac_group_chip_${group.groupId}'),
                  label: Text(group.displayName),
                  selected: _selectedGroupId == group.groupId,
                  materialTapTargetSize: MaterialTapTargetSize.padded,
                  onSelected: (_) =>
                      setState(() => _selectedGroupId = group.groupId),
                ),
            ],
          ),
          const SizedBox(height: 12),
          AdminSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Permissions for $_selectedGroupId',
                  style: textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: <Widget>[
                    for (final perm in AbePermissions.allKeys)
                      FilterChip(
                        key: Key('perm_toggle_${_selectedGroupId}_$perm'),
                        label: Text(perm),
                        selected: activeGroupPerms.contains(perm),
                        onSelected: (enabled) async {
                          final confirmed =
                              await AdminInspectorDrawer.confirmAction(
                            context: context,
                            title: enabled
                                ? 'Grant UAC Permission?'
                                : 'Revoke UAC Permission?',
                            message:
                                '${enabled ? 'Grant' : 'Revoke'} "$perm" on group "$_selectedGroupId"?',
                            confirmLabel: enabled ? 'Grant' : 'Revoke',
                            isDestructive: !enabled,
                          );
                          if (!confirmed || !mounted) return;

                          try {
                            widget.adminService.toggleGroupPermission(
                              actorId: widget.actorId,
                              groupId: _selectedGroupId,
                              permissionKey: perm,
                              enabled: enabled,
                            );
                            final groupMeta = widget.adminService.groups
                                .firstWhere(
                                  (g) => g.groupId == _selectedGroupId,
                                );
                            final res = await widget.repository?.saveUacGroup(
                              groupId: _selectedGroupId,
                              name: groupMeta.displayName,
                              permissions: widget.adminService.uacMatrix
                                  .permissionsForGroup(_selectedGroupId)
                                  .toList(),
                            );
                            if (res != null && !res.success) {
                              widget.adminService.toggleGroupPermission(
                                actorId: widget.actorId,
                                groupId: _selectedGroupId,
                                permissionKey: perm,
                                enabled: !enabled,
                              );
                              if (mounted) setState(() {});
                              widget.onNotifyFeedback?.call(
                                res.errorMessage ??
                                    'Could not persist UAC group to Firestore.',
                                isError: true,
                              );
                              return;
                            }
                            widget.onAuditTriggered?.call();
                            if (mounted) setState(() {});
                            widget.onNotifyFeedback?.call(
                              '${enabled ? 'Granted' : 'Revoked'} $perm on $_selectedGroupId.',
                            );
                          } catch (_) {
                            widget.onNotifyFeedback?.call(
                              'Access denied or lockout protection triggered.',
                              isError: true,
                            );
                          }
                        },
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          LayoutBuilder(
            builder: (context, constraints) {
              final groupField = TextField(
                key: const Key('admin_custom_group_input'),
                controller: _customGroupNameController,
                decoration: const InputDecoration(
                  labelText: 'New Custom UAC Group Name',
                ),
              );
              final addBtn = ElevatedButton(
                key: const Key('admin_create_uac_group_button'),
                onPressed: _handleCreateCustomGroup,
                child: const Text('Add Group'),
              );
              if (constraints.maxWidth < 460) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    groupField,
                    const SizedBox(height: 8),
                    addBtn,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: groupField),
                  const SizedBox(width: 10),
                  addBtn,
                ],
              );
            },
          ),
          const SizedBox(height: 18),
          Text('Staff & Partner Directory', style: textTheme.headlineMedium),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final nameField = TextField(
                key: const Key('admin_invite_name_input'),
                controller: _inviteNameController,
                decoration: const InputDecoration(labelText: 'Staff Name'),
              );
              final emailField = TextField(
                key: const Key('admin_invite_email_input'),
                controller: _inviteEmailController,
                decoration: const InputDecoration(labelText: 'Staff Email'),
              );
              final cityField = DropdownButtonFormField<String>(
                key: const Key('admin_invite_city_dropdown'),
                initialValue: _inviteCity,
                isExpanded: true,
                decoration: const InputDecoration(labelText: 'City'),
                items: const <DropdownMenuItem<String>>[
                  DropdownMenuItem(value: 'CPT', child: Text('CPT')),
                  DropdownMenuItem(value: 'JHB', child: Text('JHB')),
                ],
                onChanged: (val) {
                  if (val != null) setState(() => _inviteCity = val);
                },
              );
              final inviteBtn = ElevatedButton(
                key: const Key('admin_invite_staff_button'),
                onPressed: _handleInviteStaff,
                child: const Text('Invite'),
              );
              if (constraints.maxWidth < 580) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: <Widget>[
                    nameField,
                    const SizedBox(height: 8),
                    Row(
                      children: <Widget>[
                        Expanded(flex: 2, child: emailField),
                        const SizedBox(width: 8),
                        Expanded(child: cityField),
                      ],
                    ),
                    const SizedBox(height: 8),
                    inviteBtn,
                  ],
                );
              }
              return Row(
                children: <Widget>[
                  Expanded(child: nameField),
                  const SizedBox(width: 8),
                  Expanded(child: emailField),
                  const SizedBox(width: 8),
                  SizedBox(width: 128, child: cityField),
                  const SizedBox(width: 8),
                  inviteBtn,
                ],
              );
            },
          ),
          const SizedBox(height: 12),
          for (final member in staff)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: AdminSurfaceCard(
                borderColor: member.isActive
                    ? BrandConfig.borderWarm
                    : BrandConfig.errorTerracotta,
                child: Row(
                  children: <Widget>[
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(member.displayName, style: textTheme.titleSmall),
                          Text(
                            '${member.uacGroupId} • ${member.city} • ${member.email} • ${member.isActive ? 'Active' : 'Revoked'}',
                            style: textTheme.bodySmall,
                          ),
                        ],
                      ),
                    ),
                    if (member.isActive && member.userId != widget.actorId)
                      OutlinedButton(
                        key: Key('revoke_staff_${member.userId}'),
                        onPressed: () async {
                          final confirmed =
                              await AdminInspectorDrawer.confirmAction(
                            context: context,
                            title: 'Revoke Staff Access?',
                            message:
                                'Immediately revoke admin/staff permissions for ${member.displayName} (${member.uacGroupId})?',
                            confirmLabel: 'Revoke Access',
                            isDestructive: true,
                          );
                          if (!confirmed || !mounted) return;

                          try {
                            final updated =
                                widget.adminService.revokeStaffAccess(
                              actorId: widget.actorId,
                              targetUserId: member.userId,
                            );
                            final res =
                                await widget.repository?.saveStaffMember(updated);
                            if (res != null && !res.success) {
                              widget.adminService.ensureStaffMember(
                                userId: member.userId,
                                displayName: member.displayName,
                                email: member.email,
                                uacGroupId: member.uacGroupId,
                                city: member.city,
                                isActive: member.isActive,
                              );
                              if (mounted) setState(() {});
                              widget.onNotifyFeedback?.call(
                                res.errorMessage ??
                                    'Could not save staff directory member.',
                                isError: true,
                              );
                              return;
                            }
                            widget.onAuditTriggered?.call();
                            if (mounted) setState(() {});
                            widget.onNotifyFeedback?.call(
                              'Revoked access for ${member.displayName}.',
                            );
                          } catch (_) {
                            widget.onNotifyFeedback?.call(
                              'Could not revoke access.',
                              isError: true,
                            );
                          }
                        },
                        child: const Text('Revoke'),
                      ),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 18),
          Text('Immutable Staff Audit Log', style: textTheme.headlineMedium),
          const SizedBox(height: 8),
          if (logs.isEmpty)
            Text(
              'No administrative actions logged yet.',
              style: textTheme.bodyMedium,
            )
          else
            for (final log in logs.take(15))
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: AdminSurfaceCard(
                  padding: const EdgeInsets.all(12),
                  child: Text(
                    '${log.action} • target: ${log.targetId} • by ${log.actorId}',
                    style: textTheme.bodySmall?.copyWith(
                      color: BrandConfig.espresso,
                    ),
                  ),
                ),
              ),
        ],
      ],
    );
  }
}
