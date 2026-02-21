import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../../application/marketplace_store.dart';
import '../../domain/marketplace_product.dart';
import '../widgets/product_card.dart';

enum ProductSort { featured, priceLowToHigh, priceHighToLow, topRated }

class MarketplaceShopTab extends StatefulWidget {
  const MarketplaceShopTab({super.key});

  @override
  State<MarketplaceShopTab> createState() => _MarketplaceShopTabState();
}

class _MarketplaceShopTabState extends State<MarketplaceShopTab> {
  final _store = MarketplaceStore.instance;
  final _searchController = TextEditingController();
  final _bannerController = PageController(viewportFraction: 0.92);

  final List<String> _categorySlots = const ['Fruits', 'Vegetables', 'Bakery'];
  final List<String> _bannerTitles = const [
    'Shop Now',
    'Fresh Drops',
    'Best Value',
  ];
  final List<String> _bannerSubtitles = const [
    'Fresh surplus at better prices.',
    'Discover newly listed produce today.',
    'Popular daily picks with fast checkout.',
  ];

  String _selectedCategory = 'Fruits';
  ProductSort _selectedSort = ProductSort.featured;
  bool _inStockOnly = false;
  bool _organicOnly = false;

  @override
  void dispose() {
    _searchController.dispose();
    _bannerController.dispose();
    super.dispose();
  }

