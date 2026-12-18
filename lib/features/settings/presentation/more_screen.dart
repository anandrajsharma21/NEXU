import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/router/app_routes.dart';

import '../../../core/constants/app_constants.dart';
import '../../../core/constants/feature_availability.dart';
import '../../../core/localization/app_strings.dart';
import '../../../core/localization/language_picker.dart';
import '../../../core/theme/app_theme_context.dart';
import '../../../core/widgets/app_widgets.dart';
import '../../../core/security/app_permission.dart';
import '../../inventory/presentation/inventory_provider.dart';
import '../../workspace/presentation/providers/workspace_provider.dart';

import '../../workspace/presentation/widgets/workspace_invitation_button.dart';
import '../../workspace/presentation/widgets/workspace_export_card.dart';
import 'widgets/account_profile_card.dart';
import 'widgets/logout_button.dart';
import 'widgets/subscription_card.dart';

class MoreScreen extends StatelessWidget {
  const MoreScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final strings = AppStrings.of(context);
    return Scaffold(
      appBar: AppBar(
        title: Text(strings.text(AppText.more)),
        actions: [
          if (FeatureAvailability.showDevelopmentModules)
            Consumer(
              builder: (context, ref, _) {
                if (ref.watch(inventoryScopeProvider) == null) {
                  return const SizedBox.shrink();
                }
                return IconButton(
                  tooltip: 'Stock alerts',
                  icon: const Icon(Icons.notifications_none),
                  onPressed: () => context.push(AppRoutes.notifications),
                );
              },
            ),
        ],
      ),

      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),

          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 1100),

              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,

                children: [
                  // ACCOUNT PROFILE

                  const AccountProfileCard(),
                  if (FeatureAvailability.showDevelopmentModules)
                    const SubscriptionCard(),

                  const SizedBox(height: 32),

                  if (FeatureAvailability.showDevelopmentModules) ...[
                    // BUSINESS MODULES
                    const AppSectionHeader(
                      title: 'Business management',

                      subtitle: 'Everything your business needs.',
                    ),

                    const SizedBox(height: 16),

                    const AppBentoGrid(
                      children: [
                        _ModuleCard(
                          title: 'Customers',
                          icon: Icons.people_outline,
                          route: AppRoutes.customers,
                        ),

                        _ModuleCard(
                          title: 'Suppliers',
                          icon: Icons.local_shipping_outlined,
                          route: AppRoutes.suppliers,
                        ),

                        _ModuleCard(
                          title: 'Employees',
                          route: AppRoutes.employees,
                          icon: Icons.badge_outlined,
                        ),

                        _ModuleCard(
                          title: 'Purchases',
                          icon: Icons.shopping_cart_outlined,
                          route: AppRoutes.purchases,
                        ),

                        _ModuleCard(
                          title: 'Invoices and GST',
                          icon: Icons.receipt_long_outlined,
                          route: AppRoutes.invoices,
                        ),

                        _ModuleCard(
                          title: 'Accounting',
                          icon: Icons.calculate_outlined,
                          route: AppRoutes.accounting,
                        ),

                        _ModuleCard(
                          title: 'Reports',
                          icon: Icons.bar_chart_rounded,
                          route: AppRoutes.reports,
                        ),

                        _ModuleCard(
                          title: 'Budgets',
                          icon: Icons.savings_outlined,
                          route: AppRoutes.reports,
                        ),
                      ],
                    ),

                    const SizedBox(height: 32),
                  ],

                  const AppSectionHeader(
                    title: 'Business settings',
                    subtitle: 'Manage your current workspace',
                  ),

                  const SizedBox(height: 12),

                  AppCard(
                    onTap: () {
                      context.push(AppRoutes.businessProfile);
                    },

                    child: const Row(
                      children: [
                        Icon(Icons.business_rounded, size: 28),

                        SizedBox(width: 16),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,

                            children: [
                              Text(
                                'Business profile',

                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),

                              SizedBox(height: 4),

                              Text('Identity, contact and tax details'),
                            ],
                          ),
                        ),

                        Icon(Icons.chevron_right_rounded),
                      ],
                    ),
                  ),

                  const WorkspaceExportCard(),
                  const SizedBox(height: 24),

                  Consumer(
                    builder: (context, ref, _) =>
                        ref.watch(
                          hasPermissionProvider(AppPermission.viewMembers),
                        )
                        ? AppCard(
                            onTap: () =>
                                context.push(AppRoutes.workspaceMembers),
                            child: const ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.groups_outlined),
                              title: Text('Workspace members'),
                              subtitle: Text('Roles and access'),
                              trailing: Icon(Icons.chevron_right_rounded),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),

                  const WorkspaceInvitationButton(create: true),
                  const WorkspaceInvitationButton(),
                  const SizedBox(height: 24),

                  // PERSONALIZATION
                  const AppSectionHeader(title: 'Personalization'),

                  const SizedBox(height: 16),

                  AppCard(
                    onTap: () {
                      context.push(AppRoutes.appearance);
                    },

                    child: Row(
                      children: [
                        Container(
                          width: 48,
                          height: 48,

                          decoration: BoxDecoration(
                            color: context.primary.withValues(alpha: 0.10),

                            borderRadius: BorderRadius.circular(14),
                          ),

                          child: Icon(
                            Icons.palette_outlined,
                            color: context.primary,
                          ),
                        ),

                        const SizedBox(width: 16),

                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,

                            children: [
                              Text(
                                strings.text(AppText.appearance),

                                style: context.typography.titleMedium,
                              ),

                              const SizedBox(height: 4),

                              Text(
                                'Theme and design style',

                                style: context.typography.bodySmall?.copyWith(
                                  color: context.secondaryText,
                                ),
                              ),
                            ],
                          ),
                        ),

                        Icon(
                          Icons.chevron_right_rounded,

                          color: context.secondaryText,
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                  const AppCard(child: LanguagePicker()),
                  const SizedBox(height: 32),

                  // ACCOUNT MANAGEMENT
                  const AppSectionHeader(
                    title: 'Account',

                    subtitle: 'Manage your current session.',
                  ),

                  const SizedBox(height: 16),

                  const LogoutButton(),

                  const SizedBox(height: 16),

                  AppCard(
                    onTap: () => showLicensePage(
                      context: context,
                      applicationName: 'NEXU',
                      applicationVersion: AppConstants.appVersion,
                    ),
                    child: const ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(Icons.description_outlined),
                      title: Text('Open-source licenses'),
                      trailing: Icon(Icons.chevron_right_rounded),
                    ),
                  ),

                  const SizedBox(height: 32),

                  // APPLICATION VERSION
                  Center(
                    child: Text(
                      'NEXU v${AppConstants.appVersion}',

                      style: context.typography.bodySmall?.copyWith(
                        color: context.secondaryText,
                      ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

// ==================================================
// BUSINESS MODULE CARD
// ==================================================

class _ModuleCard extends StatelessWidget {
  final String title;
  final IconData icon;
  final String route;

  const _ModuleCard({
    required this.title,
    required this.icon,
    required this.route,
  });

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: const EdgeInsets.all(18),
      onTap: () => context.push(route),

      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,

        children: [
          Container(
            width: 48,
            height: 48,

            decoration: BoxDecoration(
              color: context.primary.withValues(alpha: 0.10),

              borderRadius: BorderRadius.circular(14),
            ),

            child: Icon(icon, color: context.primary),
          ),

          const SizedBox(height: 16),

          Text(
            title,

            style: context.typography.titleSmall?.copyWith(
              fontWeight: FontWeight.w700,
            ),
          ),

          const SizedBox(height: 6),

          Text(
            'Manage ${title.toLowerCase()}',

            style: context.typography.bodySmall?.copyWith(
              color: context.secondaryText,
            ),
          ),
        ],
      ),
    );
  }
}
