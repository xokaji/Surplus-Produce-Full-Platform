import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';
import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/premium_widgets.dart';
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

  bool _attemptedAutoLocate = false;

  final List<String> _categorySlots = const [
    'Fruits',
    'Vegetables',
    'Dairy',
    'Bakery',
  ];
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

  String? _selectedCategory;
  ProductSort _selectedSort = ProductSort.featured;
  bool _inStockOnly = false;
  bool _organicOnly = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      unawaited(_store.loadProducts());

      if (!_attemptedAutoLocate && !_store.hasUserLocation) {
        _attemptedAutoLocate = true;
        unawaited(_store.tryUseDeviceLocation());
      }
    });
  }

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
                  activeThumbColor: const Color(0xFF1F7A4D),
                ),
                SwitchListTile(
                  title: const Text('Organic only'),
                  value: tempOrganic,
                  onChanged: (v) => setModalState(() => tempOrganic = v),
                  activeThumbColor: const Color(0xFF1F7A4D),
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
                      backgroundColor: const Color(0xFF1F7A4D),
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
      final categoryMatch =
          _selectedCategory == null ||
          product.category.toLowerCase() == _selectedCategory!.toLowerCase();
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
        break;
      case ProductSort.priceHighToLow:
        list.sort((a, b) => b.price.compareTo(a.price));
        break;
      case ProductSort.topRated:
        list.sort((a, b) => b.rating.compareTo(a.rating));
        break;
    }

    return list;
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final visible = _filteredProducts();
        final trending = [...visible]
          ..sort((a, b) => b.rating.compareTo(a.rating));
        final popular = [...visible]
          ..sort((a, b) => a.price.compareTo(b.price));

        final mapCenter = _store.hasUserLocation
            ? LatLng(_store.userLatitude!, _store.userLongitude!)
            : const LatLng(6.9271, 79.8612);
        final mapRadiusMeters = _store.radiusKm * 1000;

        final markers = <Marker>[];
        if (_store.hasUserLocation) {
          markers.add(
            Marker(
              point: LatLng(_store.userLatitude!, _store.userLongitude!),
              width: 40,
              height: 40,
              child: const Icon(
                Icons.my_location,
                color: Color(0xFF0EA5E9),
                size: 22,
              ),
            ),
          );
        }

        for (final product in visible) {
          final lat = product.latitude;
          final lng = product.longitude;
          if (lat == null || lng == null) continue;
          markers.add(
            Marker(
              point: LatLng(lat, lng),
              width: 46,
              height: 46,
              child: const Icon(
                Icons.location_on,
                color: Color(0xFF1F7A4D),
                size: 30,
              ),
            ),
          );
        }

        return SafeArea(
          child: DecoratedBox(
            decoration: const BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [Color(0xFFF6FAF7), Color(0xFFF1F5F9)],
              ),
            ),
            child: RefreshIndicator(
              onRefresh: _store.refreshProducts,
              child: CustomScrollView(
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: pagePadding(context).copyWith(bottom: 8),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Surplify',
                                style: TextStyle(
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1F7A4D),
                                ),
                              ),
                              const Spacer(),
                              IconButton(
                                onPressed: () =>
                                    context.push('/marketplace/cart'),
                                icon: Badge.count(
                                  count: _store.cartCount,
                                  isLabelVisible: _store.cartCount > 0,
                                  child: const Icon(
                                    Icons.shopping_cart_outlined,
                                  ),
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
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                onPressed: _openFilterSheet,
                                icon: const Icon(Icons.tune),
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFFDCE7DF),
                                  foregroundColor: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 8),
                              PopupMenuButton<ProductSort>(
                                onSelected: (sort) =>
                                    setState(() => _selectedSort = sort),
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
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                      color: const Color(0xFFDCE7DF),
                                    ),
                                  ),
                                  child: const Icon(Icons.sort),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 260.ms).slideY(begin: -0.05),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding(context).left,
                        0,
                        pagePadding(context).right,
                        AppSpacing.sm,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Text(
                                'Nearby',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              DropdownButton<double>(
                                value: _store.radiusKm,
                                items: const [2, 3, 4, 5]
                                    .map(
                                      (km) => DropdownMenuItem<double>(
                                        value: km.toDouble(),
                                        child: Text('$km km'),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) {
                                  if (v == null) return;
                                  unawaited(_store.setRadiusKm(v));
                                },
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                onPressed: () =>
                                    unawaited(_store.tryUseDeviceLocation()),
                                icon: const Icon(Icons.my_location),
                                tooltip: 'Use my location',
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFFDCE7DF),
                                  foregroundColor: const Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 8),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              height: 190,
                              child: FlutterMap(
                                options: MapOptions(
                                  initialCenter: mapCenter,
                                  initialZoom: 12.5,
                                  onLongPress: (tapPosition, point) {
                                    unawaited(
                                      _store.setManualLocation(
                                        lat: point.latitude,
                                        lng: point.longitude,
                                      ),
                                    );
                                  },
                                ),
                                children: [
                                  TileLayer(
                                    urlTemplate:
                                        'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                                    userAgentPackageName:
                                        'com.surplify.surplify',
                                  ),
                                  if (_store.hasUserLocation)
                                    CircleLayer(
                                      circles: [
                                        CircleMarker(
                                          point: mapCenter,
                                          radius: mapRadiusMeters,
                                          useRadiusInMeter: true,
                                          color: const Color(
                                            0xFF1F7A4D,
                                          ).withValues(alpha: 0.14),
                                          borderColor: const Color(0xFF1F7A4D),
                                          borderStrokeWidth: 2,
                                        ),
                                      ],
                                    ),
                                  MarkerLayer(markers: markers),
                                ],
                              ),
                            ),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            _store.hasUserLocation
                                ? (_store.isManualLocation
                                      ? 'Using selected location. Long-press map to change.'
                                      : 'Using device location.')
                                : (_store.locationMessage ??
                                      'Location not set. Long-press map to choose a location.'),
                            style: TextStyle(
                              color: Colors.grey.shade700,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 164,
                      child: PageView.builder(
                        controller: _bannerController,
                        itemCount: _bannerTitles.length,
                        itemBuilder: (context, index) {
                          return Padding(
                            padding: EdgeInsets.fromLTRB(
                              pagePadding(context).left,
                              4,
                              8,
                              0,
                            ),
                            child: Container(
                              padding: const EdgeInsets.all(16),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(20),
                                gradient: const LinearGradient(
                                  colors: [
                                    Color(0xFF1F7A4D),
                                    Color(0xFF165A39),
                                  ],
                                  begin: Alignment.topLeft,
                                  end: Alignment.bottomRight,
                                ),
                                boxShadow: const [
                                  BoxShadow(
                                    color: Color(0x260F766E),
                                    blurRadius: 18,
                                    offset: Offset(0, 8),
                                  ),
                                ],
                              ),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          _bannerTitles[index],
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 22,
                                            fontWeight: FontWeight.w700,
                                          ),
                                        ),
                                        const SizedBox(height: 8),
                                        Text(
                                          _bannerSubtitles[index],
                                          style: const TextStyle(
                                            color: Colors.white70,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  FilledButton(
                                    onPressed: () {
                                      ScaffoldMessenger.of(
                                        context,
                                      ).showSnackBar(
                                        const SnackBar(
                                          content: Text('Deals loaded'),
                                        ),
                                      );
                                    },
                                    style: FilledButton.styleFrom(
                                      backgroundColor: Colors.white,
                                      foregroundColor: const Color(0xFF0F172A),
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
                          activeDotColor: const Color(0xFF1F7A4D),
                          dotColor: Colors.grey.shade400,
                        ),
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding(context).left,
                        AppSpacing.sm,
                        pagePadding(context).right,
                        0,
                      ),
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
                            } else if (category == 'Dairy') {
                              icon = Icons.local_drink_outlined;
                            } else {
                              icon = Icons.bakery_dining_outlined;
                            }

                            return Expanded(
                              child: GestureDetector(
                                onTap: () => setState(
                                  () => _selectedCategory = category,
                                ),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 220),
                                  margin: const EdgeInsets.symmetric(
                                    horizontal: 4,
                                  ),
                                  padding: const EdgeInsets.all(12),
                                  decoration: BoxDecoration(
                                    borderRadius: BorderRadius.circular(16),
                                    color: active
                                        ? const Color(0xFF1F7A4D)
                                        : Colors.white,
                                    border: Border.all(
                                      color: active
                                          ? const Color(0xFF1F7A4D)
                                          : const Color(0xFFDCE7DF),
                                    ),
                                    boxShadow: active
                                        ? const [
                                            BoxShadow(
                                              color: Color(0x260F766E),
                                              blurRadius: 14,
                                              offset: Offset(0, 6),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        icon,
                                        size: 20,
                                        color: active
                                            ? Colors.white
                                            : Colors.black87,
                                      ),
                                      const SizedBox(height: 6),
                                      Text(
                                        category,
                                        style: TextStyle(
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                          color: active
                                              ? Colors.white
                                              : Colors.black87,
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
                      padding: EdgeInsets.fromLTRB(
                        pagePadding(context).left,
                        AppSpacing.md,
                        pagePadding(context).right,
                        AppSpacing.xs,
                      ),
                      child: const PremiumSectionTitle(
                        title: 'Trending Foods',
                        subtitle: 'Top-rated picks from nearby sellers',
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: SizedBox(
                      height: 192,
                      child: ListView.separated(
                        padding: EdgeInsets.symmetric(
                          horizontal: pagePadding(context).left,
                        ),
                        scrollDirection: Axis.horizontal,
                        itemCount: trending.length.clamp(0, 8),
                        separatorBuilder: (_, _) => const SizedBox(width: 12),
                        itemBuilder: (context, index) {
                          final item = trending[index];
                          return SizedBox(
                            width: 145,
                            child: GestureDetector(
                              onTap: () => context.push(
                                '/marketplace/product/${item.id}',
                                extra: item,
                              ),
                              child: PremiumSurfaceCard(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    ClipRRect(
                                      borderRadius: const BorderRadius.vertical(
                                        top: Radius.circular(18),
                                      ),
                                      child: SizedBox(
                                        height: 96,
                                        width: double.infinity,
                                        child: Image.network(
                                          item.imageUrl,
                                          fit: BoxFit.cover,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        8,
                                        8,
                                        8,
                                        2,
                                      ),
                                      child: Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                      ),
                                      child: Text(
                                        'LKR ${item.price.toStringAsFixed(0)}',
                                        style: const TextStyle(
                                          color: Color(0xFF1F7A4D),
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                    ),
                                    const Spacer(),
                                    Align(
                                      alignment: Alignment.centerRight,
                                      child: IconButton(
                                        onPressed: () =>
                                            _store.toggleWishlist(item.id),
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
                              ),
                            ),
                          ).animate().fadeIn(
                            delay: (index * 70).ms,
                            duration: 240.ms,
                          );
                        },
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding(context).left,
                        AppSpacing.md,
                        pagePadding(context).right,
                        AppSpacing.xs,
                      ),
                      child: const PremiumSectionTitle(
                        title: 'Popular Picks',
                        subtitle: 'Best value and highest demand today',
                      ),
                    ),
                  ),
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding(context).left - 4,
                        0,
                        pagePadding(context).right - 4,
                        AppSpacing.md,
                      ),
                      child: popular.isEmpty
                          ? SizedBox(
                              height: 180,
                              child: Center(
                                child: _store.isLoading
                                    ? const CircularProgressIndicator()
                                    : Text(
                                        _store.errorMessage ??
                                            'No products found.',
                                      ),
                              ),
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
                                  onTap: () => context.push(
                                    '/marketplace/product/${item.id}',
                                    extra: item,
                                  ),
                                  onWishlistTap: () =>
                                      _store.toggleWishlist(item.id),
                                ).animate().fadeIn(
                                  delay: (index * 80).ms,
                                  duration: 250.ms,
                                );
                              },
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
