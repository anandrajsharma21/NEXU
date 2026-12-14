import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/security/app_permission.dart';
import '../../../core/services/firebase_callable_client.dart';
import '../../../core/utils/india_business_time.dart';
import '../../finance/domain/utils/money_utils.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';

final employeeClientProvider = Provider((ref) => FirebaseCallableClient());

typedef _Page = ({
  String org,
  String uid,
  String day,
  String? after,
  bool payroll,
});
final _roster = FutureProvider.autoDispose.family<Map, _Page>((ref, key) async {
  final workspace = ref.watch(currentWorkspaceProvider);
  if (workspace?.organizationId != key.org ||
      workspace?.member.userId != key.uid ||
      !ref.watch(hasPermissionProvider(AppPermission.viewEmployees))) {
    throw StateError('Workspace changed.');
  }
  return await ref.watch(employeeClientProvider).call('employeeRoster', {
    'organizationId': key.org,
    'day': key.day,
    'after': key.after,
  }) as Map;
});

class EmployeesScreen extends ConsumerWidget {
  const EmployeesScreen({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final w = ref.watch(currentWorkspaceProvider);
    return Scaffold(
      appBar: AppBar(title: const Text('Employees')),
      body:
          w == null ||
              !ref.watch(hasPermissionProvider(AppPermission.viewEmployees))
          ? const Center(child: Text('Employee access required.'))
          : _Roster(
              key: ValueKey((w.organizationId, w.member.userId)),
              org: w.organizationId,
              uid: w.member.userId,
            ),
    );
  }
}

class _Roster extends ConsumerStatefulWidget {
  const _Roster({super.key, required this.org, required this.uid});
  final String org, uid;
  @override
  ConsumerState<_Roster> createState() => _RosterState();
}

class _RosterState extends ConsumerState<_Roster> {
  DateTime date = IndiaBusinessTime.calendarTime(DateTime.now());
  final cursors = <String?>[null];
  bool busy = false;
  String get day => date.toIso8601String().substring(0, 10);
  _Page get page => (
    org: widget.org,
    uid: widget.uid,
    day: day,
    after: cursors.last,
    payroll: ref.read(hasPermissionProvider(AppPermission.viewPayroll)),
  );

  Future<void> save(Map<String, Object?> fields) async {
    if (!mounted || busy) return;
    final key = page;
    setState(() => busy = true);
    try {
      await ref.read(employeeClientProvider).call('employeeUpdate', {
        'organizationId': widget.org,
        'day': day,
        ...fields,
      });
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Could not confirm the change. Check the refreshed record.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        ref.invalidate(_roster(key));
        setState(() => busy = false);
      }
    }
  }

  Future<void> edit(Map? person, {bool payroll = false}) async {
    final form = GlobalKey<FormState>();
    var code = person?['code'] as String? ?? '';
    var name = person?['name'] as String? ?? '';
    var title = person?['title'] as String? ?? '';
    var active = person?['active'] as bool? ?? true;
    int gross = 0, deductions = 0;
    Widget field(
      String label,
      String initial,
      ValueChanged<String> changed, {
      bool money = false,
    }) => TextFormField(
      initialValue: initial,
      decoration: InputDecoration(labelText: label),
      keyboardType: money
          ? const TextInputType.numberWithOptions(decimal: true)
          : TextInputType.text,
      validator: (raw) {
        final value = raw?.trim() ?? '';
        if (value.isEmpty) return 'Enter $label.';
        if (label == 'Employee code' &&
            !RegExp(r'^[A-Za-z0-9][A-Za-z0-9-]{0,39}$').hasMatch(value)) {
          return 'Use up to 40 letters, numbers or hyphens.';
        }
        if (!money && value.length > 120) return 'Use at most 120 characters.';
        if (money) {
          try {
            final parsed = MoneyUtils.fromMajorUnits(value);
            if (parsed < 0) return 'Enter a non-negative amount.';
            if (label == 'Gross pay (INR)' && parsed == 0) {
              return 'Enter a positive amount.';
            }
            if (label == 'Deductions (INR)' && parsed > gross) {
              return 'Deductions exceed gross pay.';
            }
          } on FormatException {
            return 'Enter an INR amount.';
          }
        }
        changed(value);
        return null;
      },
    );
    final yes = await showDialog<bool>(
      context: context,
      builder: (dialog) => StatefulBuilder(
        builder: (context, redraw) => AlertDialog(
          scrollable: true,
          title: Text(
            payroll
                ? 'Record payroll · ${day.substring(0, 7)}'
                : 'Employee details',
          ),
          content: Form(
            key: form,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (payroll) ...[
                  Text('$name ($code)'),
                  field(
                    'Gross pay (INR)',
                    '',
                    (v) => gross = MoneyUtils.fromMajorUnits(v),
                    money: true,
                  ),
                  field(
                    'Deductions (INR)',
                    '0',
                    (v) => deductions = MoneyUtils.fromMajorUnits(v),
                    money: true,
                  ),
                ] else ...[
                  if (person == null)
                    field('Employee code', '', (v) => code = v),
                  field('Name', name, (v) => name = v),
                  field('Job title', title, (v) => title = v),
                  SwitchListTile(
                    title: const Text('Active'),
                    value: active,
                    onChanged: (v) => redraw(() => active = v),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialog),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () {
                if (form.currentState!.validate()) Navigator.pop(dialog, true);
              },
              child: const Text('Save'),
            ),
          ],
        ),
      ),
    );
    if (yes != true || !mounted) return;
    await save(
      payroll
          ? {
              'action': 'payroll',
              'code': code,
              'grossMinor': gross,
              'deductionsMinor': deductions,
            }
          : {
              'action': 'profile',
              'code': code,
              'name': name,
              'title': title,
              'active': active,
              'revision': person?['revision'] ?? 0,
            },
    );
  }

