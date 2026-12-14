import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'app_sidebar.dart';
import 'premium_bottom_navigation.dart';

class AppShell extends StatelessWidget {
  final StatefulNavigationShell navigationShell;

  const AppShell({super.key, required this.navigationShell});

  void _selectDestination(int index) {
    navigationShell.goBranch(
      index,

      initialLocation: index == navigationShell.currentIndex,
    );
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth;

        final useSidebar = width >= 600;

        final expandedSidebar = width >= 1024;

        return Scaffold(
          body: Row(
            children: [
              if (useSidebar)
                AppSidebar(
                  selectedIndex: navigationShell.currentIndex,

                  onDestinationSelected: _selectDestination,

                  expanded: expandedSidebar,
                ),

              Expanded(child: navigationShell),
            ],
          ),

          bottomNavigationBar: useSidebar
              ? null
              : PremiumBottomNavigation(
                  selectedIndex: navigationShell.currentIndex,

                  onDestinationSelected: _selectDestination,
                ),
        );
      },
    );
  }
}
