import 'package:flutter/material.dart';

import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerGarbageTab extends StatelessWidget {
  const SellerGarbageTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final garbageProducts = store.garbageProducts;

          return ListView(
            padding: pagePadding(context),
            children: [
              const PremiumSectionTitle(
                title: 'Garbage',
                subtitle: 'Expired products are moved here automatically',
              ),
              const SizedBox(height: AppSpacing.md),
              if (garbageProducts.isNotEmpty)
                Align(
                  alignment: Alignment.centerRight,
                  child: OutlinedButton.icon(
                    onPressed: () => _cleanAll(context),
                    icon: const Icon(Icons.delete_sweep_outlined),
                    label: const Text('Clean All'),
                  ),
                ),
              if (garbageProducts.isEmpty)
                const PremiumSurfaceCard(
                  child: Text('No expired products to clean.'),
                )
              else
                ...garbageProducts.map(
                  (product) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: PremiumSurfaceCard(
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  product.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  'Expired on ${_formatDate(product.expiryDate)}',
                                  style: const TextStyle(
                                    color: Color(0xFF991B1B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          OutlinedButton.icon(
                            onPressed: () => _deleteOne(context, product),
                            icon: const Icon(Icons.delete_outline),
                            label: const Text('Clean'),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteOne(BuildContext context, SellerProduct product) async {
    await store.deleteProduct(product);
    if (!context.mounted) return;
    final message = store.errorMessage ?? 'Expired product cleaned.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _cleanAll(BuildContext context) async {
    await store.clearExpiredProducts();
    if (!context.mounted) return;
    final message = store.errorMessage ?? 'All expired products cleaned.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '-';
    final d = DateTime(date.year, date.month, date.day);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}
