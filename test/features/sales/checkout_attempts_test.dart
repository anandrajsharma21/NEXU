import 'package:flutter_test/flutter_test.dart';
import 'package:nexu/features/sales/data/checkout_attempts.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  test('fresh sessions recover outstanding IDs only for the same user and organization', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    const scope = (organizationId: 'a', userId: 'owner');
    final original = CheckoutAttempts(scope);
    await original.remember('one');
    await original.remember('two');
    final restored = CheckoutAttempts(scope);
    expect(await restored.read(), ['one', 'two']);
    expect(
      await CheckoutAttempts((organizationId: 'a', userId: 'employee')).read(),
      isEmpty,
    );
    expect(
      await CheckoutAttempts((organizationId: 'b', userId: 'owner')).read(),
      isEmpty,
    );
    await restored.forget('one');
    expect(await original.read(), ['two']);
  });
}
