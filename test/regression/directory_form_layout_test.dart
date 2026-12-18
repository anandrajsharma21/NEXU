import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/core/database/directory_records.dart';
import 'package:nexu/core/security/app_permission.dart';
import 'package:nexu/features/customers/presentation/customers_screen.dart';
import 'package:nexu/features/customers/presentation/providers/customer_provider.dart';
import 'package:nexu/features/suppliers/presentation/providers/supplier_provider.dart';
import 'package:nexu/features/suppliers/presentation/suppliers_screen.dart';
import 'package:nexu/features/workspace/presentation/providers/workspace_provider.dart';

void main() {
  for (final (screen, add) in [
    (const CustomersScreen(), 'Add customer'),
    (const SuppliersScreen(), 'Add supplier'),
  ]) {
    testWidgets('$add form remains usable while resizing with a keyboard', (
      tester,
    ) async {
      const scope = (organizationId: 'demo', userId: 'owner');
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 640);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetViewInsets);
      await tester.pumpWidget(
        ProviderScope(
          overrides: [
            customerScopeProvider.overrideWithValue(scope),
            supplierScopeProvider.overrideWithValue(scope),
            customersProvider(
              scope,
            ).overrideWith((_) => Stream.value(const DirectoryRecords.empty())),
            suppliersProvider(
              scope,
            ).overrideWith((_) => Stream.value(const DirectoryRecords.empty())),
            currentPermissionsProvider.overrideWithValue({
              AppPermission.createCustomer,
              AppPermission.createSupplier,
            }),
          ],
          child: MaterialApp(
            theme: ThemeData.dark(),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(2)),
              child: child!,
            ),
            home: screen,
          ),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text(add));
      await tester.pumpAndSettle();
      final name = find.widgetWithText(TextFormField, 'Name');
      await tester.enterText(name, 'A contact with a long business name');
      tester.view.viewInsets = const FakeViewPadding(bottom: 240);
      for (final width in [320, 360, 390, 600, 768, 1024, 1280, 1440, 1920]) {
        tester.view.physicalSize = Size(width.toDouble(), 640);
        await tester.pumpAndSettle();
        expect(
          find.text('A contact with a long business name'),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(FilledButton, 'Save').hitTestable(),
          findsOneWidget,
        );
        expect(
          find.widgetWithText(TextButton, 'Close').hitTestable(),
          findsOneWidget,
        );
        expect(tester.takeException(), isNull, reason: 'width $width');
      }
    });
  }
}
