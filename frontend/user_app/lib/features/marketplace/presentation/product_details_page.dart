import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import 'dart:math' as math;

import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../application/marketplace_store.dart';
import '../data/marketplace_repository.dart';
import '../domain/marketplace_product.dart';
import 'widgets/marketplace_bottom_nav.dart';

class ProductDetailsPage extends StatefulWidget {
  const ProductDetailsPage({super.key, required this.productId, this.initial});

  final String productId;
  final MarketplaceProduct? initial;

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  final _repository = MarketplaceRepository();

  late Future<MarketplaceProduct> _future;

  @override
  void initState() {
    super.initState();
    _future = _repository.getProductById(id: widget.productId);
    _future.then(MarketplaceStore.instance.upsertProduct).catchError((_) {});
  }

  void _setCartQuantity(String productId, int desiredQty) {
    MarketplaceStore.instance.setCartQuantity(productId, desiredQty);
  }

  Future<void> _openQuantitySheet({
    required MarketplaceProduct product,
    required bool goToCheckout,
  }) async {
    final store = MarketplaceStore.instance;

    final stockMax = product.stockQuantity == null
        ? 99
        : math.max(1, product.stockQuantity!.floor());

    final initialQtyInCart = store.cartQuantity(product.id);
    var qty = math.min(
      stockMax,
      math.max(1, initialQtyInCart == 0 ? 1 : initialQtyInCart),
    );

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: const Color(0xFFF6FAF7),
      builder: (context) {
        final theme = Theme.of(context);
        return SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * 0.5,
            child: StatefulBuilder(
              builder: (context, setModalState) {
                return Padding(
                  padding: pagePadding(context),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        goToCheckout ? 'Buy Now' : 'Add to Cart',
                        style: theme.textTheme.titleLarge?.copyWith(
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        product.title,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 12),
                      PremiumSurfaceCard(
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const Text(
                                    'Quantity',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    'LKR ${product.price.toStringAsFixed(2)} / ${product.unit}',
                                    style: const TextStyle(
                                      color: Color(0xFF1F7A4D),
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  if (product.stockQuantity != null) ...[
                                    const SizedBox(height: 6),
                                    Text(
                                      'Available: ${stockMax.toString()} ${product.unit}',
                                      style: TextStyle(
                                        color: Colors.grey.shade700,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                            IconButton.filledTonal(
                              onPressed: qty <= 1
                                  ? null
                                  : () => setModalState(() => qty -= 1),
                              icon: const Icon(Icons.remove),
                            ),
                            const SizedBox(width: 6),
                            SizedBox(
                              width: 52,
                              child: Center(
                                child: Text(
                                  '$qty',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            IconButton.filledTonal(
                              onPressed: qty >= stockMax
                                  ? null
                                  : () => setModalState(() => qty += 1),
                              icon: const Icon(Icons.add),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      PremiumSurfaceCard(
                        child: Row(
                          children: [
                            const Text(
                              'Total',
                              style: TextStyle(fontWeight: FontWeight.w800),
                            ),
                            const Spacer(),
                            Text(
                              'LKR ${(product.price * qty).toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w900,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Spacer(),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context, false),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: PremiumPrimaryButton(
                              label: goToCheckout
                                  ? 'Continue'
                                  : (initialQtyInCart > 0
                                        ? 'Update Cart'
                                        : 'Add to Cart'),
                              leading: Icon(
                                goToCheckout
                                    ? Icons.payments_outlined
                                    : Icons.add_shopping_cart_outlined,
                                size: 18,
                              ),
                              onPressed: () => Navigator.pop(context, true),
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
        );
      },
    );

    if (confirmed != true || !mounted) return;

    _setCartQuantity(product.id, qty);

    if (goToCheckout) {
      context.push('/marketplace/checkout');
      return;
    }

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Cart updated: ${product.title} × $qty'),
        duration: const Duration(milliseconds: 900),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/buyer'),
        ),
        title: const Text('Product Details'),
      ),
      bottomNavigationBar: const MarketplaceBottomNav(selectedIndex: 0),
      body: FutureBuilder<MarketplaceProduct>(
        future: _future,
        builder: (context, snapshot) {
          final product = snapshot.data ?? widget.initial;

          if (snapshot.connectionState == ConnectionState.waiting &&
              product == null) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError && product == null) {
            return Center(
              child: Padding(
                padding: pagePadding(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text('Failed to load product details.'),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: () {
                        setState(() {
                          _future = _repository.getProductById(
                            id: widget.productId,
                          );
                        });
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            );
          }

          if (product == null) {
            return const Center(child: Text('Product not found.'));
          }

          final gallery = <String>[
            product.imageUrl,
            ...product.galleryImageUrls,
          ].where((e) => e.trim().isNotEmpty).toList();

          final canPurchase = product.inStock && !product.isOwnedByCurrentUser;

          return AnimatedBuilder(
            animation: MarketplaceStore.instance,
            builder: (context, _) {
              final qtyInCart = MarketplaceStore.instance.cartQuantity(
                product.id,
              );

              return ListView(
                padding: pagePadding(context),
                children: [
                  PremiumSurfaceCard(
                    padding: EdgeInsets.zero,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: AspectRatio(
                        aspectRatio: 16 / 10,
                        child: PageView.builder(
                          itemCount: gallery.length,
                          itemBuilder: (context, index) {
                            final url = gallery[index];
                            return Image.network(
                              url,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: const Color(0xFFDCE7DF),
                                child: const Center(
                                  child: Icon(
                                    Icons.image_not_supported_outlined,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  Text(
                    product.title,
                    style: theme.textTheme.headlineSmall?.copyWith(
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'LKR ${product.price.toStringAsFixed(2)} / ${product.unit}',
                    style: theme.textTheme.titleMedium?.copyWith(
                      color: const Color(0xFF1F7A4D),
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      const Icon(
                        Icons.star_rounded,
                        color: Colors.amber,
                        size: 18,
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${product.rating} (${product.reviews} reviews)',
                        style: theme.textTheme.bodyMedium,
                      ),
                      const Spacer(),
                      if (product.isOrganic)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFF1F7A4D),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: const Text(
                            'Organic',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.md),
                  if (product.isOwnedByCurrentUser) ...[
                    PremiumSurfaceCard(
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, size: 18),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              "You can't buy products from your own store.",
                              style: TextStyle(color: Colors.grey.shade700),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                  ],
                  PremiumSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Details',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 10),
                        _detailRow('Category', product.category),
                        _detailRow(
                          'Availability',
                          product.inStock ? 'In stock' : 'Out of stock',
                        ),
                        if (product.stockQuantity != null)
                          _detailRow(
                            'Stock',
                            '${_formatQuantity(product.stockQuantity!)} ${product.unit}',
                          ),
                        if (product.expiryDate != null)
                          _detailRow(
                            'Expiry',
                            _formatDate(product.expiryDate!),
                          ),
                        _detailRow(
                          'Store',
                          product.storeName?.trim().isNotEmpty == true
                              ? product.storeName!.trim()
                              : 'Seller store',
                        ),
                        _detailRow('Location', product.location),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),
                  PremiumSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Description',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: 10),
                        Text(
                          product.description?.trim().isNotEmpty == true
                              ? product.description!.trim()
                              : 'No description provided.',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.lg),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: canPurchase
                              ? () => _openQuantitySheet(
                                  product: product,
                                  goToCheckout: false,
                                )
                              : null,
                          icon: const Icon(Icons.add_shopping_cart_outlined),
                          label: Text(
                            qtyInCart > 0
                                ? 'In Cart ($qtyInCart)'
                                : 'Add to Cart',
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: PremiumPrimaryButton(
                          label: 'Buy Now',
                          leading: const Icon(
                            Icons.payments_outlined,
                            size: 18,
                          ),
                          onPressed: canPurchase
                              ? () => _openQuantitySheet(
                                  product: product,
                                  goToCheckout: true,
                                )
                              : null,
                        ),
                      ),
                    ],
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  String _formatQuantity(double quantity) {
    return quantity == quantity.truncateToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity.toStringAsFixed(2);
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 90,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final d = date.toLocal();
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }
}
