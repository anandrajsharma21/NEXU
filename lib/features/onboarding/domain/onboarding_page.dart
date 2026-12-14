import 'package:flutter/material.dart';

class OnboardingPage {
  final String category;
  final String title;
  final String description;
  final IconData icon;
  final List<String> features;

  const OnboardingPage({
    required this.category,
    required this.title,
    required this.description,
    required this.icon,
    required this.features,
  });

  static const List<OnboardingPage> pages = [
    OnboardingPage(
      category: 'SMART FINANCE',
      title: 'Your money.\nYour control.',
      description:
          'Track every rupee, manage expenses and '
          'take control of your business finances.',
      icon: Icons.account_balance_wallet_outlined,
      features: [
        'Real-time financial overview',
        'Smart expense tracking',
        'Detailed financial reports',
      ],
    ),

    OnboardingPage(
      category: 'SMART INVENTORY',
      title: 'Smarter stock.\nBetter business.',
      description:
          'Manage products, monitor stock levels and '
          'never miss a business opportunity.',
      icon: Icons.inventory_2_outlined,
      features: [
        'Real-time stock tracking',
        'Low stock alerts',
        'Inventory management',
      ],
    ),

    OnboardingPage(
      category: 'BUSINESS INTELLIGENCE',
      title: 'See beyond\nthe numbers.',
      description:
          'Understand your performance and make '
          'smarter business decisions.',
      icon: Icons.insights_rounded,
      features: [
        'Powerful business analytics',
        'Actionable insights',
        'Performance tracking',
      ],
    ),
  ];
}
