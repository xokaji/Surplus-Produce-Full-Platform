import 'dart:async';

import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
import '../../../../core/ui/dashboard_mode_switcher.dart';
import '../application/seller_dashboard_store.dart';
import 'tabs/seller_account_tab.dart';
import 'tabs/seller_garbage_tab.dart';
import 'tabs/seller_home_tab.dart';
import 'tabs/seller_inventory_tab.dart';
import 'tabs/seller_orders_tab.dart';
import 'tabs/seller_products_tab.dart';

class SellerShellPage extends StatefulWidget {
  const SellerShellPage({super.key});

  @override
  State<SellerShellPage> createState() => _SellerShellPageState();
}

class _SellerShellPageState extends State<SellerShellPage> {
  int _currentIndex = 0;
  late final SellerDashboardStore _store;
  Timer? _ordersPollTimer;

  @override
  void initState() {
    super.initState();
    _store = SellerDashboardStore();
    unawaited(_loadAndStartPolling());
  }

  @override
  void dispose() {
    _ordersPollTimer?.cancel();
    _store.dispose();
    super.dispose();
  }

  Future<void> _loadAndStartPolling() async {
    await _store.load();
    if (!mounted) return;
    _ordersPollTimer?.cancel();
    _ordersPollTimer = Timer.periodic(const Duration(seconds: 10), (_) {
      unawaited(_refreshOrdersWithAlert());
    });
  }

  Future<void> _refreshOrdersWithAlert() async {
    final hasNewOrder = await _store.refreshOrdersWithAlert();
    if (!mounted || !hasNewOrder) return;

    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: const Text('New order received in your store.'),
          duration: const Duration(seconds: 4),
          action: SnackBarAction(
            label: 'View',
            onPressed: () => setState(() => _currentIndex = 2),
          ),
        ),
      );
  }

  @override
  Widget build(BuildContext context) {
    final tabs = [
      SellerHomeTab(store: _store),
      SellerProductsTab(store: _store),
      SellerOrdersTab(store: _store),
      SellerInventoryTab(store: _store),
      SellerGarbageTab(store: _store),
      SellerAccountTab(store: _store),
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
            child: IconButton(
              onPressed: () => setState(() => _currentIndex = 3),
              tooltip: 'Inventory',
              icon: const Icon(Icons.warehouse_outlined),
            ),
          ),
        ],
      ),
      body: PageTransitionSwitcher(
        duration: const Duration(milliseconds: 280),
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
          final expiredCount = _store.garbageProducts.length;
          return NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) =>
                setState(() => _currentIndex = index),
            backgroundColor: Colors.white,
            indicatorColor: const Color(0x1F0F766E),
            surfaceTintColor: Colors.transparent,
            height: 72,
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.dashboard_outlined),
                label: 'Home',
              ),
              const NavigationDestination(
                icon: Icon(Icons.inventory_2_outlined),
                label: 'Products',
              ),
              const NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                label: 'Orders',
              ),
              const NavigationDestination(
                icon: Icon(Icons.warehouse_outlined),
                label: 'Inventory',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: expiredCount > 0,
                  label: Text('$expiredCount'),
                  backgroundColor: const Color(0xFFDC2626),
                  child: const Icon(Icons.delete_sweep_outlined),
                ),
                label: 'Garbage',
              ),
              DashboardModeSwitcher.profileDestination(
                context,
                currentMode: DashboardMode.seller,
              ),
            ],
          );
        },
      ),
    );
  }
}
