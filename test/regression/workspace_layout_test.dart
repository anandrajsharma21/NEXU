import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/auth/domain/auth_user.dart';
import 'package:nexu/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:nexu/features/auth/presentation/verify_email_screen.dart';
import 'package:nexu/features/workspace/domain/models/business_type.dart';
import 'package:nexu/features/workspace/domain/models/organization.dart';
import 'package:nexu/features/workspace/domain/models/organization_member.dart';
import 'package:nexu/features/workspace/domain/models/workspace_access.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';
import 'package:nexu/features/workspace/presentation/screens/business_profile_screen.dart';
import 'package:nexu/features/workspace/presentation/screens/create_workspace_screen.dart';
import 'package:nexu/features/workspace/presentation/screens/workspace_selection_screen.dart';
import 'package:nexu/features/workspace/presentation/screens/workspace_welcome_screen.dart';

void main() {
  const user = AuthUser(
    uid: 'owner',
    email: 'a-very-long-company-email-address@example.test',
    displayName: 'Workspace Owner',
    photoUrl: null,
    emailVerified: true,
  );
  final workspace = WorkspaceAccess(
    organization: Organization(
      id: 'demo',
      ownerId: user.uid,
      name: 'A Long Business Name For Responsive Layout Testing',
      businessType: BusinessType.professional,
      email: user.email,
    ),
    member: OrganizationMember.owner(userId: user.uid, organizationId: 'demo'),
  );
  final screens = <Widget, String>{
    const VerifyEmailScreen(): "I've verified my email",
    WorkspaceWelcomeScreen(onCreateWorkspace: () {}): 'Create my workspace',
    WorkspaceSelectionScreen(
      onCreateWorkspace: () {},
      onWorkspaceSelected: (_) {},
    ): 'Create another business',
    CreateWorkspaceScreen(onWorkspaceCreated: (_) {}): 'Continue',
    const BusinessProfileScreen(): 'Save changes',
  };
  for (final entry in screens.entries) {
    for (final mode in Brightness.values) {
      for (final scale in [1.0, 1.5, 2.0]) {
        testWidgets(
          '${entry.key.runtimeType} resizes in ${mode.name} at ${scale}x',
          (tester) async {
            tester.view.devicePixelRatio = 1;
            tester.view.physicalSize = const Size(320, 600);
            addTearDown(tester.view.resetDevicePixelRatio);
            addTearDown(tester.view.resetPhysicalSize);
            addTearDown(tester.view.resetViewInsets);
            await tester.pumpWidget(
              ProviderScope(
                overrides: [
                  currentUserProvider.overrideWithValue(user),
                  currentWorkspaceProvider.overrideWithValue(workspace),
                  availableWorkspacesProvider.overrideWith(
                    (_) async => [workspace],
                  ),
                ],
                child: MaterialApp(
                  theme: ThemeData(brightness: mode),
                  builder: (context, child) => MediaQuery(
                    data: MediaQuery.of(context)
                        .copyWith(textScaler: TextScaler.linear(scale)),
                    child: child!,
                  ),
                  home: entry.key,
                ),
              ),
            );
            final action = find.text(entry.value);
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
              tester.view.physicalSize = Size(width, 600);
              await tester.pumpAndSettle();
              await tester.ensureVisible(action);
              await tester.pumpAndSettle();
              expect(
                action.hitTestable(),
                findsOneWidget,
                reason: 'width $width',
              );
              expect(tester.takeException(), isNull, reason: 'width $width');
            }
            if (entry.key is CreateWorkspaceScreen) {
              tester.view.physicalSize = const Size(320, 600);
              tester.view.viewInsets = const FakeViewPadding(bottom: 275);
              await tester.pumpAndSettle();
              expect(action.hitTestable(), findsOneWidget);
              expect(tester.takeException(), isNull);
            }
            await tester.pumpWidget(const SizedBox.shrink());
          },
        );
      }
    }
  }
}
