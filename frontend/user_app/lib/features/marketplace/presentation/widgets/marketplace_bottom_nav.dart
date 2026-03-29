import 'package:flutter/material.dart';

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
        selectedIndex: selectedIndex.clamp(0, 4),
      height: 72,
      onDestinationSelected: (index) =>
          MarketplaceShellPage.openTab(context, index),
      destinations: const [
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          label: 'Shop',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          label: 'Orders',
        ),
        NavigationDestination(
          icon: Icon(Icons.favorite_border),
          label: 'Wishlist',
        ),
        NavigationDestination(
          icon: Icon(Icons.shopping_cart_outlined),
          label: 'Cart',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          label: 'Profile',
        ),
      ],
    );
  }
}
