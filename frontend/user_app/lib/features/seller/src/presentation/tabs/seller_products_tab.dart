// ignore_for_file: use_build_context_synchronously
import 'package:flutter/material.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';
import '../widgets/add_product_sheet.dart';

class SellerProductsTab extends StatelessWidget {
  const SellerProductsTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final visibleProducts = store.activeProducts;
          return Stack(
            children: [
              Column(
                children: [
                  Padding(
                    padding: pagePadding(context),
                    child: const Align(
                      alignment: Alignment.centerLeft,
                      child: Text(
                        'Manage your product listings',
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    ),
                  ),
                  if (store.loading) const LinearProgressIndicator(minHeight: 2),
                  if (store.errorMessage != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 16,
                        vertical: 6,
                      ),
                      child: Text(
                        store.errorMessage!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ),
                  Expanded(
                    child: RefreshIndicator(
                      onRefresh: store.refreshProducts,
                      child: ListView.separated(
                        padding: pagePadding(context),
                        itemCount: visibleProducts.length,
                        separatorBuilder: (_, _) =>
                            const SizedBox(height: AppSpacing.sm),
                        itemBuilder: (context, index) {
                          final product = visibleProducts[index];
                          final nearExpiryLabel = _nearExpiryLabel(product.expiryDate);
                          return Container(
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                              boxShadow: const [
                                BoxShadow(
                                  color: Color(0x120F172A),
                                  blurRadius: 10,
                                  offset: Offset(0, 4),
                                ),
                              ],
                            ),
                            child: Padding(
                              padding: const EdgeInsets.all(12),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Container(
                                        width: 64,
                                        height: 64,
                                        decoration: BoxDecoration(
                                          borderRadius: BorderRadius.circular(12),
                                          color: const Color(0xFFF1F5F9),
                                          image: (product.imageUrl != null &&
                                                  product.imageUrl!.trim().isNotEmpty)
                                              ? DecorationImage(
                                                  image: NetworkImage(product.imageUrl!.trim()),
                                                  fit: BoxFit.cover,
                                                )
                                              : null,
                                        ),
                                        child: (product.imageUrl == null ||
                                                product.imageUrl!.trim().isEmpty)
                                            ? const Icon(
                                                Icons.inventory_2_outlined,
                                                color: Color(0xFF64748B),
                                              )
                                            : null,
                                      ),
                                      const SizedBox(width: 10),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              product.name,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w800,
                                                fontSize: 16,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(height: 4),
                                            Text(
                                              product.description,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: Color(0xFF334155)),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Switch(
                                        value: product.isActive,
                                        onChanged: (_) =>
                                            store.toggleAvailability(product),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Wrap(
                                    spacing: 6,
                                    runSpacing: 6,
                                    children: [
                                      _InfoChip(
                                        label: product.category,
                                        color: const Color(0xFF475569),
                                      ),
                                      _InfoChip(
                                        label: 'Stock ${product.stock}',
                                        color: const Color(0xFF0EA5E9),
                                      ),
                                      _InfoChip(
                                        label: 'LKR ${product.price.toStringAsFixed(0)}',
                                        color: const Color(0xFF1F7A4D),
                                      ),
                                      _InfoChip(
                                        label: product.isActive ? 'Active' : 'Inactive',
                                        color: product.isActive
                                            ? const Color(0xFF16A34A)
                                            : const Color(0xFF64748B),
                                      ),
                                    ],
                                  ),
                                  if (product.expiryDate != null) ...[
                                    const SizedBox(height: 8),
                                    Text(
                                      'Expiry: ${_formatDate(product.expiryDate)}',
                                      style: const TextStyle(
                                        color: Color(0xFF64748B),
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                  if (nearExpiryLabel != null) ...[
                                    const SizedBox(height: 6),
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEF3C7),
                                        borderRadius: BorderRadius.circular(999),
                                      ),
                                      child: Text(
                                        nearExpiryLabel,
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: AppSpacing.sm),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton.tonalIcon(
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
                                          label: const Text('Update Stock'),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                ],
              ),
              Positioned(
                right: AppSpacing.lg,
                bottom: AppSpacing.lg,
                child: FloatingActionButton(
                  onPressed: () => _openAddProduct(context),
                  child: const Icon(Icons.add),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _openAddProduct(BuildContext context) async {
    await store.ensureProduceCatalogLoaded();
    if (store.produceCatalog.isEmpty) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(store.catalogErrorMessage ?? 'Produce catalog unavailable.')),
        );
      }
      return;
    }

    final added = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: Material(
            color: Colors.white,
            child: AddProductSheet(
              catalogItems: store.produceCatalog,
              onSubmit: (payload) async {
                await store.createProduct(payload);
                final error = store.errorMessage;
                if (error != null && context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(error)),
                  );
                  return false;
                }
                return true;
              },
              onDemandPreview: ({
                required String productName,
                required String category,
                required double price,
                required double stock,
              }) {
                return store.previewDemandForDraft(
                  productName: productName,
                  category: category,
                  price: price,
                  stock: stock,
                );
              },
              onPriceRecommend: ({
                required String productName,
                required String category,
                double? currentPrice,
                double? stockQuantity,
                int? daysToExpiry,
              }) {
                return store.recommendPriceForDraft(
                  productName: productName,
                  category: category,
                  currentPrice: currentPrice,
                  stockQuantity: stockQuantity,
                  daysToExpiry: daysToExpiry,
                );
              },
            ),
          ),
        );
      },
    );

    if (added == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Product added successfully')),
      );
    }
  }

  Future<void> _setStock(BuildContext context, SellerProduct product) async {
    final controller = TextEditingController(text: product.stock.toString());
    var currentStock = product.stock;
    String? errorText;
    final result = await showModalBottomSheet<int>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            final viewInsets = MediaQuery.viewInsetsOf(context);
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  16,
                  8,
                  16,
                  16 + viewInsets.bottom,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Update Stock Quantity',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.name,
                      style: const TextStyle(
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Current Stock',
                            style: TextStyle(
                              color: Color(0xFF475569),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            '$currentStock',
                            style: const TextStyle(
                              color: Color(0xFF0F172A),
                              fontWeight: FontWeight.w800,
                              fontSize: 18,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: currentStock <= 0
                                ? null
                                : () {
                                    setDialogState(() {
                                      currentStock -= 1;
                                      controller.text = currentStock.toString();
                                      errorText = null;
                                    });
                                  },
                            icon: const Icon(Icons.remove),
                            label: const Text('Decrease'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton.tonalIcon(
                            onPressed: () {
                              setDialogState(() {
                                currentStock += 1;
                                controller.text = currentStock.toString();
                                errorText = null;
                              });
                            },
                            icon: const Icon(Icons.add),
                            label: const Text('Increase'),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      decoration: InputDecoration(
                        labelText: 'Set exact quantity',
                        errorText: errorText,
                        prefixIcon: const Icon(Icons.warehouse_outlined),
                      ),
                      onChanged: (value) {
                        final parsed = int.tryParse(value.trim());
                        if (parsed == null || parsed < 0) {
                          setDialogState(() {
                            errorText = 'Stock must be 0 or greater';
                          });
                          return;
                        }
                        setDialogState(() {
                          currentStock = parsed;
                          errorText = null;
                        });
                      },
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              final parsed = int.tryParse(controller.text.trim());
                              if (parsed == null || parsed < 0) {
                                setDialogState(() {
                                  errorText = 'Stock must be 0 or greater';
                                });
                                return;
                              }
                              Navigator.of(context).pop(parsed);
                            },
                            child: const Text('Save Changes'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          },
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
    final formKey = GlobalKey<FormState>();
    SellerDemandSuggestion? demandSuggestion;
    bool checkingDemand = false;

    final updated = await showModalBottomSheet<SellerProduct>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (context) {
        final viewInsets = MediaQuery.viewInsetsOf(context);
        return SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              16,
              8,
              16,
              16 + viewInsets.bottom,
            ),
            child: StatefulBuilder(
              builder: (context, setDialogState) {
                return SingleChildScrollView(
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    const Text(
                      'Edit Product',
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Update product details and pricing information.',
                      style: TextStyle(
                        color: Color(0xFF475569),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    TextFormField(
                      controller: name,
                      decoration: const InputDecoration(
                        labelText: 'Name',
                        prefixIcon: Icon(Icons.sell_outlined),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Name is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: description,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Description',
                        prefixIcon: Icon(Icons.description_outlined),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Description is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: category,
                      decoration: const InputDecoration(
                        labelText: 'Category',
                        prefixIcon: Icon(Icons.category_outlined),
                      ),
                      validator: (v) {
                        if (v == null || v.trim().isEmpty) {
                          return 'Category is required';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      controller: price,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      decoration: const InputDecoration(
                        labelText: 'Price (LKR)',
                        prefixIcon: Icon(Icons.payments_outlined),
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Enter a valid price';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 6),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: checkingDemand
                            ? null
                            : () async {
                                final parsedPrice = double.tryParse(price.text.trim());
                                if (name.text.trim().isEmpty || parsedPrice == null || parsedPrice <= 0) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Enter name and valid price first')),
                                  );
                                  return;
                                }
                                setDialogState(() => checkingDemand = true);
                                final result = await store.previewDemandForDraft(
                                  productName: name.text.trim(),
                                  category: category.text.trim(),
                                  price: parsedPrice,
                                  stock: product.stock.toDouble(),
                                );
                                if (!context.mounted) return;
                                setDialogState(() {
                                  checkingDemand = false;
                                  demandSuggestion = result;
                                });
                              },
                        icon: checkingDemand
                            ? const SizedBox(
                                height: 14,
                                width: 14,
                                child: CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.insights_outlined),
                        label: const Text('Demand Outlook'),
                      ),
                    ),
                    if (demandSuggestion != null)
                      _EditDemandPreview(suggestion: demandSuggestion!),
                    const SizedBox(height: 18),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.of(context).pop(),
                            child: const Text('Cancel'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: FilledButton(
                            onPressed: () {
                              if (!(formKey.currentState?.validate() ?? false)) return;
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
                            child: const Text('Save Changes'),
                          ),
                        ),
                      ],
                    ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        );
      },
    );

    if (updated == null) return;
    await store.saveProduct(updated);
  }

  String? _nearExpiryLabel(DateTime? expiryDate) {
    if (expiryDate == null) return null;

    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    final daysLeft = expiry.difference(today).inDays;

    if (daysLeft == 1) return 'Near Expiry - 50% OFF';
    if (daysLeft == 2) return 'Near Expiry - 20% OFF';
    return null;
  }

  String _formatDate(DateTime? date) {
    if (date == null) return '-';
    final d = DateTime(date.year, date.month, date.day);
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }
}

class _EditDemandPreview extends StatelessWidget {
  const _EditDemandPreview({required this.suggestion});

  final SellerDemandSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Demand: ${suggestion.demandOutlook}',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Action: ${suggestion.action}',
            style: const TextStyle(color: Color(0xFF475569), fontSize: 12),
          ),
          Text(
            'Price band: ${suggestion.priceBand}',
            style: const TextStyle(color: Color(0xFF475569), fontSize: 12),
          ),
          Text(
            'Stock: ${suggestion.stockTarget}',
            style: const TextStyle(color: Color(0xFF475569), fontSize: 12),
          ),
          Text(
            'Timing: ${suggestion.listingTiming}',
            style: const TextStyle(color: Color(0xFF475569), fontSize: 12),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
