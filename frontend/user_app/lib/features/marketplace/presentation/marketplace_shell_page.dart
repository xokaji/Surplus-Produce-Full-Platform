import 'dart:async';

import 'package:flutter/material.dart';
import 'package:animations/animations.dart';
import 'package:go_router/go_router.dart';

import '../application/marketplace_store.dart';
import 'tabs/orders_tab.dart';
import 'tabs/profile_tab.dart';
import 'tabs/shop_tab.dart';
import 'cart_page.dart';

class MarketplaceShellPage extends StatefulWidget {
  const MarketplaceShellPage({super.key});

  static int _pendingInitialIndex = 0;

  static void openTab(BuildContext context, int index) {
    _pendingInitialIndex = index.clamp(0, 3);
    context.go('/dashboard/buyer');
  }

  @override
  State<MarketplaceShellPage> createState() => _MarketplaceShellPageState();
}

class _MarketplaceShellPageState extends State<MarketplaceShellPage> {
  int _currentIndex = MarketplaceShellPage._pendingInitialIndex;

  @override
  void initState() {
    super.initState();
    MarketplaceShellPage._pendingInitialIndex = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(MarketplaceStore.instance.loadProducts());
    });
  }

  @override
  Widget build(BuildContext context) {
    const tabs = [
      MarketplaceShopTab(),
      OrdersTab(),
      CartView(),
      ProfileTab(),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Padding(
          padding: EdgeInsets.only(left: 12),
          child: Text(
            'Surplify',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1F7A4D),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: AnimatedBuilder(
              animation: MarketplaceStore.instance,
              builder: (context, _) => IconButton(
                onPressed: () => setState(() => _currentIndex = 3),
                icon: Badge.count(
                  count: MarketplaceStore.instance.cartCount,
                  isLabelVisible: MarketplaceStore.instance.cartCount > 0,
                  child: const Icon(Icons.shopping_cart_outlined),
                ),
              ),
            ),
          ),
        ],
      ),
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
      bottomNavigationBar: AnimatedBuilder(
        animation: MarketplaceStore.instance,
        builder: (context, _) {
          return NavigationBar(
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
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                label: 'Shop',
              ),
              const NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                label: 'Orders',
              ),
              NavigationDestination(
                icon: Badge.count(
                  count: MarketplaceStore.instance.cartCount,
                  isLabelVisible: MarketplaceStore.instance.cartCount > 0,
                  child: const Icon(Icons.shopping_cart_outlined),
                ),
                label: 'Cart',
              ),
              const NavigationDestination(
                icon: Icon(Icons.person_outline),
                label: 'Profile',
              ),
            ],
          );
        },
      ),
    );
  }
}
