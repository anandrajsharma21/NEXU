import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/security/app_permission.dart';
import '../../../../core/services/firebase_callable_client.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/models/membership_status.dart';
import '../../domain/models/organization_role.dart';
import '../providers/workspace_provider.dart';
import '../widgets/workspace_invitation_button.dart';

final workspaceMemberClientProvider = Provider((_) => FirebaseCallableClient());

typedef _MemberPage = ({String workspace, String user, String? after});

final _members = FutureProvider.autoDispose.family<Map, _MemberPage>((
  ref,
  key,
) async {
  final active = ref.watch(currentWorkspaceProvider);
  if (active?.organizationId != key.workspace ||
      active?.member.userId != key.user ||
      !ref.watch(hasPermissionProvider(AppPermission.viewMembers))) {
    throw StateError('Workspace changed.');
  }
  return await ref.watch(workspaceMemberClientProvider).call(
    'workspaceListMembers',
    {'organizationId': key.workspace, 'after': key.after},
  ) as Map;
});

class WorkspaceMembersScreen extends ConsumerWidget {
  const WorkspaceMembersScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(currentWorkspaceProvider);
    final allowed = ref.watch(hasPermissionProvider(AppPermission.viewMembers));
    return Scaffold(
      appBar: AppBar(title: const Text('Workspace members')),
      body: active == null || !allowed
          ? const Center(child: Text('Member access is required.'))
          : _Members(
              key: ValueKey((active.organizationId, active.member.userId)),
              workspace: active.organizationId,
              user: active.member.userId,
              isOwner: active.member.isOwner,
            ),
    );
  }
}

class _Members extends ConsumerStatefulWidget {
  const _Members({
    super.key,
    required this.workspace,
    required this.user,
    required this.isOwner,
  });
  final String workspace;
  final String user;
  final bool isOwner;

  @override
  ConsumerState<_Members> createState() => _MembersState();
}

class _MembersState extends ConsumerState<_Members> {
  final _cursors = <String?>[null];
  bool _saving = false;
  _MemberPage get _page =>
      (workspace: widget.workspace, user: widget.user, after: _cursors.last);

