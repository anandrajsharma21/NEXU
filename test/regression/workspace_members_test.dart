import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/core/services/firebase_callable_client.dart';
import 'package:nexu/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/membership_status.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/organization_role.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:nexu/features/workspace/presentation/screens/workspace_members_screen.dart';

class _Client extends FirebaseCallableClient {
  _Client({this.admin = false, this.received = false});

  final bool admin;
  final bool received;
  Map<String, Object?>? change;
  Map<String, Object?>? offer;
  Map<String, Object?>? response;
  @override
  Future<Object?> call(String name, Map<String, Object?> data) async {
    if (name == 'workspaceUpdateMember') {
      change = data;
      return {'success': true};
    }
    if (name == 'workspaceOfferOwnership') {
      offer = data;
      return {'success': true, 'id': 'offer-1'};
    }
    if (name == 'workspaceResolveOwnership') {
      response = data;
      return {'success': true};
    }
    expect(name, 'workspaceListMembers');
    return {
      'next': null,
      if (response == null && (received || offer != null))
        'ownershipOffer': {
          'id': 'offer-1',
          'direction': received ? 'received' : 'sent',
        },
      'members': [
        {
          'id': 'owner',
          'name': 'Business owner',
          'role': response?['decision'] == 'accept' ? 'admin' : 'owner',
          'status': 'active',
          'revision': 0,
          'canManage': false,
        },
        if (change?['status'] != 'removed')
          {
            'id': 'staff-1',
            'name': 'Morgan with a long display name',
            'role': response?['decision'] == 'accept'
                ? 'owner'
                : admin
                ? 'admin'
                : 'employee',
            'status': change?['status'] ?? 'active',
            'revision': change == null ? 0 : 1,
            'canManage': true,
          },
      ],
    };
  }
}

void main() {
  testWidgets('owner offers transfer and recipient confirms at 320px', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 620);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final organization = Organization(
      id: 'demo',
      ownerId: 'owner',
      name: 'Demo',
      businessType: BusinessType.retail,
    );
    Future<void> openRoster(_Client client, OrganizationMember member) async {
      await tester.pumpWidget(
        ProviderScope(
          key: ValueKey(member.userId),
          overrides: [
            currentUserProvider.overrideWithValue(null),
            workspaceMemberClientProvider.overrideWithValue(client),
            currentWorkspaceProvider.overrideWithValue(
              WorkspaceAccess(organization: organization, member: member),
            ),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.viewMembers,
              if (member.role == OrganizationRole.owner)
                AppPermission.transferOwnership,
            }),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const WorkspaceMembersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
    }

    final owner = _Client(admin: true);
    await openRoster(
      owner,
      OrganizationMember.owner(userId: 'owner', organizationId: 'demo'),
    );
    final offer = find.text(
      'Offer ownership to Morgan with a long display name',
    );
    await tester.scrollUntilVisible(offer.hitTestable(), 140);
    await tester.pumpAndSettle();
    await tester.tap(offer.hitTestable());
    await tester.pumpAndSettle();
    await tester.tap(find.text('Send ownership offer'));
    await tester.pumpAndSettle();
    expect(owner.offer, {
      'organizationId': 'demo',
      'memberId': 'staff-1',
      'revision': 0,
    });
    expect(find.text('Cancel offer'), findsOneWidget);
    expect(tester.takeException(), isNull);

    final recipient = _Client(admin: true, received: true);
    await openRoster(
      recipient,
      const OrganizationMember(
        userId: 'staff-1',
        organizationId: 'demo',
        role: OrganizationRole.admin,
        status: MembershipStatus.active,
      ),
    );
    final accept = find.text('Accept ownership').hitTestable();
    await tester.scrollUntilVisible(accept, 140);
    await tester.pumpAndSettle();
    await tester.tap(accept);
    await tester.pumpAndSettle();
    expect(find.text('Accept ownership?'), findsOneWidget);
    expect(recipient.response, isNull);
    await tester.tap(find.widgetWithText(FilledButton, 'Accept ownership'));
    await tester.pumpAndSettle();
    expect(recipient.response, {
      'organizationId': 'demo',
      'offerId': 'offer-1',
      'decision': 'accept',
    });
    expect(find.text('Ownership offered to you'), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'member editor keeps save reachable on resize and refreshes status',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 620);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final client = _Client();
      final workspace = WorkspaceAccess(
        organization: Organization(
          id: 'demo',
          ownerId: 'owner',
          name: 'Demo',
          businessType: BusinessType.retail,
        ),
        member: OrganizationMember.owner(
          userId: 'owner',
          organizationId: 'demo',
        ),
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            currentUserProvider.overrideWithValue(null),
            workspaceMemberClientProvider.overrideWithValue(client),
            currentWorkspaceProvider.overrideWithValue(workspace),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.viewMembers,
              AppPermission.suspendMembers,
              AppPermission.editMemberRoles,
              AppPermission.removeMembers,
            }),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: const WorkspaceMembersScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.byTooltip('Actions for Business owner'), findsNothing);
      await tester.tap(
        find.byTooltip('Actions for Morgan with a long display name'),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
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
        tester.view.physicalSize = Size(width, 620);
        await tester.pumpAndSettle();
        expect(find.text('Save access').hitTestable(), findsOneWidget);
        expect(tester.takeException(), isNull, reason: 'width $width');
      }
      tester.view.physicalSize = const Size(320, 620);
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byType(Switch));
      await tester.tap(find.byType(Switch));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Save access'));
      await tester.pumpAndSettle();
      expect(client.change?['organizationId'], 'demo');
      expect(client.change?['memberId'], 'staff-1');
      expect(client.change?['revision'], 0);
      expect(client.change?['status'], 'suspended');
      expect(find.text('Employee · Suspended'), findsOneWidget);
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      final memberActions = find.byTooltip(
        'Actions for Morgan with a long display name',
      );
      await tester.ensureVisible(memberActions);
      await tester.tap(memberActions);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Remove member'));
      await tester.pumpAndSettle();
      expect(find.text('Remove member?'), findsOneWidget);
      await tester.tap(find.widgetWithText(FilledButton, 'Remove member'));
      await tester.pumpAndSettle();
      expect(client.change?['status'], 'removed');
      expect(client.change?['revision'], 1);
      expect(find.text('Morgan with a long display name'), findsNothing);
      expect(tester.takeException(), isNull);
    },
  );
}
