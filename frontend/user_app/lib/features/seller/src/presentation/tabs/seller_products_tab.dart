import 'package:flutter/material.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerProductsTab extends StatelessWidget {
  const SellerProductsTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          return Column(
            children: [
              Padding(
                padding: pagePadding(context),
                child: const PremiumSectionTitle(
                  title: 'My Products',
                  subtitle: 'Synced with /api/produce/my',
                ),
              ),
              if (store.loading) const LinearProgressIndicator(minHeight: 2),
              if (store.errorMessage != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                  child: Text(
                    store.errorMessage!,
                    style: const TextStyle(color: Color(0xFFB45309)),
                  ),
                ),
              Expanded(
                child: RefreshIndicator(
                  onRefresh: store.refreshProducts,
                  child: ListView.separated(
                    padding: pagePadding(context),
                    itemCount: store.products.length,
                    separatorBuilder: (_, _) => const SizedBox(height: AppSpacing.sm),
                    itemBuilder: (context, index) {
                      final product = store.products[index];
                      return PremiumSurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    product.name,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                Switch(
                                  value: product.isActive,
                                  onChanged: (_) => store.toggleAvailability(product),
                                ),
                              ],
                            ),
                            Text(product.description, maxLines: 2, overflow: TextOverflow.ellipsis),
                            const SizedBox(height: 6),
                            Text(
                              '${product.category} • Stock ${product.stock} • LKR ${product.price.toStringAsFixed(0)}',
                              style: const TextStyle(color: Color(0xFF64748B)),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _editProduct(context, product),
                                    icon: const Icon(Icons.edit_outlined),
                                    label: const Text('Edit'),
                                  ),
                                ),
                                const SizedBox(width: AppSpacing.sm),
                                Expanded(
                                  child: OutlinedButton.icon(
                                    onPressed: () => _setStock(context, product),
                                    icon: const Icon(Icons.warehouse_outlined),
                                    label: const Text('Stock'),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _setStock(BuildContext context, SellerProduct product) async {
    final controller = TextEditingController(text: product.stock.toString());
    final result = await showDialog<int>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Update Stock'),
          content: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(labelText: 'Stock Quantity'),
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
    if (result == null) return;
    await store.updateStock(product, result);
  }

  Future<void> _editProduct(BuildContext context, SellerProduct product) async {
    final name = TextEditingController(text: product.name);
    final price = TextEditingController(text: product.price.toStringAsFixed(2));
    final description = TextEditingController(text: product.description);
    final category = TextEditingController(text: product.category);

    final updated = await showDialog<SellerProduct>(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('Edit Product'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(controller: name, decoration: const InputDecoration(labelText: 'Name')),
                TextField(
                  controller: description,
                  decoration: const InputDecoration(labelText: 'Description'),
                ),
                TextField(
                  controller: category,
                  decoration: const InputDecoration(labelText: 'Category'),
                ),
                TextField(
                  controller: price,
                  keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(labelText: 'Price'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.of(context).pop(), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final parsedPrice = double.tryParse(price.text.trim());
                if (parsedPrice == null) return;
                Navigator.of(context).pop(
                  product.copyWith(
                    name: name.text.trim(),
                    description: description.text.trim(),
                    category: category.text.trim(),
                    price: parsedPrice,
                  ),
                );
              },
              child: const Text('Save'),
            ),
          ],
        );
      },
    );

    if (updated == null) return;
    await store.saveProduct(updated);
  }
}
