import 'package:flutter/material.dart';

import '../../core/constants/feature_availability.dart';
import '../router/app_routes.dart';

class NexuNavigationDestination {
  final String label;
  final String route;
  final IconData icon;
  final IconData selectedIcon;

  const NexuNavigationDestination({
    required this.label,
    required this.route,
    required this.icon,
    required this.selectedIcon,
  });

  static const destinations = [
    NexuNavigationDestination(
      label: 'Home',
      route: AppRoutes.home,
      icon: Icons.home_outlined,
      selectedIcon: Icons.home_rounded,
    ),

    NexuNavigationDestination(
      label: 'Finance',
      route: AppRoutes.finance,
      icon: Icons.account_balance_wallet_outlined,
      selectedIcon: Icons.account_balance_wallet_rounded,
    ),

    if (FeatureAvailability.showDevelopmentModules) ...[
      NexuNavigationDestination(
        label: 'Sales',
        route: AppRoutes.sales,
        icon: Icons.shopping_bag_outlined,
        selectedIcon: Icons.shopping_bag_rounded,
      ),
      NexuNavigationDestination(
        label: 'Stock',
        route: AppRoutes.stock,
        icon: Icons.inventory_2_outlined,
        selectedIcon: Icons.inventory_2_rounded,
      ),
    ],

    NexuNavigationDestination(
      label: 'More',
      route: AppRoutes.more,
      icon: Icons.grid_view_outlined,
      selectedIcon: Icons.grid_view_rounded,
    ),
  ];
}
