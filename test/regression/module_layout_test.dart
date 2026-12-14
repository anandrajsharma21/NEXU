import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/core/services/firebase_callable_client.dart';
import 'package:nexu/core/utils/india_business_time.dart';
import 'package:nexu/features/employees/presentation/employees_screen.dart';
import 'package:nexu/features/finance/presentation/journal_screen.dart';
import 'package:nexu/features/finance/presentation/monthly_activity_screen.dart';
import 'package:nexu/features/finance/presentation/providers/finance_provider.dart';
import 'package:nexu/features/settings/presentation/appearance_screen.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';

class _RosterClient extends FirebaseCallableClient {
  @override
  Future<Object?> call(String name, Map<String, Object?> data) async {
    expect(name, 'employeeRoster');
    return {
      'more': false,
      'employees': [
        {
          'code': 'DEMO-001',
          'name': 'Morgan with a long display name',
          'title': 'Operations administration and production support',
          'active': true,
          'revision': 1,
          'attendanceRevision': 0,
        },
      ],
    };
  }
}

void main() {
  const scope = (organizationId: 'demo', userId: 'owner');
  final today = IndiaBusinessTime.calendarTime(DateTime.now());
  final workspace = WorkspaceAccess(
    organization: Organization(
      id: 'demo',
      ownerId: 'owner',
      name: 'Workspace',
      businessType: BusinessType.retail,
    ),
    member: OrganizationMember.owner(userId: 'owner', organizationId: 'demo'),
  );
  for (final mode in Brightness.values) {
    for (final screen in <Widget>[
      const EmployeesScreen(),
      const MonthlyActivityScreen(),
      const AppearanceScreen(),
      const JournalScreen(),
    ]) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets('${screen.runtimeType} at ${scale}x in ${mode.name}', (
          tester,
        ) async {
          tester.view.devicePixelRatio = 1;
          tester.view.physicalSize = const Size(320, 640);
          addTearDown(tester.view.resetDevicePixelRatio);
          addTearDown(tester.view.resetPhysicalSize);
          await tester.pumpWidget(
            ProviderScope(
              overrides: [
                currentWorkspaceProvider.overrideWithValue(workspace),
                currentPermissionsProvider.overrideWithValue({
                  AppPermission.viewEmployees,
                  AppPermission.manageEmployees,
                  AppPermission.manageAttendance,
                  AppPermission.viewPayroll,
                  AppPermission.managePayroll,
                }),
                employeeClientProvider.overrideWithValue(_RosterClient()),
                financeScopeProvider.overrideWithValue(scope),
                journalAttemptsProvider(scope).overrideWith((_) async => []),
                journalOverviewProvider(scope).overrideWith(
                  (_) async => {
                    'accounts': [
                      {
                        'id': 'cash',
                        'name': 'Cash and bank balances',
                        'type': 'Asset',
                        'debitMinor': 50000,
                        'creditMinor': 0,
                      },
                      {
                        'id': 'revenue',
                        'name': 'Revenue',
                        'type': 'Revenue',
                        'debitMinor': 0,
                        'creditMinor': 50000,
                      },
                    ],
                    'journals': [],
                  },
                ),
                monthlyActivityProvider((
                  scope: scope,
                  year: today.year,
                  month: today.month,
                )).overrideWith(
                  (_) async => {
                    'income': 50000,
                    'expense': 4050,
                    'transfer': 0,
                  },
                ),
              ],
              child: MaterialApp(
                theme: ThemeData(brightness: mode),
                builder: (context, child) => MediaQuery(
                  data: MediaQuery.of(context)
                      .copyWith(textScaler: TextScaler.linear(scale)),
                  child: child!,
                ),
                home: screen,
              ),
            ),
          );
          await tester.pumpAndSettle();
          Finder? action;
          if (screen is EmployeesScreen) {
            await tester.tap(find.text('Morgan with a long display name'));
            await tester.pumpAndSettle();
            final payroll = find.text('Record monthly payroll');
            await tester.scrollUntilVisible(payroll, 140);
            await tester.pumpAndSettle();
            await tester.tap(payroll);
            action = find.widgetWithText(FilledButton, 'Save');
          } else if (screen is MonthlyActivityScreen) {
            final budget = find.text('Set budget');
            await tester.scrollUntilVisible(budget, 150);
            await tester.pumpAndSettle();
            await tester.tap(budget);
            action = find.widgetWithText(FilledButton, 'Save budget');
          } else if (screen is JournalScreen) {
            await tester.tap(find.text('Add journal entry'));
            action = find.widgetWithText(FilledButton, 'Post journal');
          }
          for (final width in [
            320.0,
            360.0,
            390.0,
            600.0,
            768.0,
            1024.0,
            1280.0,
            1440.0,
            1920.0,
          ]) {
            tester.view.physicalSize = Size(width, 640);
            await tester.pumpAndSettle();
            if (action != null) expect(action.hitTestable(), findsOneWidget);
            expect(tester.takeException(), isNull, reason: 'width $width');
          }
          if (screen is JournalScreen) {
            await tester.tap(action!);
            await tester.pumpAndSettle();
            expect(find.text('Enter a memo.'), findsOneWidget);
            expect(find.byType(AlertDialog), findsOneWidget);
          }
        });
      }
    }
  }
}
