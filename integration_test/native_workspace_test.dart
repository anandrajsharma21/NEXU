import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:nexu/app/app.dart';
import 'package:nexu/app/router/app_router.dart';
import 'package:nexu/app/router/app_routes.dart';
import 'package:nexu/core/services/firebase_environment.dart';
import 'package:nexu/core/widgets/app_widgets.dart';
import 'package:nexu/features/auth/presentation/login_screen.dart';
import 'package:nexu/features/auth/presentation/providers/auth_session_provider.dart';
import 'package:nexu/features/onboarding/presentation/onboarding_screen.dart';
import 'package:nexu/main.dart' as nexu;

Future<void> waitFor(WidgetTester tester, Finder finder) async {
  final deadline = DateTime.now().add(const Duration(seconds: 45));
  while (finder.evaluate().isEmpty && DateTime.now().isBefore(deadline)) {
    await tester.pump(const Duration(milliseconds: 250));
  }
  expect(finder, findsWidgets);
}

Finder authField(String label) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is AppTextField && widget.label == label,
  ),
  matching: find.byType(EditableText),
);

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('demo owner can sign in and open native business screens', (
    tester,
  ) async {
    const email = String.fromEnvironment('NEXU_TEST_EMAIL');
    const password = String.fromEnvironment('NEXU_TEST_PASSWORD');
    expect(FirebaseEnvironment.emulator, isTrue);
    expect(email, isNotEmpty);
    expect(password, isNotEmpty);

    nexu.main();
    await waitFor(tester, find.byType(NexuApp));
    await FirebaseEnvironment.auth.signOut();
    final container = ProviderScope.containerOf(
      tester.element(find.byType(NexuApp)),
    );
    container.listen(authSessionProvider, (_, session) {
      if (session.hasError) {
        debugPrint('Native session failed: ${session.error}');
      }
    }, fireImmediately: true);
    final router = container.read(appRouterProvider);
    await waitFor(
      tester,
      find.byWidgetPredicate(
        (widget) => widget is LoginScreen || widget is OnboardingScreen,
      ),
    );
    if (find.byType(OnboardingScreen).evaluate().isNotEmpty) {
      final skip = find.text('Skip');
      await tester.ensureVisible(skip);
      await tester.tap(skip);
      await tester.pump();
    }
    final emailField = authField('Email address');
    final passwordField = authField('Password');
    await waitFor(tester, emailField);
    await tester.ensureVisible(emailField);
    await tester.enterText(emailField, email);
    await waitFor(tester, passwordField);
    await tester.ensureVisible(passwordField);
    await tester.enterText(passwordField, password);
    final signIn = find.text('Sign in', findRichText: true).last;
    await tester.ensureVisible(signIn);
    await tester.tap(signIn);
    await tester.pump();
    await waitFor(tester, find.text('Welcome to NEXU'));

    for (final (route, label) in [
      (AppRoutes.home, 'Welcome to NEXU'),
      (AppRoutes.sales, 'New sale'),
      (AppRoutes.stock, 'Stock overview'),
      (AppRoutes.customers, 'Customer directory'),
      (AppRoutes.suppliers, 'Supplier directory'),
      (AppRoutes.purchases, 'Receive purchase'),
      (AppRoutes.invoices, 'Invoice history'),
      (AppRoutes.finance, 'Add account'),
      (AppRoutes.accounting, 'Add journal entry'),
      (AppRoutes.reports, 'Outstanding balances'),
      (AppRoutes.employees, 'Add employee'),
      (AppRoutes.more, 'Business management'),
      (AppRoutes.businessProfile, 'Business name'),
      (AppRoutes.workspaceMembers, 'Invite teammate'),
      (AppRoutes.appearance, 'Make it yours.'),
    ]) {
      router.go(route);
      await tester.pump();
      await waitFor(tester, find.text(label, findRichText: true));
      expect(tester.takeException(), isNull, reason: route);
      debugPrint('Verified native route $route');
    }

    for (final (route, kind) in [
      (AppRoutes.customers, 'customer'),
      (AppRoutes.suppliers, 'supplier'),
    ]) {
      router.go(route);
      await tester.pump();
      final add = find.text('Add $kind');
      await waitFor(tester, add);
      await tester.ensureVisible(add);
      await tester.tap(add);
      await tester.pump();
      final name =
          'Native $kind ${defaultTargetPlatform.name} '
          '${DateTime.now().millisecondsSinceEpoch}';
      final input = find.widgetWithText(TextFormField, 'Name');
      await waitFor(tester, input);
      await tester.enterText(input, name);
      final save = find.widgetWithText(FilledButton, 'Save');
      await tester.ensureVisible(save);
      await tester.tap(save);
      await tester.pump();
      await waitFor(tester, find.text(name));
      expect(tester.takeException(), isNull, reason: 'create $kind');
    }

    router.go(AppRoutes.reports);
    await tester.pump();
    final balances = find.text('Outstanding balances');
    await waitFor(tester, balances);
    await tester.tap(balances);
    await tester.pump();
    await waitFor(tester, find.text('General ledger reconciliation'));
    expect(tester.takeException(), isNull);
  });
}
