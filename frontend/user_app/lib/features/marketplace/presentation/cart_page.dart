import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../application/marketplace_store.dart';
import 'widgets/marketplace_bottom_nav.dart';

class CartPage extends StatelessWidget {
  const CartPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/buyer'),
        ),
        title: const Text('My Cart'),
      ),
      bottomNavigationBar: const MarketplaceBottomNav(selectedIndex: 2),
      body: const CartView(),
    );
  }
}

class CartView extends StatelessWidget {
  const CartView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MarketplaceStore.instance;

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final syncErr = store.consumeCartSyncError();
        if (syncErr != null && syncErr.isNotEmpty) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (!context.mounted) return;
            ScaffoldMessenger.of(context)
              ..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(syncErr),
                  backgroundColor: const Color(0xFFB91C1C),
                  behavior: SnackBarBehavior.floating,
                ),
              );
          });
        }

        final items = store.cartItems;
        if (items.isEmpty) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: const BoxDecoration(
                      color: Color(0xFFDCFCE7),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.shopping_basket_outlined,
                      size: 36,
                      color: Color(0xFF1F7A4D),
                    ),
                  ),
                  const SizedBox(height: 14),
                  const Text(
                    'Your cart is empty',
                    style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Browse fresh surplus produce and near-expiry rescue deals to start saving.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
          );
        }

        final subtotal = store.cartEffectiveSubtotal;
        final saved = store.cartTotalDiscountSaved;

        return Column(
          children: [
            Expanded(
              child: ListView.separated(
                padding: pagePadding(context),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final qty = store.cartQuantity(item.id);
                  final lineEffective = item.effectivePrice * qty;

                  return PremiumSurfaceCard(
                    child: Row(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            width: 58,
                            height: 58,
                            child: item.imageUrl.trim().isEmpty
                                ? Container(
                                    color: const Color(0xFFDCE7DF),
                                    child: const Icon(
                                      Icons.eco_outlined,
                                      color: Color(0xFF1F7A4D),
                                    ),
                                  )
                                : Image.network(
                                    item.imageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, _, _) => Container(
                                      color: const Color(0xFFDCE7DF),
                                      child: const Icon(
                                        Icons.image_not_supported_outlined,
                                      ),
                                    ),
                                  ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      item.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  if (item.hasDiscount)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 6,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFFEE2E2),
                                        borderRadius: BorderRadius.circular(6),
                                      ),
                                      child: Text(
                                        '-${item.discountPercent}%',
                                        style: const TextStyle(
                                          fontSize: 10,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFFB91C1C),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Wrap(
                                spacing: 6,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                children: [
                                  Text(
                                    '${CurrencyFormatter.lkr(item.effectivePrice, decimals: 2)} / ${item.unit}',
                                    style: const TextStyle(
                                      color: Color(0xFF1F7A4D),
                                      fontWeight: FontWeight.w700,
                                      fontSize: 13,
                                    ),
                                  ),
                                  if (item.hasDiscount)
                                    Text(
                                      CurrencyFormatter.lkr(
                                        item.price,
                                        decimals: 2,
                                      ),
                                      style: const TextStyle(
                                        fontSize: 11,
                                        color: Color(0xFF94A3B8),
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 2),
                              Text(
                                'Line total: ${CurrencyFormatter.lkr(lineEffective, decimals: 2)}',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF334155),
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          tooltip: 'Decrease quantity',
                          onPressed: () => store.removeFromCart(item.id),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text(
                          '$qty',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 15,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Increase quantity',
                          onPressed:
                              item.stockQuantity != null &&
                                  qty >= item.stockQuantity!.floor()
                              ? null
                              : () => store.addToCart(item.id),
                          icon: const Icon(Icons.add_circle_outline),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
            Padding(
              padding: EdgeInsets.fromLTRB(
                pagePadding(context).left,
                0,
                pagePadding(context).right,
                AppSpacing.md,
              ),
              child: Column(
                children: [
                  PremiumSurfaceCard(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    child: Column(
                      children: [
                        if (saved > 0) ...[
                          Row(
                            children: [
                              const Icon(
                                Icons.volunteer_activism_outlined,
                                size: 16,
                                color: Color(0xFF16A34A),
                              ),
                              const SizedBox(width: 6),
                              const Expanded(
                                child: Text(
                                  'Rescue Discount Saved',
                                  style: TextStyle(
                                    color: Color(0xFF16A34A),
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13,
                                  ),
                                ),
                              ),
                              Text(
                                '-${CurrencyFormatter.lkr(saved, decimals: 2)}',
                                style: const TextStyle(
                                  color: Color(0xFF16A34A),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13,
                                ),
                              ),
                            ],
                          ),
                          const Divider(height: 16),
                        ],
                        Row(
                          children: [
                            const Text(
                              'Subtotal',
                              style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const Spacer(),
                            Text(
                              CurrencyFormatter.lkr(subtotal, decimals: 2),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w900,
                                color: Color(0xFF1F7A4D),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PremiumPrimaryButton(
                    label: 'Proceed to Checkout',
                    leading: const Icon(Icons.payments_outlined, size: 18),
                    onPressed: () => context.push('/marketplace/checkout'),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}