  Future<void> _edit(Map record) async {
    final previousRole = OrganizationRole.fromValue(record['role'] as String);
    final previousStatus = MembershipStatus.fromValue(
      record['status'] as String,
    );
    var role = previousRole;
    var suspended = previousStatus == MembershipStatus.suspended;
    final mayEdit = ref.read(
      hasPermissionProvider(AppPermission.editMemberRoles),
    );
    final maySuspend = ref.read(
      hasPermissionProvider(AppPermission.suspendMembers),
    );
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          scrollable: true,
          title: const Text('Edit member access'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Text(record['name'] as String),
              const SizedBox(height: 12),
              if (mayEdit)
                DropdownButtonFormField<OrganizationRole>(
                  initialValue: role,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Role'),
                  items: [
                    for (final value in [
                      if (widget.isOwner) OrganizationRole.admin,
                      OrganizationRole.manager,
                      OrganizationRole.employee,
                    ])
                      DropdownMenuItem(value: value, child: Text(value.label)),
                  ],
                  onChanged: (value) => update(() => role = value!),
                ),
              if (maySuspend)
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Suspend access'),
                  subtitle: const Text(
                    'Suspended members lose access to this workspace.',
                  ),
                  value: suspended,
                  onChanged: (value) => update(() => suspended = value),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialog, true),
              child: const Text('Save access'),
            ),
          ],
        ),
      ),
    );
    if (!mounted || confirmed != true || _saving) return;
    final status = suspended
        ? MembershipStatus.suspended
        : MembershipStatus.active;
    if ((role != previousRole &&
            !ref.read(hasPermissionProvider(AppPermission.editMemberRoles))) ||
        (status != previousStatus &&
            !ref.read(hasPermissionProvider(AppPermission.suspendMembers)))) {
      return;
    }
    await _save(record, role, status);
  }

  Future<void> _remove(Map record) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: 'Remove member?',
      message:
          '${record['name']} will lose access. They will need a new invitation to rejoin.',
      confirmLabel: 'Remove member',
      isDanger: true,
    );
    if (!mounted ||
        !confirmed ||
        !ref.read(hasPermissionProvider(AppPermission.removeMembers))) {
      return;
    }
    await _save(
      record,
      OrganizationRole.fromValue(record['role'] as String),
      MembershipStatus.removed,
    );
  }

  Future<void> _save(
    Map record,
    OrganizationRole role,
    MembershipStatus status,
  ) async {
    final active = ref.read(currentWorkspaceProvider);
    if (_saving ||
        active?.organizationId != widget.workspace ||
        active?.member.userId != widget.user) {
      return;
    }
    final page = _page;
    setState(() => _saving = true);
    String message;
    try {
      await ref.read(workspaceMemberClientProvider).call(
        'workspaceUpdateMember',
        {
          'organizationId': widget.workspace,
          'memberId': record['id'],
          'role': role.value,
          'status': status.value,
          'revision': record['revision'],
        },
      );
      message = status == MembershipStatus.removed
          ? 'Member removed.'
          : 'Member access saved.';
    } on FirebaseFunctionsException catch (error) {
      message = error.code == 'failed-precondition'
          ? 'Member access changed. Check the refreshed entry.'
          : 'Could not confirm the change. Check the refreshed entry.';
    } catch (_) {
      message = 'Could not confirm the change. Check the refreshed entry.';
    }
    if (mounted) {
      ref.invalidate(_members(page));
      setState(() => _saving = false);
      AppSnackbar.info(context, message);
    }
  }

  Future<void> _ownership({
    required String title,
    required String description,
    required String action,
    required AppPermission permission,
    required String callable,
    required Map<String, Object?> payload,
    required String success,
  }) async {
    final confirmed = await AppDialog.confirm(
      context,
      title: title,
      message: description,
      confirmLabel: action,
    );
    if (!mounted ||
        !confirmed ||
        _saving ||
        !ref.read(hasPermissionProvider(permission))) {
      return;
    }
    final active = ref.read(currentWorkspaceProvider);
    if (active?.organizationId != widget.workspace ||
        active?.member.userId != widget.user) {
      return;
    }
    final page = _page;
    setState(() => _saving = true);
    try {
      await ref.read(workspaceMemberClientProvider).call(callable, {
        'organizationId': widget.workspace,
        ...payload,
      });
      if (mounted) AppSnackbar.success(context, success);
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        AppSnackbar.error(
          context,
          error.message ?? 'Ownership action unavailable.',
        );
      }
    } catch (_) {
      if (mounted) AppSnackbar.error(context, 'Ownership status unavailable.');
    } finally {
      if (mounted) {
        setState(() => _saving = false);
        ref.invalidate(_members(page));
      }
    }
  }

  Widget _ownershipOffer(Map offer) {
    final sent = offer['direction'] == 'sent';
    final ownerChange = offer['id'] as String;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(sent ? 'Ownership offer sent' : 'Ownership offered to you'),
          Text(
            sent ? 'The selected admin can accept within 24 hours.' : 'Accepting makes you the workspace owner. The current owner becomes an admin.',
          ),
          Wrap(
            children: [
              if (!sent)
                TextButton(
                  onPressed: _saving
                      ? null
                      : () => _ownership(
                          title: 'Accept ownership?',
                          description: 'You become the workspace owner and the current owner becomes an admin.',
                          action: 'Accept ownership',
                          permission: AppPermission.viewMembers,
                          callable: 'workspaceResolveOwnership',
                          payload: {
                            'offerId': ownerChange,
                            'decision': 'accept',
                          },
                          success: 'Workspace ownership accepted.',
                        ),
                  child: const Text('Accept ownership'),
                ),
              TextButton(
                onPressed: _saving
                    ? null
                    : () => _ownership(
                        title: sent
                            ? 'Cancel ownership offer?'
                            : 'Decline ownership?',
                        description: 'The current workspace ownership will stay in place.',
                        action: sent ? 'Cancel offer' : 'Decline offer',
                        permission: sent
                            ? AppPermission.transferOwnership
                            : AppPermission.viewMembers,
                        callable: 'workspaceResolveOwnership',
                        payload: {
                          'offerId': ownerChange,
                          'decision': sent ? 'cancel' : 'decline',
                        },
                        success: sent
                            ? 'Ownership offer cancelled.'
                            : 'Ownership offer declined.',
                      ),
                child: Text(sent ? 'Cancel offer' : 'Decline offer'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final provider = _members(_page);
    final canEdit =
        ref.watch(hasPermissionProvider(AppPermission.editMemberRoles)) ||
        ref.watch(hasPermissionProvider(AppPermission.suspendMembers));
    final canRemove = ref.watch(
      hasPermissionProvider(AppPermission.removeMembers),
    );
    final canTransfer = ref.watch(
      hasPermissionProvider(AppPermission.transferOwnership),
    );
    final data = ref.watch(provider);
    return AppPage(
      maxWidth: 880,
      slivers: [
        const SliverToBoxAdapter(
          child: WorkspaceInvitationButton(create: true),
        ),
        data.when(
          loading: () =>
              const SliverToBoxAdapter(child: LinearProgressIndicator()),
          error: (_, _) => SliverToBoxAdapter(
            child: AppErrorState(
              title: 'Members unavailable',
              onRetry: () => ref.invalidate(provider),
            ),
          ),
          data: (result) {
            final rows = (result['members'] as List).cast<Map>();
            final offer = result['ownershipOffer'] as Map?;
            return SliverList.list(
              children: [
                if (offer != null) _ownershipOffer(offer),
                if (rows.isEmpty)
                  const ListTile(title: Text('No members on this page')),
                for (final record in rows)
                  AppDirectoryCard(
                    name: record['name'] as String,
                    details: [
                      OrganizationRole.fromValue(record['role'] as String)
                          .label,
                      MembershipStatus.fromValue(record['status'] as String)
                          .label,
                    ],
                    onOpen: null,
                    onEdit: record['canManage'] == true && canEdit && !_saving
                        ? () => _edit(record)
                        : null,
                    onArchive:
                        record['canManage'] == true && canRemove && !_saving
                        ? () => _remove(record)
                        : null,
                    archiveLabel: 'Remove member',
                  ),
                if (canTransfer && offer == null)
                  for (final record in rows)
                    if (record['role'] == OrganizationRole.admin.value &&
                        record['status'] == MembershipStatus.active.value)
                      Align(
                        alignment: AlignmentDirectional.centerStart,
                        child: TextButton(
                          onPressed: _saving
                              ? null
                              : () => _ownership(
                                  title: 'Offer workspace ownership?',
                                  description:
                                      '${record['name']} can accept the offer within 24 hours. You become an admin when they accept.',
                                  action: 'Send ownership offer',
                                  permission: AppPermission.transferOwnership,
                                  callable: 'workspaceOfferOwnership',
                                  payload: {
                                    'memberId': record['id'],
                                    'revision': record['revision'],
                                  },
                                  success: 'Ownership offer sent.',
                                ),
                          child: Text('Offer ownership to ${record['name']}'),
                        ),
                      ),
                Wrap(
                  children: [
                    TextButton(
                      onPressed: _saving
                          ? null
                          : () => ref.invalidate(provider),
                      child: const Text('Refresh members'),
                    ),
                    if (_cursors.length > 1)
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() => _cursors.removeLast()),
                        child: const Text('Previous page'),
                      ),
                    if (result['next'] case final String cursor)
                      TextButton(
                        onPressed: _saving
                            ? null
                            : () => setState(() => _cursors.add(cursor)),
                        child: const Text('Next page'),
                      ),
                  ],
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
