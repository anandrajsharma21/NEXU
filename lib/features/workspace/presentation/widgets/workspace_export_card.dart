import 'dart:convert';

import 'package:cloud_functions/cloud_functions.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/services/firebase_callable_client.dart';
import '../../../../core/widgets/app_widgets.dart';
import '../../domain/models/workspace_access.dart';
import '../providers/workspace_provider.dart';

const _sections = {
  'directory': 'Customers and suppliers',
  'inventory': 'Products and stock',
  'commerce': 'Sales, purchases and invoices',
  'finance': 'Finance and accounting',
  'workforce': 'Employees, attendance and payroll',
};

class WorkspaceExportCard extends ConsumerWidget {
  const WorkspaceExportCard({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(currentWorkspaceProvider);
    if (scope == null || !scope.isAccessible || !scope.isOwner) {
      return const SizedBox.shrink();
    }
    return AppCard(
      onTap: () => showDialog<void>(
        context: context,
        builder: (_) => _WorkspaceExportDialog(scope: scope),
      ),
      child: const ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(Icons.download_outlined),
        title: Text('Export workspace data'),
        subtitle: Text('Save selected business records as JSON'),
        trailing: Icon(Icons.chevron_right_rounded),
      ),
    );
  }
}

class _WorkspaceExportDialog extends ConsumerStatefulWidget {
  const _WorkspaceExportDialog({required this.scope});

  final WorkspaceAccess scope;

  @override
  ConsumerState<_WorkspaceExportDialog> createState() =>
      _WorkspaceExportDialogState();
}

class _WorkspaceExportDialogState
    extends ConsumerState<_WorkspaceExportDialog> {
  String _section = _sections.keys.first;
  String? _error;
  bool _busy = false;
  int _downloaded = 0;

  bool get _canExport {
    final current = ref.read(currentWorkspaceProvider);
    return current != null &&
        current.isAccessible &&
        current.isOwner &&
        current.member.userId == widget.scope.member.userId &&
        current.organizationId == widget.scope.organizationId;
  }

  Future<void> _download() async {
    if (_busy) return;
    if (!_canExport) {
      setState(() => _error = 'The active workspace has changed.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _downloaded = 0;
    });
    try {
      final client = FirebaseCallableClient();
      final records = <String, List<dynamic>>{};
      String? exportedAt;
      String? legacyJson;
      Object? next;
      var totalBytes = 0;
      do {
        if (!_canExport) {
          setState(() => _error = 'The active workspace has changed.');
          return;
        }
        final previous = next == null ? null : jsonEncode(next);
        final page = await client.call('workspaceExport', {
          'organizationId': widget.scope.organizationId,
          'section': _section,
          'paged': true,
          'continuation': ?next,
        }) as Map;
        if (!mounted) return;
        if (!_canExport) {
          setState(() => _error = 'The active workspace has changed.');
          return;
        }
        final chunk = page['json'] as String;
        if (exportedAt == null && page['exportedAt'] == null) {
          final legacy = jsonDecode(chunk) as Map<String, dynamic>;
          if (legacy['schemaVersion'] != 1 ||
              legacy['organizationId'] != widget.scope.organizationId ||
              legacy['section'] != _section ||
              legacy['records'] is! Map) {
            throw StateError('The export response could not be verified.');
          }
          exportedAt = legacy['exportedAt'] as String;
          legacyJson = chunk;
          break;
        }
        exportedAt ??= page['exportedAt'] as String;
        next = page['next'];
        if (page['exportedAt'] != exportedAt ||
            (next != null && jsonEncode(next) == previous)) {
          throw StateError('The export could not be completed consistently.');
        }
        totalBytes += utf8.encode(chunk).length;
        if (totalBytes > 25 * 1024 * 1024) {
          throw StateError('This section exceeds the 25 MB download limit.');
        }
        for (final name in page['collections'] as List? ?? const []) {
          records[name as String] = [];
        }
        final batch = jsonDecode(chunk) as Map<String, dynamic>;
        var count = 0;
        for (final entry in batch.entries) {
          final items = entry.value as List;
          records[entry.key]!.addAll(items);
          count += items.length;
        }
        setState(() => _downloaded += count);
      } while (next != null);
      final json =
          legacyJson ??
          jsonEncode({
            'schemaVersion': 1,
            'organizationId': widget.scope.organizationId,
            'section': _section,
            'exportedAt': exportedAt,
            'records': records,
          });
      final date = exportedAt.split('T').first;
      final path = await FilePicker.saveFile(
        fileName: 'NEXU-workspace-$_section-$date.json',
        mimeType: 'application/json',
        bytes: utf8.encode(json),
      );
      if (mounted && (kIsWeb || path != null)) Navigator.of(context).pop();
    } on FirebaseFunctionsException catch (error) {
      if (mounted) {
        setState(
          () => _error = switch (error.code) {
            'resource-exhausted' =>
              'The server could not fit the selected data in an export.',
            'permission-denied' =>
              'Only the active workspace owner can export.',
            'invalid-argument' => 'The export expired. Start a new download.',
            _ => 'Could not prepare the export. Try again.',
          },
        );
      }
    } on StateError catch (error) {
      if (mounted) setState(() => _error = error.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'Could not save the export.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) => AppFormDialog(
    title: 'Export workspace data',
    content: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Choose a section and save the file in a secure location. '
          'The export can contain confidential business information.',
        ),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _section,
          isExpanded: true,
          decoration: const InputDecoration(labelText: 'Data section'),
          items: [
            for (final entry in _sections.entries)
              DropdownMenuItem(value: entry.key, child: Text(entry.value)),
          ],
          onChanged: _busy
              ? null
              : (value) => setState(() => _section = value!),
        ),
        if (_error case final error?) ...[
          const SizedBox(height: 12),
          Semantics(liveRegion: true, child: Text(error)),
        ],
        if (_busy && _downloaded > 0) ...[
          const SizedBox(height: 12),
          Text('Records prepared: $_downloaded'),
        ],
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.of(context).pop(),
        child: const Text('Close'),
      ),
      FilledButton(
        onPressed: _busy ? null : _download,
        child: Text(_busy ? 'Preparing…' : 'Save JSON'),
      ),
    ],
  );
}
