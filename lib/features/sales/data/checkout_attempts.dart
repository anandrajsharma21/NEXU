import '../../../core/services/local_attempt_ids.dart';
import '../../inventory/data/inventory_repository.dart';

class CheckoutAttempts extends LocalAttemptIds {
  CheckoutAttempts(InventoryScope scope)
    : super('checkout', scope.organizationId, scope.userId);
}
