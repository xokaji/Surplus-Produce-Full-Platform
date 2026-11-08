import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/dashboard_mode_switcher.dart';
import '../application/marketplace_store.dart';
import 'cart_page.dart';
import 'tabs/orders_tab.dart';
import 'tabs/profile_tab.dart';
import 'tabs/shop_tab.dart';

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
  final MarketplaceStore _store = MarketplaceStore.instance;

  @override
  void initState() {
    super.initState();
    MarketplaceShellPage._pendingInitialIndex = 0;
    _store.addListener(_onStoreChanged);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_store.loadProducts());
    });
  }

  @override
  void dispose() {
    _store.removeListener(_onStoreChanged);
    super.dispose();
  }

  void _onStoreChanged() {
    if (!mounted) return;
    final syncErr = _store.consumeCartSyncError();
    if (syncErr != null && syncErr.isNotEmpty) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(
          SnackBar(
            content: Text(syncErr),
            backgroundColor: const Color(0xFFB91C1C),
            behavior: SnackBarBehavior.floating,
          ),
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    const tabs = [MarketplaceShopTab(), OrdersTab(), CartView(), ProfileTab()];

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Padding(
          padding: EdgeInsets.only(left: 8),
          child: Text(
            'Surplify',
            style: TextStyle(
              fontSize: 24,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1F7A4D),
            ),
          ),
        ),
        actions: [
          if (_currentIndex == 0) ...[
            const DashboardModeSwitcher.compact(
              currentMode: DashboardMode.buyer,
            ),
            const SizedBox(width: 4),
          ],
          Padding(
            padding: const EdgeInsets.only(right: 10),
            child: AnimatedBuilder(
              animation: _store,
              builder: (context, _) => IconButton(
                tooltip: 'Open Cart',
                onPressed: () => setState(() => _currentIndex = 2),
                icon: Badge.count(
                  count: _store.cartCount,
                  isLabelVisible: _store.cartCount > 0,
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
        animation: _store,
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
                unawaited(_store.refreshProducts());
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
                  count: _store.cartCount,
                  isLabelVisible: _store.cartCount > 0,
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
