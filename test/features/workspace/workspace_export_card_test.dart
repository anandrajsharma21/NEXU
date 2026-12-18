import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/membership_status.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/organization_role.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:nexu/features/workspace/presentation/widgets/workspace_export_card.dart';

void main() {
  Widget app(OrganizationRole role) => ProviderScope(
    overrides: [
      currentWorkspaceProvider.overrideWithValue(
        WorkspaceAccess(
          organization: Organization(
            id: 'demo',
            ownerId: 'owner',
            name: 'Test workspace',
            businessType: BusinessType.professional,
          ),
          member: OrganizationMember(
            userId: role == OrganizationRole.owner ? 'owner' : 'admin',
            organizationId: 'demo',
            role: role,
            status: MembershipStatus.active,
          ),
        ),
      ),
    ],
    child: MaterialApp(
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context)
            .copyWith(textScaler: const TextScaler.linear(2)),
        child: child!,
      ),
      home: const Scaffold(body: WorkspaceExportCard()),
    ),
  );

  testWidgets('owner can reach the export dialog actions on a narrow screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    await tester.pumpWidget(app(OrganizationRole.owner));
    await tester.tap(find.text('Export workspace data'));
    await tester.pumpAndSettle();
    expect(find.text('Save JSON').hitTestable(), findsOneWidget);
    expect(find.text('Close').hitTestable(), findsOneWidget);
    expect(tester.takeException(), isNull);
    await tester.tap(find.text('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Save JSON'), findsNothing);
  });

  testWidgets('admin does not see the workspace export action', (tester) async {
    await tester.pumpWidget(app(OrganizationRole.admin));
    expect(find.text('Export workspace data'), findsNothing);
  });
}
