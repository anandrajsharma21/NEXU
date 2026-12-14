import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:nexu/features/splash/presentation/splash_screen.dart';

void main() {
  testWidgets('Splash screen navigates successfully', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      const ProviderScope(
        child: MaterialApp(
          home: SplashScreen(
            nextScreen: Scaffold(body: Center(child: Text('Next screen'))),
          ),
        ),
      ),
    );

    expect(find.text('NEXU'), findsOneWidget);

    await tester.pump(const Duration(milliseconds: 2600));

    await tester.pump(const Duration(milliseconds: 500));

    await tester.pumpAndSettle();

    expect(find.text('Next screen'), findsOneWidget);

    expect(find.byType(SplashScreen), findsNothing);
  });

  testWidgets('Splash supports reduced motion', (WidgetTester tester) async {
    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          builder: (context, child) {
            return MediaQuery(
              data: MediaQuery.of(context).copyWith(disableAnimations: true),
              child: child!,
            );
          },
          home: const SplashScreen(
            nextScreen: Scaffold(body: Center(child: Text('Next screen'))),
          ),
        ),
      ),
    );

    await tester.pump(const Duration(milliseconds: 400));

    await tester.pumpAndSettle();

    expect(find.text('Next screen'), findsOneWidget);
  });
}
