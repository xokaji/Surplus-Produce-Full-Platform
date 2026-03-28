import 'package:animations/animations.dart';
import 'package:flutter/material.dart';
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

  @override
  void initState() {
    super.initState();
    _store = SellerDashboardStore();
    _store.load();
  }

  @override
  void dispose() {
    _store.dispose();
    super.dispose();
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
      bottomNavigationBar: NavigationBar(
        selectedIndex: _currentIndex,
        onDestinationSelected: (index) => setState(() => _currentIndex = index),
        backgroundColor: Colors.white,
        indicatorColor: const Color(0x1F0F766E),
        surfaceTintColor: Colors.transparent,
        height: 72,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Home',
          ),
          NavigationDestination(
            icon: Icon(Icons.inventory_2_outlined),
            label: 'Products',
          ),
          NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Orders',
          ),
          NavigationDestination(
            icon: Icon(Icons.warehouse_outlined),
            label: 'Inventory',
          ),
          NavigationDestination(
            icon: Icon(Icons.delete_sweep_outlined),
            label: 'Garbage',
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
