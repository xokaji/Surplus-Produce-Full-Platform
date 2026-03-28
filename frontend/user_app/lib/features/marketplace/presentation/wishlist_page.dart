import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../application/marketplace_store.dart';

class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(onFallback: () => context.go('/dashboard/buyer')),
        title: const Text('Wishlist'),
      ),
      backgroundColor: const Color(0xFFF6FAF7),
      body: const WishlistView(),
    );
  }
}

class WishlistView extends StatelessWidget {
  const WishlistView({super.key});

  @override
  Widget build(BuildContext context) {
    final store = MarketplaceStore.instance;

    return AnimatedBuilder(
      animation: store,
      builder: (context, _) {
        final items = store.wishlistItems;
        return ListView(
          padding: pagePadding(context),
          children: [
            const Text(
              'Items you saved for later',
              style: TextStyle(color: Color(0xFF64748B)),
            ),
            const SizedBox(height: AppSpacing.md),
            if (items.isEmpty)
              const PremiumSurfaceCard(
                child: SizedBox(
                  width: double.infinity,
                  height: 180,
                  child: Center(
                    child: Text(
                      'No wishlist items yet.',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              )
            else
              ...items.asMap().entries.map((entry) {
                final index = entry.key;
                final item = entry.value;
                return Padding(
                  padding: EdgeInsets.only(bottom: index == items.length - 1 ? 0 : 16),
                  child: PremiumSurfaceCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: const TextStyle(fontWeight: FontWeight.bold),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                'LKR ${item.price.toStringAsFixed(2)} / ${item.unit}',
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => store.toggleWishlist(item.id),
                          icon: const Icon(Icons.delete_outline),
                        ),
                        FilledButton(
                          onPressed: item.inStock
                              ? () => store.addToCart(item.id)
                              : null,
                          child: const Text('Add to Cart'),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        );
      },
    );
  }
}
