import 'package:flutter/material.dart';

import '../../../../core/ui/dashboard_mode_switcher.dart';
import '../marketplace_shell_page.dart';

class MarketplaceBottomNav extends StatelessWidget {
  const MarketplaceBottomNav({super.key, required this.selectedIndex});

  final int selectedIndex;

  @override
  Widget build(BuildContext context) {
    return NavigationBar(
      backgroundColor: Colors.white,
      indicatorColor: const Color(0x1F0F766E),
      shadowColor: const Color(0x120F172A),
      surfaceTintColor: Colors.transparent,
      selectedIndex: selectedIndex.clamp(0, 3),
      height: 72,
      onDestinationSelected: (index) =>
          MarketplaceShellPage.openTab(context, index),
      destinations: [
        const NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          label: 'Shop',
        ),
        const NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          label: 'Orders',
        ),
        const NavigationDestination(
          icon: Icon(Icons.shopping_cart_outlined),
          label: 'Cart',
        ),
        DashboardModeSwitcher.profileDestination(
          context,
          currentMode: DashboardMode.buyer,
        ),
      ],
    );
  }
}
