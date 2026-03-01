// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/services/token_service.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../../../admin/data/admin_repository.dart';
import '../../application/seller_dashboard_store.dart';

class SellerAccountTab extends StatefulWidget {
  const SellerAccountTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  State<SellerAccountTab> createState() => _SellerAccountTabState();
}

class _SellerAccountTabState extends State<SellerAccountTab> {
  final _adminRepository = AdminRepository();
  bool _switching = false;

  Future<void> _switchToBuyer() async {
    setState(() => _switching = true);
    try {
      await _adminRepository.switchMode('Buyer');
      if (!mounted) return;
      context.go('/dashboard/buyer');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Switch mode failed: $e')));
    } finally {
      if (mounted) setState(() => _switching = false);
    }
  }

  Future<void> _logout() async {
    await TokenService.saveLastLogoutMode('seller');
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: ListView(
        padding: pagePadding(context),
        children: [
          const PremiumSectionTitle(
            title: 'Seller Profile',
            subtitle: 'Manage mode and account settings',
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Store Performance Snapshot',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text('Products: ${widget.store.products.length}'),
                Text('Orders: ${widget.store.orders.length}'),
                Text('Store status: ${widget.store.stats.storeStatusLabel}'),
              ],
            ),
          ),
          const SizedBox(height: AppSpacing.md),
          PremiumPrimaryButton(
            label: 'Switch to Buyer Mode',
            isLoading: _switching,
            leading: const Icon(Icons.swap_horiz_outlined, size: 18),
            onPressed: _switchToBuyer,
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: () => context.go('/driver'),
            icon: const Icon(Icons.delivery_dining_outlined),
            label: const Text('Open Driver Hub'),
          ),
          const SizedBox(height: AppSpacing.sm),
          OutlinedButton.icon(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
            label: const Text('Logout'),
          ),
        ],
      ),
    );
  }
}
