import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/onboarding/presentation/onboarding_screen.dart';

void main() {
  testWidgets(
    'onboarding controls remain reachable on a short, scaled screen',
    (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 550);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      await tester.pumpWidget(
        MaterialApp(
          builder: (context, child) => MediaQuery(
            data: MediaQuery.of(context)
                .copyWith(textScaler: const TextScaler.linear(2)),
            child: child!,
          ),
          theme: ThemeData.dark(),
          home: OnboardingScreen(onFinished: () {}),
        ),
      );
      await tester.pumpAndSettle();
      expect(find.text('₹4,82,500'), findsNothing);
      expect(find.text('Skip').hitTestable(), findsOneWidget);
      for (var page = 0; page < 2; page++) {
        final next = find.text('Continue').hitTestable();
        expect(next, findsOneWidget);
        await tester.tap(next);
        await tester.pumpAndSettle();
      }
      expect(find.text('Get started').hitTestable(), findsOneWidget);
      expect(find.text('Back').hitTestable(), findsOneWidget);
      expect(tester.takeException(), isNull);
    },
  );
}
