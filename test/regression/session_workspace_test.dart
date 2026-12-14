import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/app/router/app_router.dart';
import 'package:nexu/app/router/app_routes.dart';
import 'package:nexu/core/constants/feature_availability.dart';
import 'package:nexu/core/database/models/user_profile.dart';
import 'package:nexu/features/auth/domain/auth_repository.dart';
import 'package:nexu/features/auth/domain/auth_user.dart';
import 'package:nexu/features/auth/presentation/login_screen.dart';
import 'package:nexu/features/auth/presentation/providers/auth_provider.dart';
import 'package:nexu/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:nexu/features/dashboard/presentation/dashboard_screen.dart';
import 'package:nexu/features/finance/presentation/providers/finance_provider.dart';
import 'package:nexu/features/inventory/presentation/inventory_screen.dart';
import 'package:nexu/features/sales/presentation/sales_screen.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/domain/models/workspace_initialization_state.dart';
import 'package:nexu/features/workspace/presentation/controllers/workspace_controller.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_initialization_provider.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:nexu/features/workspace/presentation/screens/workspace_welcome_screen.dart';
import 'package:nexu/features/workspace/presentation/widgets/workspace_switcher.dart';

class _GoogleSessionRepository implements AuthRepository {
  final controller = StreamController<AuthUser?>();
  final googleSignIn = Completer<void>();

  @override
  Stream<AuthUser?> get userChanges => controller.stream;

  @override
  Future<void> signInWithGoogle() => googleSignIn.future;

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _SwitchController extends WorkspaceController {
  String? requestedId;

  @override
  Future<bool> selectWorkspace(String organizationId) async {
    requestedId = organizationId;
    return true;
  }
}

WorkspaceAccess _workspace(String id, String name) => WorkspaceAccess(
  organization: Organization(
    id: id, ownerId: 'owner', name: name, businessType: BusinessType.retail,
  ),
  member: OrganizationMember.owner(userId: 'owner', organizationId: id),
);

void main() {
  testWidgets('Google action loads, then a verified session enters workspace onboarding', (tester) async {
    final repository = _GoogleSessionRepository();
    final container = ProviderContainer(overrides: [
      authRepositoryProvider.overrideWithValue(repository),
      userProfileProvider.overrideWith((_) => Stream<UserProfile?>.value(null)),
      workspaceInitializationProvider.overrideWith((_) => WorkspaceInitializationState.noWorkspace()),
    ]);
    final binding = container.listen(appRouterProvider, (_, _) {});
    final router = binding.read();
    addTearDown(() {
      binding.close();
      container.dispose();
      unawaited(repository.controller.close());
    });
    repository.controller.add(null);
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container, child: MaterialApp.router(routerConfig: router),
    ));
    router.go(AppRoutes.login);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    final google = find.text('Continue with Google');
    await tester.ensureVisible(google);
    await tester.tap(google);
    await tester.pump();
    expect(find.text('Signing in...'), findsOneWidget);

    repository.googleSignIn.complete();
    repository.controller.add(const AuthUser(
      uid: 'owner', email: 'owner@example.test', displayName: 'Owner',
      photoUrl: null, emailVerified: true,
    ));
    await tester.pumpAndSettle();
    expect(find.byType(WorkspaceWelcomeScreen), findsOneWidget);
    repository.controller.add(null);
    await tester.pumpAndSettle();
    expect(find.byType(LoginScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('original Sales and Stock routes respect the same flag as the shell', (tester) async {
    final workspace = _workspace('a', 'Alpha Business');
    final container = ProviderContainer(overrides: [
      authSessionProvider.overrideWith((_) => Stream.value(const AuthUser(
        uid: 'owner', email: 'owner@example.test', displayName: 'Owner',
        photoUrl: null, emailVerified: true,
      ))),
      currentWorkspaceProvider.overrideWith((_) => workspace),
      financeScopeProvider.overrideWithValue(null),
      workspaceInitializationProvider.overrideWith((_) => WorkspaceInitializationState.ready(
        workspace: workspace, workspaces: [workspace],
      )),
    ]);
    final binding = container.listen(appRouterProvider, (_, _) {});
    final router = binding.read();
    addTearDown(() {
      binding.close();
      container.dispose();
    });
    await tester.pumpWidget(UncontrolledProviderScope(
      container: container, child: MaterialApp.router(routerConfig: router),
    ));
    await tester.pump();
    router.go(AppRoutes.sales);
    await tester.pumpAndSettle();
    final visible = FeatureAvailability.showDevelopmentModules;
    expect(find.byType(SalesScreen), visible ? findsOneWidget : findsNothing);
    if (!visible) expect(find.byType(DashboardScreen), findsOneWidget);

    router.go(AppRoutes.stock);
    await tester.pumpAndSettle();
    expect(find.byType(InventoryScreen), visible ? findsOneWidget : findsNothing);
    if (!visible) expect(find.byType(DashboardScreen), findsOneWidget);
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('workspace switcher submits the chosen business ID', (tester) async {
    final a = _workspace('a', 'Alpha Business');
    final b = _workspace('b', 'Beta Business');
    final controller = _SwitchController();
    String? selected;
    await tester.pumpWidget(ProviderScope(
      overrides: [
        currentWorkspaceProvider.overrideWith((_) => a),
        availableWorkspacesProvider.overrideWith((_) async => [a, b]),
        workspaceControllerProvider.overrideWith(() => controller),
      ],
      child: MaterialApp(home: Scaffold(
        body: WorkspaceSwitcher(
          onCreateWorkspace: () {},
          onWorkspaceChanged: (id) => selected = id,
        ),
      )),
    ));
    await tester.tap(find.text('Alpha Business'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beta Business'));
    await tester.pumpAndSettle();
    expect(controller.requestedId, 'b');
    expect(selected, 'b');
  });
}
