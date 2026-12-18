import 'dart:convert';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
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
import 'package:nexu/features/invoices/presentation/gst_portal_dialog.dart';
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

Future<void> tapVisible(WidgetTester tester, Finder target) async {
  await waitFor(tester, target);
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await waitFor(tester, target.hitTestable());
  await tester.tap(target.hitTestable());
  await tester.pumpAndSettle();
}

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
      await tester.pumpAndSettle();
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
      await tapVisible(tester, add);
      final name =
          'Native $kind ${defaultTargetPlatform.name} '
          '${DateTime.now().millisecondsSinceEpoch}';
      final input = find.widgetWithText(TextFormField, 'Name');
      await waitFor(tester, input);
      await tester.enterText(input, name);
      final save = find.widgetWithText(FilledButton, 'Save');
      await tapVisible(tester, save);
      await waitFor(tester, find.text(name));
      expect(tester.takeException(), isNull, reason: 'create $kind');
    }

    router.go(AppRoutes.reports);
    await tester.pump();
    final balances = find.text('Outstanding balances');
    await tapVisible(tester, balances);
    await waitFor(tester, find.text('General ledger reconciliation'));
    expect(tester.takeException(), isNull);

    router.go(AppRoutes.invoices);
    await tester.pump();
    final gstReports = find.byTooltip('GST reports');
    await waitFor(tester, gstReports);
    await tester.ensureVisible(gstReports);
    await waitFor(tester, gstReports.hitTestable());
    await tester.tap(gstReports.hitTestable());
    await tester.pumpAndSettle();
    await waitFor(tester, find.text('Export outward GST register'));
    Navigator.of(tester.element(find.text('Export outward GST register')))
        .pop();
    await tester.pumpAndSettle();

    final issued = find.textContaining('Issued ·').first;
    await waitFor(tester, issued);
    await tapVisible(tester, issued);
    for (final label in ['Prepare IRP request', 'Prepare e-way bill request']) {
      final action = find.text(label);
      await tapVisible(tester, action);
      final dialog = find.byType(GstPortalDialog);
      await waitFor(tester, dialog);
      final prepare = find.widgetWithText(FilledButton, 'Prepare JSON');
      await tapVisible(tester, prepare);
      expect(find.text('Required.'), findsWidgets);
      Navigator.of(tester.element(dialog)).pop();
      await tester.pumpAndSettle();
    }
    debugPrint('Verified IRP and e-way bill form validation');

    router.go(AppRoutes.more);
    await tester.pump();
    final language = find.text('Language');
    await tapVisible(tester, language);
    final urdu = find.text('اردو').last;
    await tapVisible(tester, urdu);
    final localizedLanguage = find.text('زبان');
    await waitFor(tester, localizedLanguage);
    expect(
      Directionality.of(tester.element(localizedLanguage)),
      TextDirection.rtl,
    );
    await tapVisible(tester, localizedLanguage);
    final systemLanguage = find.text('آلے کی زبان').last;
    await tapVisible(tester, systemLanguage);
    await waitFor(tester, language);
    expect(tester.takeException(), isNull);
    debugPrint('Verified language switching and right-to-left layout');
    if (defaultTargetPlatform == TargetPlatform.windows) {
      await verifyGoogleEmulatorCredential();
    }
  });
}

Future<void> verifyGoogleEmulatorCredential() async {
    // Exercise Firebase's credential handoff using an emulator-only identity.
    final googleApp = await Firebase.initializeApp(
      name: 'nexu-google-smoke',
      options: FirebaseEnvironment.app.options,
    );
    final auth = FirebaseAuth.instanceFor(app: googleApp);
    try {
      await auth.useAuthEmulator(
        FirebaseEnvironment.emulatorHost,
        FirebaseEnvironment.authPort,
      );
      final google = await auth.signInWithCredential(
        GoogleAuthProvider.credential(
          idToken: '{"sub":"native-google-smoke","email":"native-google@example.test","email_verified":true}',
        ),
      );
      expect(google.user?.email, 'native-google@example.test');
      // Read the issued emulator token since Windows omits provider metadata.
      final token = (await google.user!.getIdToken())!.split('.');
      final claims = jsonDecode(
        utf8.decode(base64Url.decode(base64Url.normalize(token[1]))),
      ) as Map;
      expect((claims['firebase'] as Map)['sign_in_provider'], 'google.com');
      debugPrint('Verified mock Google credential handoff');
    } finally {
      await auth.signOut();
      await googleApp.delete();
    }
}
