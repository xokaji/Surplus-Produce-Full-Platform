import 'package:flutter/material.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';

class SellerHomeTab extends StatelessWidget {
  const SellerHomeTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final stats = store.stats;
          final topProducts = [...store.activeProducts]..sort((a, b) => b.stock.compareTo(a.stock));
          final recentOrders = store.recentOrders.take(4).toList();

          return RefreshIndicator(
            onRefresh: store.load,
            child: ListView(
              padding: pagePadding(context),
              children: [
                const PremiumSectionTitle(
                  title: 'Seller Overview',
                  subtitle: 'Track orders, revenue and stock health',
                ),
                if (store.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    store.errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFFB45309),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.md,
                  runSpacing: AppSpacing.md,
                  children: [
                    _StatCard(label: 'Revenue', value: 'LKR ${stats.totalRevenue.toStringAsFixed(0)}'),
                    _StatCard(label: 'Orders', value: '${stats.totalOrders}'),
                    _StatCard(label: 'Active Products', value: '${stats.activeProducts}'),
                    _StatCard(label: 'Low Stock', value: '${stats.lowStockProducts}'),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                PremiumSurfaceCard(
                  child: Row(
                    children: [
                      const Icon(Icons.verified_user_outlined, color: Color(0xFF1F7A4D)),
                      const SizedBox(width: AppSpacing.sm),
                      Text('Store Status: ${stats.storeStatusLabel}'),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Quick Actions',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Wrap(
                        spacing: AppSpacing.sm,
                        runSpacing: AppSpacing.sm,
                        children: const [
                          Chip(label: Text('Manage Products')),
                          Chip(label: Text('Update Inventory')),
                          Chip(label: Text('Process Orders')),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Recent Orders',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (recentOrders.isEmpty)
                        const Text('No orders available')
                      else
                        ...recentOrders.map(
                          (o) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(o.id),
                            subtitle: Text('${o.buyerName} • ${o.status.label}'),
                            trailing: Text('LKR ${o.totalAmount.toStringAsFixed(0)}'),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Top Products',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (topProducts.isEmpty)
                        const Text('No products found. Add products through API data.')
                      else
                        ...topProducts.take(4).map(
                          (p) => ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            title: Text(p.name),
                            subtitle: Text('${p.category} • Stock ${p.stock}'),
                            trailing: Text('LKR ${p.price.toStringAsFixed(0)}'),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 160,
      child: PremiumSurfaceCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label, style: const TextStyle(color: Color(0xFF64748B))),
            const SizedBox(height: 6),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
            ),
          ],
        ),
      ),
    );
  }
}