  @override
  Widget build(BuildContext context) {
    final canEdit = ref.watch(
      hasPermissionProvider(AppPermission.manageEmployees),
    );
    final payroll = ref.watch(hasPermissionProvider(AppPermission.viewPayroll));
    final provider = _roster(page);
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Wrap(
          children: [
            TextButton(
              onPressed: busy
                  ? null
                  : () async {
                      final picked = await showDatePicker(
                        context: context,
                        initialDate: date,
                        firstDate: DateTime(1900),
                        lastDate: DateTime(2100),
                      );
                      if (mounted && picked != null) {
                        setState(() => date = picked);
                      }
                    },
              child: Text(day),
            ),
            if (canEdit)
              TextButton(
                onPressed: busy ? null : () => edit(null),
                child: const Text('Add employee'),
              ),
            TextButton(
              onPressed: busy ? null : () => ref.invalidate(provider),
              child: const Text('Refresh'),
            ),
          ],
        ),
        ref
            .watch(provider)
            .when(
              loading: () => const LinearProgressIndicator(),
              error: (_, _) => const Text(
                'Employee records unavailable. Use Refresh to retry.',
              ),
              data: (data) {
                final people = (data['employees'] as List).cast<Map>();
                return Column(
                  children: [
                    if (people.isEmpty)
                      const Text('No employees on this page.'),
                    for (final p in people)
                      Card(
                        child: ExpansionTile(
                          title: Text(p['name'] as String),
                          subtitle: Text(
                            "${p['code']} · ${p['title']}${p['active'] == true ? '' : ' · Inactive'}",
                          ),
                          children: [
                            if (canEdit)
                              TextButton(
                                onPressed: busy ? null : () => edit(p),
                                child: const Text('Edit employee'),
                              ),
                            Text(
                              "Attendance: ${p['attendance'] ?? 'Unmarked'}",
                            ),
                            if (p['active'] == true)
                              Wrap(
                                children: [
                                  for (final status in [
                                    'present',
                                    'absent',
                                    'leave',
                                  ])
                                    TextButton(
                                      onPressed: busy
                                          ? null
                                          : () => save({
                                              'action': 'attendance',
                                              'code': p['code'],
                                              'status': status,
                                              'revision':
                                                  p['attendanceRevision'],
                                            }),
                                      child: Text(status),
                                    ),
                                ],
                              ),
                            if (p['payroll'] case final Map pay when payroll)
                              ListTile(
                                title: Text('Payroll · ${day.substring(0, 7)}'),
                                subtitle: Text(
                                  "Gross ${MoneyUtils.format(pay['grossMinor'] as int)} · Deductions ${MoneyUtils.format(pay['deductionsMinor'] as int)} · Net ${MoneyUtils.format(pay['netMinor'] as int)}",
                                ),
                              ),
                            if (payroll &&
                                p['payroll'] == null &&
                                p['active'] == true)
                              TextButton(
                                onPressed: busy
                                    ? null
                                    : () => edit(p, payroll: true),
                                child: const Text('Record monthly payroll'),
                              ),
                          ],
                        ),
                      ),
                    Wrap(
                      children: [
                        if (cursors.length > 1)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(cursors.removeLast),
                            child: const Text('Previous page'),
                          ),
                        if (data['more'] == true)
                          TextButton(
                            onPressed: busy
                                ? null
                                : () => setState(
                                    () => cursors.add(
                                      people.last['code'] as String,
                                    ),
                                  ),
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
