import 'dart:async';

import 'package:flutter/material.dart';
import 'package:animations/animations.dart';

import '../application/marketplace_store.dart';
import 'tabs/orders_tab.dart';
import 'tabs/profile_tab.dart';
import 'tabs/shop_tab.dart';
import 'wishlist_page.dart';

class MarketplaceShellPage extends StatefulWidget {
  const MarketplaceShellPage({super.key});

  @override
  State<MarketplaceShellPage> createState() => _MarketplaceShellPageState();
}

class _MarketplaceShellPageState extends State<MarketplaceShellPage> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(MarketplaceStore.instance.loadProducts());
    });
  }

  @override
  Widget build(BuildContext context) {
    const tabs = [
      MarketplaceShopTab(),
      OrdersTab(),
      WishlistView(),
      ProfileTab(),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      body: PageTransitionSwitcher(
        duration: const Duration(milliseconds: 280),
        reverse: false,
        transitionBuilder: (child, primaryAnimation, secondaryAnimation) {
          return SharedAxisTransition(
            animation: primaryAnimation,
            secondaryAnimation: secondaryAnimation,
            transitionType: SharedAxisTransitionType.horizontal,
            child: child,
          );
        },
        child: KeyedSubtree(
          key: ValueKey<int>(_currentIndex),
          child: tabs[_currentIndex],
        ),
      ),
      bottomNavigationBar: NavigationBar(
        backgroundColor: Colors.white,
        indicatorColor: const Color(0x1F0F766E),
        shadowColor: const Color(0x120F172A),
        surfaceTintColor: Colors.transparent,
        selectedIndex: _currentIndex,
        height: 72,
        onDestinationSelected: (index) {
          setState(() => _currentIndex = index);
          if (index == 0) {
            unawaited(MarketplaceStore.instance.refreshProducts());
          }
        },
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
            icon: Icon(Icons.person_outline),
            label: 'Profile',
          ),
        ],
      ),
    );
  }
}