  Future<void> _openFilterSheet() async {
    bool tempInStock = _inStockOnly;
    bool tempOrganic = _organicOnly;

    await showModalBottomSheet<void>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SwitchListTile(
                  title: const Text('In-stock only'),
                  value: tempInStock,
                  onChanged: (v) => setModalState(() => tempInStock = v),
                  activeThumbColor: const Color(0xFF1B5E20),
                ),
                SwitchListTile(
                  title: const Text('Organic only'),
                  value: tempOrganic,
                  onChanged: (v) => setModalState(() => tempOrganic = v),
                  activeThumbColor: const Color(0xFF1B5E20),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: () {
                      setState(() {
                        _inStockOnly = tempInStock;
                        _organicOnly = tempOrganic;
                      });
                      Navigator.pop(context);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1B5E20),
                    ),
                    child: const Text('Apply'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  String _sortLabel(ProductSort sort) {
    switch (sort) {
      case ProductSort.featured:
        return 'Featured';
      case ProductSort.priceLowToHigh:
        return 'Price Low-High';
      case ProductSort.priceHighToLow:
        return 'Price High-Low';
      case ProductSort.topRated:
        return 'Top Rated';
    }
  }

  List<MarketplaceProduct> _filteredProducts() {
    final query = _searchController.text.trim().toLowerCase();
    final list = _store.products.where((product) {
      final categoryMatch = product.category == _selectedCategory;
      final searchMatch =
          query.isEmpty ||
          product.title.toLowerCase().contains(query) ||
          product.location.toLowerCase().contains(query);
      final stockMatch = !_inStockOnly || product.inStock;
      final organicMatch = !_organicOnly || product.isOrganic;
      return categoryMatch && searchMatch && stockMatch && organicMatch;
    }).toList();

    switch (_selectedSort) {
      case ProductSort.featured:
        break;
      case ProductSort.priceLowToHigh:
        list.sort((a, b) => a.price.compareTo(b.price));
      case ProductSort.priceHighToLow:
        list.sort((a, b) => b.price.compareTo(a.price));
      case ProductSort.topRated:
        list.sort((a, b) => b.rating.compareTo(a.rating));
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final visible = _filteredProducts();
        final trending = [...visible]..sort((a, b) => b.rating.compareTo(a.rating));
        final popular = [...visible]..sort((a, b) => a.price.compareTo(b.price));

        return SafeArea(
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'SURU',
                            style: TextStyle(
                              fontSize: 26,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1B5E20),
                            ),
                          ),
                          const Spacer(),
                          IconButton(
                            onPressed: () => context.push('/marketplace/cart'),
                            icon: Badge.count(
                              count: _store.cartCount,
                              isLabelVisible: _store.cartCount > 0,
                              child: const Icon(Icons.shopping_cart_outlined),
                            ),
                          ),
                        ],
                      ),
                      Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _searchController,
                              onChanged: (_) => setState(() {}),
                              decoration: InputDecoration(
                                hintText: 'Search products...',
                                prefixIcon: const Icon(Icons.search),
                                filled: true,
                                fillColor: const Color(0xFFF0F2F5),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(12),
                                  borderSide: BorderSide.none,
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 8),
                          IconButton.filledTonal(
                            onPressed: _openFilterSheet,
                            icon: const Icon(Icons.tune),
                            style: IconButton.styleFrom(
                              backgroundColor: const Color(0xFFE8F5E9),
                              foregroundColor: const Color(0xFF1B5E20),
                            ),
                          ),
                          const SizedBox(width: 8),
                          PopupMenuButton<ProductSort>(
                            onSelected: (sort) => setState(() => _selectedSort = sort),
                            itemBuilder: (_) => ProductSort.values
                                .map(
                                  (s) => PopupMenuItem<ProductSort>(
                                    value: s,
                                    child: Text(_sortLabel(s)),
                                  ),
                                )
                                .toList(),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 10,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF0F2F5),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(Icons.sort),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ).animate().fadeIn(duration: 260.ms).slideY(begin: -0.05),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 140,
                  child: PageView.builder(
                    controller: _bannerController,
                  itemCount: _bannerTitles.length,
                    itemBuilder: (context, index) {
                      return Padding(
                        padding: const EdgeInsets.fromLTRB(16, 2, 8, 0),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(16),
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1B5E20), Color(0xFF2E7D32)],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      _bannerTitles[index],
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 20,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      _bannerSubtitles[index],
                                      style: const TextStyle(color: Colors.white70),
                                    ),
                                  ],
                                ),
                              ),
                              FilledButton(
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(content: Text('Deals loaded')),
                                  );
                                },
                                style: FilledButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: const Color(0xFF1B5E20),
                                ),
                                child: const Text('Shop Now'),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ).animate().fadeIn(delay: 80.ms, duration: 300.ms),
              ),
              SliverToBoxAdapter(
                child: Center(
                  child: SmoothPageIndicator(
                    controller: _bannerController,
                    count: _bannerTitles.length,
                    effect: ExpandingDotsEffect(
                      dotHeight: 7,
                      dotWidth: 7,
                      expansionFactor: 3,
                      activeDotColor: const Color(0xFF1B5E20),
                      dotColor: Colors.grey.shade400,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 10, 16, 0),
                  child: SizedBox(
                    height: 86,
                    child: Row(
                      children: _categorySlots.map((category) {
                        final active = _selectedCategory == category;
                        IconData icon;
                        if (category == 'Fruits') {
                          icon = Icons.apple_outlined;
                        } else if (category == 'Vegetables') {
                          icon = Icons.grass_outlined;
                        } else {
                          icon = Icons.bakery_dining_outlined;
                        }

                        return Expanded(
                          child: GestureDetector(
                            onTap: () => setState(() => _selectedCategory = category),
                            child: Container(
                              margin: const EdgeInsets.symmetric(horizontal: 4),
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(14),
                                color: active ? const Color(0xFF1B5E20) : Colors.white,
                                border: Border.all(
                                  color: active
                                      ? const Color(0xFF1B5E20)
                                      : Colors.grey.shade300,
                                ),
                              ),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    icon,
                                    size: 20,
                                    color: active ? Colors.white : Colors.black87,
                                  ),
                                  const SizedBox(height: 6),
                                  Text(
                                    category,
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600,
                                      color: active ? Colors.white : Colors.black87,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ).animate().fadeIn(delay: 120.ms, duration: 280.ms),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Text(
                    'Trending Foods',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: SizedBox(
                  height: 182,
                  child: ListView.separated(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    scrollDirection: Axis.horizontal,
                    itemCount: trending.length.clamp(0, 8),
                    separatorBuilder: (_, _) => const SizedBox(width: 10),
                    itemBuilder: (context, index) {
                      final item = trending[index];
                      return Container(
                        width: 145,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            ClipRRect(
                              borderRadius:
                                  const BorderRadius.vertical(top: Radius.circular(14)),
                              child: SizedBox(
                                height: 96,
                                width: double.infinity,
                                child: Image.network(item.imageUrl, fit: BoxFit.cover),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(8, 8, 8, 2),
                              child: Text(
                                item.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontWeight: FontWeight.w600),
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.symmetric(horizontal: 8),
                              child: Text(
                                'LKR ${item.price.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  color: Color(0xFF1B5E20),
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const Spacer(),
                            Align(
                              alignment: Alignment.centerRight,
                              child: IconButton(
                                onPressed: () => _store.toggleWishlist(item.id),
                                icon: Icon(
                                  _store.isInWishlist(item.id)
                                      ? Icons.favorite
                                      : Icons.favorite_border,
                                  color: _store.isInWishlist(item.id)
                                      ? Colors.red
                                      : Colors.black54,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ).animate().fadeIn(delay: (index * 70).ms, duration: 240.ms);
                    },
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Text(
                    'Popular Picks',
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 16),
                  child: popular.isEmpty
                      ? const SizedBox(
                          height: 180,
                          child: Center(child: Text('No products found.')),
                        )
                      : MasonryGridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          itemCount: popular.length.clamp(0, 8),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          itemBuilder: (context, index) {
                            final item = popular[index];
                            return ProductCard(
                              product: item,
                              wishlisted: _store.isInWishlist(item.id),
                              quantityInCart: _store.cartQuantity(item.id),
                              onWishlistTap: () => _store.toggleWishlist(item.id),
                              onAddToCartTap: () {
                                _store.addToCart(item.id);
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('${item.title} added to cart'),
                                    duration: const Duration(milliseconds: 700),
                                  ),
                                );
                              },
                            ).animate().fadeIn(delay: (index * 80).ms, duration: 250.ms);
                          },
                        ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
