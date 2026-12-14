import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';
import '../../../core/constants/feature_availability.dart';
import '../../../core/theme/app_theme_context.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/widgets/app_widgets.dart';

import '../../finance/domain/utils/money_utils.dart';
import '../../finance/presentation/providers/finance_provider.dart';
import '../../workspace/presentation/widgets/workspace_switcher.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final scope = ref.watch(financeScopeProvider);
    return Scaffold(
      appBar: AppBar(
        title: Text(
          'nexu.',

          style: context.typography.headlineSmall?.copyWith(
            color: context.primary,
            fontWeight: FontWeight.w800,
          ),
        ),

        actions: [
          IconButton(
            tooltip: 'Appearance',

            onPressed: () {
              context.push(AppRoutes.appearance);
            },

            icon: const Icon(Icons.palette_outlined),
          ),

          const SizedBox(width: 8),
        ],
      ),

      body: AppPage(
        slivers: [
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,

              children: [
                Text(
                  'Welcome to NEXU',
                  style: context.typography.headlineLarge,
                ),
                const SizedBox(height: AppSpacing.lg),

                WorkspaceSwitcher(
                  onCreateWorkspace: () =>
                      context.push(AppRoutes.workspaceCreate),
                  onWorkspaceChanged: (_) => context.go(AppRoutes.workspace),
                ),

                const SizedBox(height: AppSpacing.xl),
                Text('Business modules', style: context.typography.titleLarge),
                const SizedBox(height: AppSpacing.lg),

                AppBentoGrid(
                  children: [
                    if (scope != null)
                      _AccountOverview(key: ValueKey(scope), scope: scope),

                    if (FeatureAvailability.showDevelopmentModules) ...[
                      AppMetricCard(
                        title: 'Sales',
                        value: 'Checkout and history',
                        icon: Icons.shopping_bag_outlined,

                        onTap: () {
                          context.go(AppRoutes.sales);
                        },
                      ),

                      AppMetricCard(
                        title: 'Inventory',
                        value: 'Products and stock',
                        icon: Icons.inventory_2_outlined,

                        onTap: () {
                          context.go(AppRoutes.stock);
                        },
                      ),
                    ],

                    AppMetricCard(
                      title: 'Workspace',
                      value: 'Modules',
                      icon: Icons.grid_view_rounded,

                      onTap: () {
                        context.go(AppRoutes.more);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _AccountOverview extends ConsumerWidget {
  const _AccountOverview({super.key, required this.scope});

  final FinanceScope scope;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final accounts = ref.watch(financialAccountsProvider(scope));
    final value = accounts.when(
      skipLoadingOnRefresh: false,
      loading: () => 'Loading balances…',
      error: (_, _) => 'Balances unavailable',
      data: (items) {
        final active = items.where((account) => account.isActive).toList();
        if (active.isEmpty) return 'No active accounts';
        final currency = active.first.currency;
        if (active.any((account) => account.currency != currency)) {
          return '${active.length} active accounts';
        }
        final balance = active.fold(
          BigInt.zero,
          (sum, account) => sum + BigInt.from(account.currentBalanceMinor),
        );
        return balance.abs() > BigInt.from(MoneyUtils.maxMinorUnits)
            ? '${active.length} active accounts'
            : MoneyUtils.format(balance.toInt(), currency: currency);
      },
    );
    return AppMetricCard(
      title: 'Finance',
      value: value,
      icon: Icons.account_balance_wallet_outlined,
      onTap: () => context.go(AppRoutes.finance),
    );
  }
}
