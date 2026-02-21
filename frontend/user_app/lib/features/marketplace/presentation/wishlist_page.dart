import 'package:flutter/material.dart';
import '../application/marketplace_store.dart';

class WishlistPage extends StatelessWidget {
  const WishlistPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Wishlist')),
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
          return const Center(child: Text('No wishlist items yet.'));
        }

        return ListView.separated(
          padding: const EdgeInsets.all(16),
          itemCount: items.length,
          separatorBuilder: (_, _) => const SizedBox(height: 12),
          itemBuilder: (context, index) {
            final item = items[index];
            return Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade300),
              ),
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
                        Text('LKR ${item.price.toStringAsFixed(2)} / ${item.unit}'),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => store.toggleWishlist(item.id),
                    icon: const Icon(Icons.delete_outline),
                  ),
                  FilledButton(
                    onPressed: item.inStock ? () => store.addToCart(item.id) : null,
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                    ),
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
