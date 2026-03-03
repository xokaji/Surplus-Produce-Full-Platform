import 'package:flutter/material.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';

class SellerInventoryTab extends StatelessWidget {
  const SellerInventoryTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final lowStock = store.activeProducts.where((p) => p.stock <= 5).toList()
            ..sort((a, b) => a.stock.compareTo(b.stock));

          return ListView(
            padding: pagePadding(context),
            children: [
              const PremiumSectionTitle(
                title: 'Inventory',
                subtitle: 'Prioritize low stock items first',
              ),
              const SizedBox(height: AppSpacing.md),
              if (lowStock.isEmpty)
                const PremiumSurfaceCard(
                  child: Text('No low stock alerts. Inventory is healthy.'),
                )
              else
                ...lowStock.map(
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
                                  style: const TextStyle(fontWeight: FontWeight.w700),
                                ),
                                const SizedBox(height: 4),
                                Text('Current stock: ${product.stock}'),
                              ],
                            ),
                          ),
                          OutlinedButton(
                            onPressed: () => _openQuickStockEdit(context, product.id, product.stock),
                            child: const Text('Refill'),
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

  Future<void> _openQuickStockEdit(BuildContext context, String productId, int currentStock) async {
    final controller = TextEditingController(text: currentStock.toString());
    final value = await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Update Stock'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Quantity'),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () => Navigator.of(context).pop(int.tryParse(controller.text.trim())),
              child: const Text('Save'),
            ),
          ],
        );
      },
    );
    if (value == null) return;
    final product = store.activeProducts.where((p) => p.id == productId).firstOrNull;
    if (product == null) return;
    await store.updateStock(product, value);
  }
}
