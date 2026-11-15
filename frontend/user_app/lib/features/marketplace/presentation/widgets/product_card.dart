import 'package:flutter/material.dart';

import '../../../../core/ui/premium_widgets.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../application/marketplace_store.dart';
import '../../domain/marketplace_product.dart';
import 'store_conflict_dialog.dart';

class ProductCard extends StatelessWidget {
  final MarketplaceProduct product;
  final VoidCallback? onTap;

  const ProductCard({
    super.key,
    required this.product,
    this.onTap,
  });

  Future<void> _handleAddToCart(BuildContext context) async {
    final store = MarketplaceStore.instance;
    if (store.isDifferentStore(product)) {
      final confirmed = await showStoreConflictDialog(
        context,
        currentStoreName: store.currentCartStoreName ?? 'another store',
        newStoreName: product.storeName ?? 'this store',
      );
      if (!confirmed) return;
      await store.clearCart(syncToBackend: true);
    }
    store.addToCart(product.id);
  }

  String _stockLabel(MarketplaceProduct p) {
    if (!p.inStock) return 'Out of stock';
    final qty = p.stockQuantity;
    if (qty == null) return 'In stock';
    final formatted = qty == qty.truncateToDouble()
        ? qty.toStringAsFixed(0)
        : qty.toStringAsFixed(1);
    if (qty <= 5) {
      return 'Only $formatted ${p.unit} left';
    }
    return '$formatted ${p.unit} available';
  }

  @override
  Widget build(BuildContext context) {
    final hasDiscount = product.hasDiscount;
    final discountBadgeLabel = product.discountPercent >= 50
        ? '-${product.discountPercent}% RESCUE'
        : '-${product.discountPercent}% NEAR EXPIRY';
    final lowStock =
        product.stockQuantity != null &&
        product.stockQuantity! > 0 &&
        product.stockQuantity! <= 5;

    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: PremiumSurfaceCard(
        padding: EdgeInsets.zero,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              height: 132,
              width: double.infinity,
              child: Stack(
                children: [
                  ClipRRect(
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(16),
                    ),
                    child: SizedBox.expand(
                      child: product.imageUrl.trim().isEmpty
                          ? Container(
                              color: const Color(0xFFDCE7DF),
                              child: const Center(
                                child: Icon(
                                  Icons.eco_outlined,
                                  color: Color(0xFF1F7A4D),
                                  size: 32,
                                ),
                              ),
                            )
                          : Image.network(
                              product.imageUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, _, _) => Container(
                                color: const Color(0xFFDCE7DF),
                                child: const Center(
                                  child: Icon(
                                    Icons.image_not_supported_outlined,
                                    color: Color(0xFF475569),
                                  ),
                                ),
                              ),
                            ),
                    ),
                  ),
                  if (product.isOrganic)
                    Positioned(
                      left: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F7A4D),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Text(
                          'Organic',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  if (hasDiscount)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        decoration: BoxDecoration(
                          color: product.discountPercent >= 50
                              ? const Color(0xFFDC2626)
                              : const Color(0xFFD97706),
                          borderRadius: BorderRadius.circular(10),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x33000000),
                              blurRadius: 6,
                              offset: Offset(0, 2),
                            ),
                          ],
                        ),
                        child: Text(
                          discountBadgeLabel,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.2,
                          ),
                        ),
                      ),
                    ),
                  if (product.distanceKm != null)
                    Positioned(
                      left: 8,
                      bottom: 8,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.near_me_rounded,
                              color: Colors.white,
                              size: 11,
                            ),
                            const SizedBox(width: 3),
                            Text(
                              '${product.distanceKm!.toStringAsFixed(1)} km',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 10, 10, 4),
              child: Text(
                product.title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontWeight: FontWeight.w800,
                  fontSize: 14,
                  color: Color(0xFF0F172A),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                children: [
                  const Icon(
                    Icons.star_rounded,
                    color: Colors.amber,
                    size: 15,
                  ),
                  const SizedBox(width: 3),
                  Text(
                    product.rating.toStringAsFixed(1),
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      '(${product.reviews})',
                      style: TextStyle(
                        fontSize: 11,
                        color: Colors.grey.shade600,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 6, 10, 2),
              child: Wrap(
                crossAxisAlignment: WrapCrossAlignment.center,
                spacing: 6,
                runSpacing: 2,
                children: [
                  Text(
                    '${CurrencyFormatter.lkr(product.effectivePrice, decimals: 0)} / ${product.unit}',
                    style: TextStyle(
                      color: hasDiscount
                          ? const Color(0xFFB91C1C)
                          : const Color(0xFF1F7A4D),
                      fontWeight: FontWeight.w900,
                      fontSize: 13,
                    ),
                  ),
                  if (hasDiscount)
                    Text(
                      CurrencyFormatter.lkr(product.price, decimals: 0),
                      style: const TextStyle(
                        color: Color(0xFF94A3B8),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(10, 2, 8, 10),
              child: Row(
                children: [
                  Icon(
                    lowStock
                        ? Icons.local_fire_department_rounded
                        : Icons.inventory_2_outlined,
                    size: 12,
                    color: lowStock
                        ? const Color(0xFFD97706)
                        : const Color(0xFF64748B),
                  ),
                  const SizedBox(width: 4),
                  Expanded(
                    child: Text(
                      _stockLabel(product),
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: lowStock
                            ? FontWeight.w700
                            : FontWeight.w500,
                        color: lowStock
                            ? const Color(0xFFB45309)
                            : Colors.grey.shade700,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  if (product.inStock && !product.isOwnedByCurrentUser) ...[
                    const SizedBox(width: 4),
                    AnimatedBuilder(
                      animation: MarketplaceStore.instance,
                      builder: (context, _) {
                        final store = MarketplaceStore.instance;
                        final qty = store.cartQuantity(product.id);
                        final maxStock = (product.stockQuantity != null && product.stockQuantity! > 0)
                            ? product.stockQuantity!.floor()
                            : 999;

                        if (qty == 0) {
                          return Material(
                            color: Colors.transparent,
                            child: InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => _handleAddToCart(context),
                              child: Container(
                                padding: const EdgeInsets.all(5),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFDCFCE7),
                                  borderRadius: BorderRadius.circular(16),
                                  border: Border.all(color: const Color(0xFFBBF7D0)),
                                ),
                                child: const Icon(
                                  Icons.add,
                                  size: 15,
                                  color: Color(0xFF166534),
                                ),
                              ),
                            ),
                          );
                        }

                        return Material(
                          color: Colors.transparent,
                          child: Container(
                            height: 26,
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(13),
                              border: Border.all(color: const Color(0xFFCBD5E1)),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                InkWell(
                                  borderRadius: const BorderRadius.horizontal(left: Radius.circular(13)),
                                  onTap: () => store.removeFromCart(product.id),
                                  child: const Padding(
                                    padding: EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                    child: Icon(Icons.remove, size: 13, color: Color(0xFF475569)),
                                  ),
                                ),
                                Container(
                                  constraints: const BoxConstraints(minWidth: 18),
                                  alignment: Alignment.center,
                                  child: Text(
                                    '$qty',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ),
                                InkWell(
                                  borderRadius: const BorderRadius.horizontal(right: Radius.circular(13)),
                                  onTap: qty >= maxStock
                                      ? null
                                      : () => store.addToCart(product.id),
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                                    child: Icon(
                                      Icons.add,
                                      size: 13,
                                      color: qty >= maxStock ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
