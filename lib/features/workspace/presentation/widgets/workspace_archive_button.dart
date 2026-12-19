import 'package:cloud_functions/cloud_functions.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/firebase_callable_client.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../../auth/presentation/providers/auth_session_provider.dart';
import '../../domain/models/workspace_access.dart';
import '../providers/workspace_provider.dart';

final workspaceLifecycleClientProvider = Provider(
  (_) => FirebaseCallableClient(),
);

class WorkspaceArchiveButton extends ConsumerWidget {
  const WorkspaceArchiveButton({super.key, this.archive = false});

  final bool archive;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final workspace = archive ? ref.watch(currentWorkspaceProvider) : null;
    if (user == null ||
        !user.emailVerified ||
        (archive &&
            (workspace == null ||
                !workspace.isAccessible ||
                !workspace.isOwner ||
                workspace.member.userId != user.uid))) {
      return const SizedBox.shrink();
    }

    return OutlinedButton.icon(
      onPressed: () => showDialog<void>(
        context: context,
        barrierDismissible: false,
        builder: (_) =>
            _WorkspaceLifecycleDialog(uid: user.uid, workspace: workspace),
      ),
      icon: Icon(archive ? Icons.archive_outlined : Icons.unarchive_outlined),
      label: Text(archive ? 'Archive workspace' : 'Archived workspaces'),
    );
  }
}

typedef _ArchivedWorkspace = ({String id, String name, int revision});

class _WorkspaceLifecycleDialog extends ConsumerStatefulWidget {
  const _WorkspaceLifecycleDialog({required this.uid, this.workspace});

  final String uid;
  final WorkspaceAccess? workspace;

  @override
  ConsumerState<_WorkspaceLifecycleDialog> createState() =>
      _WorkspaceLifecycleDialogState();
}

class _WorkspaceLifecycleDialogState
    extends ConsumerState<_WorkspaceLifecycleDialog> {
  final List<_ArchivedWorkspace> _entries = [];
  String? _next;
  String? _error;
  int? _revision;
  bool _busy = false;

  bool get _archiving => widget.workspace != null;

  bool get _sameUser => ref.read(currentUserProvider)?.uid == widget.uid;

  bool get _sameWorkspace {
    final scope = ref.read(currentWorkspaceProvider);
    return scope != null &&
        scope.organizationId == widget.workspace?.organizationId &&
        scope.isAccessible &&
        scope.isOwner &&
        scope.member.userId == widget.uid;
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({String? after}) async {
    if (_busy || !_sameUser) return;
    setState(() {
      _busy = true;
      _error = null;
      if (_archiving) _revision = null;
    });
    try {
      final client = ref.read(workspaceLifecycleClientProvider);
      if (widget.workspace case final workspace?) {
        final value = await client.call('workspaceLifecycle', {
          'organizationId': workspace.organizationId,
        }) as Map;
        if (!mounted || !_sameUser) return;
        if (value['status'] != 'active') {
          _error = 'This workspace is no longer active.';
        } else {
          _revision = value['revision'] as int;
        }
      } else {
        final value = await client.call('workspaceListArchived', {
          'after': ?after,
        }) as Map;
        if (!mounted || !_sameUser) return;
        final entries = [
          for (final row in (value['entries'] as List).cast<Map>())
            (
              id: row['id'] as String,
              name: row['name'] as String,
              revision: row['revision'] as int,
            ),
        ];
        if (after == null) _entries.clear();
        _entries.addAll(entries);
        _next = value['next'] as String?;
      }
    } on FirebaseFunctionsException catch (error) {
      _error = error.message ?? 'Could not load workspace status.';
    } catch (_) {
      _error = 'Could not load workspace status.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _change(String id, int revision) async {
    if (_busy || !_sameUser || (_archiving && !_sameWorkspace)) return;
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await ref.read(workspaceLifecycleClientProvider).call(
        'workspaceSetArchived',
        {'organizationId': id, 'revision': revision, 'archived': _archiving},
      );
      if (!mounted || !_sameUser) return;
      final navigator = Navigator.of(context);
      ref.invalidate(availableWorkspacesProvider);
      navigator.pop();
    } on FirebaseFunctionsException catch (error) {
      _error = error.message ?? 'Could not confirm the change.';
      if (error.code == 'aborted') _revision = null;
    } catch (_) {
      _error = 'Could not confirm the change. Try again.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppFormDialog(
    title: _archiving ? 'Archive workspace?' : 'Archived workspaces',
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!_archiving) ...[
          const Text('Restoring a workspace reopens it to its active members.'),
          const SizedBox(height: 12),
        ],
        if (_archiving)
          Text(
            'Archive ${widget.workspace!.name} to pause access for everyone. '
            'Its records and member roles are kept so you can restore access.',
          )
        else if (_entries.isEmpty && !_busy && _error == null)
          Text(
            _next == null
                ? 'No archived workspaces.'
                : 'No workspaces on this page.',
          )
        else
          for (final entry in _entries)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(entry.name),
                  TextButton(
                    onPressed: _busy
                        ? null
                        : () => _change(entry.id, entry.revision),
                    child: const Text('Restore access'),
                  ),
                ],
              ),
            ),
        if (_busy) const LinearProgressIndicator(),
        if (_error case final message?) ...[
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(message)),
          TextButton(
            onPressed: _busy ? null : () => _load(),
            child: const Text('Refresh'),
          ),
        ],
        if (_next case final cursor?)
          TextButton(
            onPressed: _busy ? null : () => _load(after: cursor),
            child: const Text('Load more'),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: _busy ? null : () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
      if (_archiving)
        FilledButton(
          onPressed: _busy || _revision == null
              ? null
              : () => _change(widget.workspace!.organizationId, _revision!),
          child: const Text('Archive'),
        ),
    ],
  );
}
