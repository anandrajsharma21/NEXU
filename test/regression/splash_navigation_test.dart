import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/splash/presentation/splash_screen.dart';

void main() {
  testWidgets('splash advances once when it remains current', (tester) async {
    var finishes = 0;
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(home: SplashScreen(onFinished: () => finishes++)),
      ),
    );

    await tester.pump(const Duration(seconds: 3));
    await tester.pump(const Duration(seconds: 3));

    expect(finishes, 1);
  });

  testWidgets('an outgoing splash cannot override the next route', (
    tester,
  ) async {
    var finishes = 0;
    final navigator = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          navigatorKey: navigator,
          home: SplashScreen(onFinished: () => finishes++),
        ),
      ),
    );
    await tester.pump(const Duration(milliseconds: 2500));
    navigator.currentState!.push(
      MaterialPageRoute<void>(
        builder: (_) => const Scaffold(body: Text('Sign in')),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));

    expect(find.byType(SplashScreen, skipOffstage: false), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
    expect(finishes, 0);
  });
}
