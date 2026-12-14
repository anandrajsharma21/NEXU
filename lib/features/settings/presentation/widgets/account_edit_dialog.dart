import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/database/models/database_failure.dart';
import '../../../auth/domain/auth_repository.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../auth/presentation/providers/auth_session_provider.dart';
import '../../../workspace/presentation/providers/workspace_repository_provider.dart';

class AccountEditDialog extends ConsumerStatefulWidget {
  const AccountEditDialog({
    super.key, required this.uid, this.displayName,
  });

  final String uid;
  final String? displayName;

  @override
  ConsumerState<AccountEditDialog> createState() => _AccountEditDialogState();
}

class _AccountEditDialogState extends ConsumerState<AccountEditDialog> {
  final _form = GlobalKey<FormState>();
  late final _first = TextEditingController(text: widget.displayName ?? '');
  final _newPassword = TextEditingController();
  bool _saving = false;
  String? _error;

  bool get _password => widget.displayName == null;

  @override
  void dispose() {
    _first.dispose();
    _newPassword.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (_saving || !_form.currentState!.validate()) return;
    if (ref.read(currentUserProvider)?.uid != widget.uid) {
      setState(() => _error = 'Your session changed. Please sign in again.');
      return;
    }
    setState(() { _saving = true; _error = null; });
    try {
      if (_password) {
        await ref.read(authRepositoryProvider).changePassword(
          uid: widget.uid, currentPassword: _first.text,
          newPassword: _newPassword.text,
        );
      } else {
        await ref.read(userProfileRepositoryProvider).updateDisplayName(
          uid: widget.uid, name: _first.text.trim(),
        );
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = switch (error) {
        AuthFailure() => error.message,
        DatabaseFailure() => error.message,
        _ => 'Unable to save. Please try again.',
      });
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_saving,
      child: AlertDialog(
        title: Text(_password ? 'Change password' : 'Edit display name'),
        scrollable: true,
        content: AutofillGroup(
          child: Form(
            key: _form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: _first,
                  enabled: !_saving,
                  obscureText: _password,
                  maxLength: _password ? null : 100,
                  autofillHints: [_password ? AutofillHints.password : AutofillHints.name],
                  decoration: InputDecoration(
                    labelText: _password ? 'Current password' : 'Display name',
                  ),
                  validator: (value) =>
                      value == null || (_password ? value : value.trim()).isEmpty
                      ? 'Required' : null,
                ),
                if (_password)
                  TextFormField(
                    controller: _newPassword,
                    enabled: !_saving,
                    obscureText: true,
                    autofillHints: const [AutofillHints.newPassword],
                    decoration: const InputDecoration(labelText: 'New password'),
                    validator: (value) =>
                        value == null || value.length < 8 ? 'Use at least 8 characters' : null,
                  ),
                if (_error != null)
                  Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error)),
                if (_saving) const LinearProgressIndicator(),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _saving ? null : () => Navigator.of(context).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(onPressed: _saving ? null : _save, child: const Text('Save')),
        ],
      ),
    );
  }
}
