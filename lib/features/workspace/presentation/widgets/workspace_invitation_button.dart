import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/security/app_permission.dart';
import '../../../../core/services/firebase_callable_client.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../auth/presentation/providers/auth_session_provider.dart';
import '../../domain/models/organization_role.dart';
import '../providers/workspace_provider.dart';

class WorkspaceInvitationButton extends ConsumerWidget {
  const WorkspaceInvitationButton({super.key, this.create = false});

  final bool create;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final uid = ref.watch(currentUserProvider.select((user) => user?.uid));
    if (uid == null) return const SizedBox.shrink();
    final workspace = create ? ref.watch(currentWorkspaceProvider) : null;
    if (create && (workspace == null ||
        !ref.watch(hasPermissionProvider(AppPermission.inviteMembers)))) {
      return const SizedBox.shrink();
    }
    return OutlinedButton.icon(
      onPressed: () async {
        final message = await showDialog<String>(
          context: context,
          barrierDismissible: false,
          builder: (_) => _InvitationDialog(
            uid: uid, organizationId: workspace?.organizationId,
            owner: workspace?.member.isOwner ?? false,
          ),
        );
        if (message != null && context.mounted) {
          AppSnackbar.success(context, message);
        }
      },
      icon: Icon(create ? Icons.person_add_alt : Icons.login),
      label: Text(create ? 'Invite teammate' : 'Use an invitation code'),
    );
  }
}

class _InvitationDialog extends ConsumerStatefulWidget {
  const _InvitationDialog({
    required this.uid, required this.organizationId, required this.owner,
  });

  final String uid;
  final String? organizationId;
  final bool owner;

  @override
  ConsumerState<_InvitationDialog> createState() => _InvitationDialogState();
}

class _InvitationDialogState extends ConsumerState<_InvitationDialog> {
  final _form = GlobalKey<FormState>();
  final _value = TextEditingController();
  final _client = FirebaseCallableClient();
  OrganizationRole _role = OrganizationRole.employee;
  bool _busy = false;
  String? _code;
  String? _error;

  bool get _create => widget.organizationId != null;

  @override
  void dispose() {
    _value.dispose();
    super.dispose();
  }

  Future<void> _submit({bool accept = true}) async {
    if (_busy || !_form.currentState!.validate()) return;
    final sameUser = ref.read(currentUserProvider)?.uid == widget.uid;
    final sameWorkspace = !_create ||
        (ref.read(currentWorkspaceProvider)?.organizationId == widget.organizationId &&
            ref.read(hasPermissionProvider(AppPermission.inviteMembers)));
    if (!sameUser || !sameWorkspace) {
      setState(() => _error = 'Your workspace or session changed.');
      return;
    }

    setState(() { _busy = true; _error = null; });
    try {
      final value = _value.text.trim();
      if (_create) {
        final reply = await _client.call('workspaceCreateInvitation', {
          'organizationId': widget.organizationId,
          'email': value,
          'role': _role.name,
        });
        if (reply is! Map || reply['code'] is! String) {
          throw const FormatException('Invalid invitation response.');
        }
        if (mounted && ref.read(currentUserProvider)?.uid == widget.uid &&
            ref.read(currentWorkspaceProvider)?.organizationId == widget.organizationId) {
          setState(() => _code = reply['code'] as String);
        }
      } else {
        await _client.call('workspaceRespondToInvitation', {
          'code': value, 'accept': accept,
        });
        if (!mounted) return;
        ref.invalidate(availableWorkspacesProvider);
        Navigator.of(context).pop(accept ? 'Invitation accepted' : 'Invitation declined');
      }
    } on FirebaseFunctionsException catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Unable to confirm the request. Please try again.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = _code;
    return PopScope(
      canPop: !_busy,
      child: AlertDialog(
        title: Text(_create ? 'Invite teammate' : 'Workspace invitation'),
        scrollable: true,
        content: Form(
          key: _form,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (code != null) ...[
                const Text('Share this code with the invited email address. It expires in 7 days.'),
                const SizedBox(height: 10),
                SelectableText(code),
                TextButton.icon(
                  onPressed: () async {
                    await Clipboard.setData(ClipboardData(text: code));
                    if (context.mounted) AppSnackbar.success(context, 'Invitation code copied');
                  },
                  icon: const Icon(Icons.copy_outlined),
                  label: const Text('Copy code'),
                ),
              ] else ...[
                TextFormField(
                  controller: _value,
                  enabled: !_busy,
                  keyboardType: _create ? TextInputType.emailAddress : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: _create ? 'Teammate email' : 'Invitation code',
                  ),
                  validator: (input) {
                    final value = input?.trim() ?? '';
                    if (_create) {
                      return value.contains('@') && value.length <= 254
                          ? null : 'Enter an email address';
                    }
                    return RegExp(r'^[a-zA-Z0-9_-]{32}$').hasMatch(value)
                        ? null : 'Enter the code shared by the business';
                  },
                ),
                if (_create)
                  DropdownButtonFormField<OrganizationRole>(
                    initialValue: _role,
                    decoration: const InputDecoration(labelText: 'Role'),
                    items: [
                      if (widget.owner)
                        const DropdownMenuItem(
                          value: OrganizationRole.admin, child: Text('Administrator'),
                        ),
                      const DropdownMenuItem(
                        value: OrganizationRole.manager, child: Text('Manager'),
                      ),
                      const DropdownMenuItem(
                        value: OrganizationRole.employee, child: Text('Employee'),
                      ),
                    ],
                    onChanged: _busy ? null : (role) => setState(() => _role = role!),
                  ),
              ],
              if (_error != null)
                Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
              if (_busy) const LinearProgressIndicator(),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: _busy ? null : () => Navigator.of(context).pop(),
            child: Text(code == null ? 'Cancel' : 'Done'),
          ),
          if (!_create)
            TextButton(
              onPressed: _busy ? null : () => _submit(accept: false),
              child: const Text('Decline invitation'),
            ),
          if (code == null)
            FilledButton(
              onPressed: _busy ? null : _submit,
              child: Text(_create ? 'Generate code' : 'Accept invitation'),
            ),
        ],
      ),
    );
  }
}
