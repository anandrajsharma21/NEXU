import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/core/services/firebase_callable_client.dart';
import 'package:nexu/features/employees/presentation/employees_screen.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';

class _TeamClient extends FirebaseCallableClient {
  Map<String, Object?>? attendance;
  @override
  Future<Object?> call(String name, Map<String, Object?> data) async {
    if (name == 'employeeUpdate') {
      attendance = data;
      return {'success': true};
    }
    return {
      'more': false,
      'employees': [
        {
          'code': 'E-1',
          'name': 'Taylor',
          'title': 'Clerk',
          'active': true,
          'revision': 1,
          'attendanceRevision': attendance == null ? 0 : 1,
          'attendance': attendance?['status'],
        },
      ],
    };
  }
}

void main() {
  testWidgets('attendance controls refresh on a narrow manager screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 570);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final client = _TeamClient();
    final workspace = WorkspaceAccess(
      organization: Organization(
        id: 'org',
        ownerId: 'owner',
        name: 'Demo',
        businessType: BusinessType.retail,
      ),
      member: OrganizationMember.owner(userId: 'owner', organizationId: 'org'),
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          employeeClientProvider.overrideWithValue(client),
          currentWorkspaceProvider.overrideWithValue(workspace),
          currentPermissionsProvider.overrideWithValue({
            AppPermission.viewEmployees,
            AppPermission.manageAttendance,
          }),
        ],
        child: MaterialApp(
          theme: ThemeData.dark(),
          home: const EmployeesScreen(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Taylor'));
    await tester.pumpAndSettle();
    expect(find.text('Record monthly payroll'), findsNothing);
    await tester.tap(find.text('present'));
    await tester.pumpAndSettle();
    expect(client.attendance?['organizationId'], 'org');
    expect(client.attendance?['revision'], 0);
    expect(find.text('Attendance: present'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
