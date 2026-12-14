import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/security/app_permission.dart';
import '../../../../core/services/firebase_callable_client.dart';
import '../../../finance/presentation/providers/finance_provider.dart';
import '../../../workspace/presentation/providers/workspace_provider.dart';

final _subscription = FutureProvider.autoDispose.family<Map, FinanceScope>((
  ref,
  scope,
) async {
  if (ref.watch(financeScopeProvider) != scope) {
    throw StateError('Workspace changed.');
  }
  return await FirebaseCallableClient().call('workspaceSubscription', {
    'organizationId': scope.organizationId,
  }) as Map;
});

class SubscriptionCard extends ConsumerStatefulWidget {
  const SubscriptionCard({super.key});

  @override
  ConsumerState<SubscriptionCard> createState() => _SubscriptionCardState();
}

class _SubscriptionCardState extends ConsumerState<SubscriptionCard> {
  bool expanded = false;

  @override
  Widget build(BuildContext context) {
    final scope = ref.watch(financeScopeProvider);
    if (scope == null ||
        !ref.watch(hasPermissionProvider(AppPermission.viewSubscription))) {
      return const SizedBox.shrink();
    }
    final provider = _subscription(scope);
    return Card(
      child: ExpansionTile(
        title: const Text('Workspace subscription'),
        onExpansionChanged: (value) => setState(() => expanded = value),
        children: [
          if (expanded)
            ref
                .watch(provider)
                .when(
                  loading: () => const LinearProgressIndicator(),
                  error: (_, _) => TextButton(
                    onPressed: () => ref.invalidate(provider),
                    child: const Text('Subscription unavailable. Retry'),
                  ),
                  data: (value) => ListTile(
                    title: Text('${value['plan']} · ${value['status']}'),
                    subtitle: (value['features'] as List).isEmpty
                        ? null
                        : Text((value['features'] as List).join(', ')),
                  ),
                ),
        ],
      ),
    );
  }
}
