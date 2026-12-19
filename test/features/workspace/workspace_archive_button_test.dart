import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/services/firebase_callable_client.dart';
import 'package:nexu/features/auth/domain/auth_user.dart';
import 'package:nexu/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/membership_status.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/organization_role.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:nexu/features/workspace/presentation/widgets/workspace_archive_button.dart';

class _LifecycleClient extends FirebaseCallableClient {
  final mutations = <Map<String, Object?>>[];

  @override
  Future<Object?> call(String name, Map<String, Object?> data) async {
    switch (name) {
      case 'workspaceLifecycle':
        return {'status': 'active', 'revision': 1};
      case 'workspaceListArchived':
        return {
          'entries': [
            {'id': 'prior', 'name': 'Previous business', 'revision': 3},
          ],
          'next': null,
        };
      case 'workspaceSetArchived':
        mutations.add(data);
        return {'status': data['archived'] == true ? 'archived' : 'active'};
      default:
        throw StateError('Unexpected callable $name');
    }
  }
}

void main() {
  Widget app(
    _LifecycleClient client, {
    bool archive = true,
    bool owner = true,
  }) {
    final uid = owner ? 'owner' : 'admin';
    return ProviderScope(
      overrides: [
        workspaceLifecycleClientProvider.overrideWithValue(client),
        currentUserProvider.overrideWithValue(
          AuthUser(
            uid: uid,
            email: '$uid@example.test',
            displayName: 'Demo user',
            photoUrl: null,
            emailVerified: true,
          ),
        ),
        currentWorkspaceProvider.overrideWithValue(
          archive
              ? WorkspaceAccess(
                  organization: Organization(
                    id: 'demo',
                    ownerId: 'owner',
                    name: 'Current business',
                    businessType: BusinessType.professional,
                  ),
                  member: OrganizationMember(
                    userId: uid,
                    organizationId: 'demo',
                    role: owner
                        ? OrganizationRole.owner
                        : OrganizationRole.admin,
                    status: MembershipStatus.active,
                  ),
                )
              : null,
        ),
      ],
      child: MaterialApp(
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(body: WorkspaceArchiveButton(archive: archive)),
      ),
    );
  }

  testWidgets('owner archives a workspace at a narrow width', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = _LifecycleClient();
    await tester.pumpWidget(app(client));
    await tester.tap(find.text('Archive workspace'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Archive').hitTestable());
    await tester.pumpAndSettle();
    expect(client.mutations.single, {
      'organizationId': 'demo',
      'revision': 1,
      'archived': true,
    });
    expect(tester.takeException(), isNull);
  });

  testWidgets('restore works with no active workspace', (tester) async {
    final client = _LifecycleClient();
    await tester.pumpWidget(app(client, archive: false));
    await tester.tap(find.text('Archived workspaces'));
    await tester.pumpAndSettle();
    expect(find.text('Previous business'), findsOneWidget);
    await tester.tap(find.text('Restore access'));
    await tester.pumpAndSettle();
    expect(client.mutations.single, {
      'organizationId': 'prior',
      'revision': 3,
      'archived': false,
    });
  });

  testWidgets('admin does not see the archive button', (tester) async {
    await tester.pumpWidget(app(_LifecycleClient(), owner: false));
    expect(find.text('Archive workspace'), findsNothing);
  });
}
