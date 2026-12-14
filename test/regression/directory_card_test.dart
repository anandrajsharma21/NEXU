import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/widgets/app_directory_card.dart';

void main() {
  testWidgets('directory actions fit next to long contact details at 2x', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 600);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    const name = 'A very long business contact name';
    var edited = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(),
        builder: (context, child) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: const TextScaler.linear(2)),
          child: child!,
        ),
        home: Scaffold(
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              AppDirectoryCard(
                name: name,
                details: const ['long-email-address@example.test'],
                onOpen: () {},
                onEdit: () => edited = true,
              ),
              AppDirectoryCard(
                name: 'Archived contact',
                details: const ['Archived'],
                onOpen: () {},
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Actions for Archived contact'), findsNothing);
    await tester.tap(find.byTooltip('Actions for $name'));
    await tester.pumpAndSettle();
    expect(find.text('Archive'), findsNothing);
    await tester.tap(find.text('Edit'));
    await tester.pumpAndSettle();
    expect(edited, isTrue);
    expect(tester.takeException(), isNull);
  });
}
