import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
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
      bottomNavigationBar: const MarketplaceBottomNav(selectedIndex: 3),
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
        final items = store.cartItems;
        if (items.isEmpty) {
          return const Center(child: Text('Your cart is empty.'));
        }

        final total = items.fold<double>(
          0,
          (sum, item) => sum + item.price * store.cartQuantity(item.id),
        );

        return Column(
          children: [
            Expanded(
              child: ListView.separated(
                padding: pagePadding(context),
                itemCount: items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 16),
                itemBuilder: (context, index) {
                  final item = items[index];
                  final qty = store.cartQuantity(item.id);
                  return PremiumSurfaceCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'LKR ${item.price.toStringAsFixed(2)} / ${item.unit}',
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => store.removeFromCart(item.id),
                          icon: const Icon(Icons.remove_circle_outline),
                        ),
                        Text('$qty'),
                        IconButton(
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
                    child: Row(
                      children: [
                        const Text(
                          'Total',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const Spacer(),
                        Text(
                          'LKR ${total.toStringAsFixed(2)}',
                          style: const TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.sm),
                  PremiumPrimaryButton(
                    label: 'Checkout',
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
