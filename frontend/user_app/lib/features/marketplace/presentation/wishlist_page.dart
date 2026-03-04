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
        if (items.isEmpty) {
          return Padding(
            padding: pagePadding(context),
            child: const PremiumSurfaceCard(
              child: SizedBox(
                width: double.infinity,
                height: 180,
                child: Center(child: Text('No wishlist items yet.')),
              ),
            ),
          );
        }

        return ListView.separated(
          padding: pagePadding(context),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 16),
          itemBuilder: (context, index) {
            final item = items[index];
            return PremiumSurfaceCard(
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
            );
          },
        );
      },
    );
  }
}
