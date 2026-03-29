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
import '../../domain/marketplace_shop_banner.dart';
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
  final _mapController = MapController();
  Timer? _bannerAutoSlideTimer;
  int _activeBannerIndex = 0;

  bool _attemptedAutoLocate = false;
  LatLng? _lastMapCenter;

  final List<String> _categorySlots = const [
    'Fruits',
    'Vegetables',
  ];
  static const List<MarketplaceShopBanner> _fallbackBanners = [
    MarketplaceShopBanner(
      id: 'fallback-1',
      title: 'Shop Now',
      subtitle: 'Fresh surplus at better prices.',
      imageUrl: '',
      sortOrder: 0,
    ),
    MarketplaceShopBanner(
      id: 'fallback-2',
      title: 'Fresh Drops',
      subtitle: 'Discover newly listed produce today.',
      imageUrl: '',
      sortOrder: 1,
    ),
    MarketplaceShopBanner(
      id: 'fallback-3',
      title: 'Best Value',
      subtitle: 'Popular daily picks with fast checkout.',
      imageUrl: '',
      sortOrder: 2,
    ),
  ];

  String? _selectedCategory;
  ProductSort _selectedSort = ProductSort.featured;
  bool _inStockOnly = false;
  bool _organicOnly = false;

  String _categoryImageUrl(String category) {
    switch (category) {
      case 'Fruits':
        return 'https://images.unsplash.com/photo-1619566636858-adf3ef46400b?auto=format&fit=crop&w=900&q=80';
      case 'Vegetables':
        return 'https://images.unsplash.com/photo-1518843875459-f738682238a6?auto=format&fit=crop&w=900&q=80';
      default:
        return 'https://images.unsplash.com/photo-1542838132-92c53300491e?auto=format&fit=crop&w=900&q=80';
    }
  }

  String _categoryLabel(String category) {
    switch (category) {
      case 'Vegetables':
        return 'Veggie';
      default:
        return category;
    }
  }

  void _startBannerAutoSlide() {
    _bannerAutoSlideTimer?.cancel();
    _bannerAutoSlideTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      final banners = _store.shopBanners.isNotEmpty
          ? _store.shopBanners
          : _fallbackBanners;
      if (!_bannerController.hasClients || banners.isEmpty) return;
      final nextPage = (_activeBannerIndex + 1) % banners.length;
      _bannerController.animateToPage(
        nextPage,
        duration: const Duration(milliseconds: 320),
        curve: Curves.easeInOut,
      );
    });
  }

  void _syncMapWithLatestLocation() {
    if (!_store.hasUserLocation) return;
    final nextCenter = LatLng(_store.userLatitude!, _store.userLongitude!);
    if (_lastMapCenter != null &&
        (_lastMapCenter!.latitude - nextCenter.latitude).abs() < 0.000001 &&
        (_lastMapCenter!.longitude - nextCenter.longitude).abs() < 0.000001) {
      return;
    }

    _lastMapCenter = nextCenter;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final currentZoom = _mapController.camera.zoom;
      final targetZoom = currentZoom < 12.5 ? 12.5 : currentZoom;
      _mapController.move(nextCenter, targetZoom);
    });
  }

  @override
  void initState() {
    super.initState();
    _startBannerAutoSlide();
    _store.addListener(_syncMapWithLatestLocation);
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
    _bannerAutoSlideTimer?.cancel();
    _searchController.dispose();
    _bannerController.dispose();
    _store.removeListener(_syncMapWithLatestLocation);
    _mapController.dispose();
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

  bool _categoryMatches({
    required String productCategory,
    required String selectedCategory,
  }) {
    final product = productCategory.trim().toLowerCase();
    final selected = selectedCategory.trim().toLowerCase();
    if (product == selected) return true;

    if (selected == 'vegetables') {
      return product == 'vegetable' || product.contains('vegetable');
    }
    if (selected == 'fruits') {
      return product == 'fruit' || product.contains('fruit');
    }

    return product.contains(selected);
  }

  List<MarketplaceProduct> _filteredProducts() {
    final query = _searchController.text.trim().toLowerCase();
    final list = _store.products.where((product) {
      final categoryMatch =
          _selectedCategory == null ||
          _categoryMatches(
            productCategory: product.category,
            selectedCategory: _selectedCategory!,
          );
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

  int? _nearExpiryDiscountPercent(DateTime? expiryDate) {
    if (expiryDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiry = DateTime(expiryDate.year, expiryDate.month, expiryDate.day);
    final daysLeft = expiry.difference(today).inDays;
    if (daysLeft == 1) return 50;
    if (daysLeft == 2) return 20;
    return null;
  }

  String? _nearExpiryLabel(DateTime? expiryDate) {
    final percent = _nearExpiryDiscountPercent(expiryDate);
    if (percent == null) return null;
    return 'Near Expiry - $percent% OFF';
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _store,
      builder: (context, _) {
        final visible = _filteredProducts();
        final banners = _store.shopBanners.isNotEmpty
            ? _store.shopBanners
            : _fallbackBanners;
        final trending = [...visible]
          ..sort((a, b) => b.rating.compareTo(a.rating));
        final popular = [...visible]
          ..sort((a, b) => a.price.compareTo(b.price));
        final shopAgain = [...visible]
          ..sort((a, b) => b.reviews.compareTo(a.reviews));
        final topDeals = visible
            .where((p) => _nearExpiryDiscountPercent(p.expiryDate) != null)
            .toList()
          ..sort((a, b) {
            final discountA = _nearExpiryDiscountPercent(a.expiryDate) ?? 0;
            final discountB = _nearExpiryDiscountPercent(b.expiryDate) ?? 0;
            if (discountA != discountB) return discountB.compareTo(discountA);

            final expiryA = a.expiryDate ?? DateTime(9999, 12, 31);
            final expiryB = b.expiryDate ?? DateTime(9999, 12, 31);
            return expiryA.compareTo(expiryB);
          });
        final showHomeSections = _selectedCategory == null;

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
                                mapController: _mapController,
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
                                ? 'Using selected location (${_store.userLatitude!.toStringAsFixed(6)}, ${_store.userLongitude!.toStringAsFixed(6)}). Long-press map to change.'
                                : 'Using device location (${_store.userLatitude!.toStringAsFixed(6)}, ${_store.userLongitude!.toStringAsFixed(6)}).')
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
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding(context).left,
                        AppSpacing.sm,
                        pagePadding(context).right,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const PremiumSectionTitle(
                            title: 'Categories',
                            subtitle: 'Tap cards to filter quickly',
                          ),
                          const SizedBox(height: 8),
                          SizedBox(
                            height: 108,
                            child: Row(
                              children: _categorySlots.map((category) {
                                final active = _selectedCategory == category;
                                return Expanded(
                                  child: Tooltip(
                                    message: category,
                                    child: GestureDetector(
                                      onTap: () => setState(
                                        () => _selectedCategory = active
                                            ? null
                                            : category,
                                      ),
                                      child: AnimatedScale(
                                        duration: const Duration(milliseconds: 200),
                                        scale: active ? 1.0 : 0.97,
                                        child: AnimatedContainer(
                                          duration: const Duration(
                                            milliseconds: 220,
                                          ),
                                          margin: const EdgeInsets.symmetric(
                                            horizontal: 4,
                                          ),
                                          decoration: BoxDecoration(
                                            borderRadius: BorderRadius.circular(
                                              16,
                                            ),
                                            border: Border.all(
                                              color: active
                                                  ? const Color(0xFF1F7A4D)
                                                  : const Color(0xFFDCE7DF),
                                              width: active ? 2.4 : 1,
                                            ),
                                            boxShadow: active
                                                ? const [
                                                    BoxShadow(
                                                      color: Color(0x330F766E),
                                                      blurRadius: 16,
                                                      offset: Offset(0, 7),
                                                    ),
                                                  ]
                                                : const [
                                                    BoxShadow(
                                                      color: Color(0x120F172A),
                                                      blurRadius: 10,
                                                      offset: Offset(0, 4),
                                                    ),
                                                  ],
                                          ),
                                          clipBehavior: Clip.antiAlias,
                                          child: Stack(
                                            fit: StackFit.expand,
                                            children: [
                                              Image.network(
                                                _categoryImageUrl(category),
                                                fit: BoxFit.cover,
                                                errorBuilder: (_, _, _) =>
                                                    Container(
                                                      color: const Color(0xFFE2E8F0),
                                                    ),
                                              ),
                                              Container(
                                                decoration: BoxDecoration(
                                                  gradient: LinearGradient(
                                                    begin: Alignment.topCenter,
                                                    end: Alignment.bottomCenter,
                                                    colors: [
                                                      Colors.black.withValues(alpha: active ? 0.08 : 0.12),
                                                      Colors.black.withValues(alpha: active ? 0.58 : 0.46),
                                                    ],
                                                  ),
                                                ),
                                              ),
                                              if (active)
                                                const Positioned(
                                                  top: 8,
                                                  right: 8,
                                                  child: CircleAvatar(
                                                    radius: 10,
                                                    backgroundColor: Color(0xFF1F7A4D),
                                                    child: Icon(
                                                      Icons.check,
                                                      size: 12,
                                                      color: Colors.white,
                                                    ),
                                                  ),
                                                ),
                                              Positioned(
                                                left: 0,
                                                right: 0,
                                                bottom: 0,
                                                child: Container(
                                                  padding: const EdgeInsets.symmetric(
                                                    horizontal: 10,
                                                    vertical: 8,
                                                  ),
                                                  color: Colors.black.withValues(alpha: 0.22),
                                                  child: Text(
                                                    _categoryLabel(category),
                                                    textAlign: TextAlign.left,
                                                    style: TextStyle(
                                                      fontSize: 12,
                                                      fontWeight: FontWeight.w700,
                                                      color: Colors.white,
                                                      letterSpacing: active ? 0.2 : 0,
                                                    ),
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }).toList(),
                            ),
                          ),
                        ],
                      ).animate().fadeIn(delay: 120.ms, duration: 280.ms),
                    ),
                  ),
                  if (showHomeSections) ...[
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
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      ClipRRect(
                                        borderRadius:
                                            const BorderRadius.vertical(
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
                                itemCount: popular.length.clamp(0, 12),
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
                    SliverToBoxAdapter(
                      child: SizedBox(
                        height: 164,
                        child: PageView.builder(
                          controller: _bannerController,
                          itemCount: banners.length,
                          onPageChanged: (index) => _activeBannerIndex = index,
                          itemBuilder: (context, index) {
                            final banner = banners[index];
                            return Padding(
                              padding: EdgeInsets.fromLTRB(
                                pagePadding(context).left,
                                4,
                                8,
                                0,
                              ),
                              child: ClipRRect(
                                borderRadius: BorderRadius.circular(20),
                                child: Stack(
                                  fit: StackFit.expand,
                                  children: [
                                    if (banner.imageUrl.trim().isNotEmpty)
                                      Image.network(
                                        banner.imageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, _, _) =>
                                            const ColoredBox(
                                              color: Color(0xFF1F7A4D),
                                            ),
                                      )
                                    else
                                      const ColoredBox(color: Color(0xFF1F7A4D)),
                                    const DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: LinearGradient(
                                          colors: [
                                            Color(0xA6000000),
                                            Color(0x4D000000),
                                          ],
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.all(16),
                                      child: Row(
                                        children: [
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  banner.title,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 22,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                                const SizedBox(height: 8),
                                                Text(
                                                  banner.subtitle,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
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
                                              foregroundColor: const Color(
                                                0xFF0F172A,
                                              ),
                                            ),
                                            child: const Text('Shop Now'),
                                          ),
                                        ],
                                      ),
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
                          count: banners.length,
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
                          AppSpacing.md,
                          pagePadding(context).right,
                          AppSpacing.sm,
                        ),
                        child: const PremiumSectionTitle(
                          title: 'Top Deals & Discounts',
                          subtitle: 'Best discounts across nearby shops',
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          pagePadding(context).left - 2,
                          0,
                          pagePadding(context).right - 2,
                          AppSpacing.xl,
                        ),
                        child: GridView.builder(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          itemCount: topDeals.length.clamp(0, 6),
                          gridDelegate:
                              const SliverGridDelegateWithFixedCrossAxisCount(
                                crossAxisCount: 2,
                                crossAxisSpacing: 10,
                                mainAxisSpacing: 10,
                                childAspectRatio: 0.88,
                              ),
                          itemBuilder: (context, index) {
                            final item = topDeals[index];
                            final discountPercent =
                                _nearExpiryDiscountPercent(item.expiryDate);
                            if (discountPercent == null) {
                              return const SizedBox.shrink();
                            }
                            final discountedPrice =
                                item.price * (1 - (discountPercent / 100));
                            final dealLabel = _nearExpiryLabel(item.expiryDate);
                            return InkWell(
                              borderRadius: BorderRadius.circular(16),
                              onTap: () => context.push(
                                '/marketplace/product/${item.id}',
                                extra: item,
                              ),
                              child: PremiumSurfaceCard(
                                padding: EdgeInsets.zero,
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Stack(
                                        children: [
                                          Positioned.fill(
                                            child: ClipRRect(
                                              borderRadius:
                                                  const BorderRadius.vertical(
                                                    top: Radius.circular(16),
                                                  ),
                                              child: Image.network(
                                                item.imageUrl,
                                                fit: BoxFit.cover,
                                              ),
                                            ),
                                          ),
                                          Positioned(
                                            left: 8,
                                            top: 8,
                                            child: Container(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                    horizontal: 8,
                                                    vertical: 4,
                                                  ),
                                              decoration: BoxDecoration(
                                                color: const Color(0xFFDC2626),
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                              ),
                                              child: Text(
                                                '-$discountPercent%',
                                                style: const TextStyle(
                                                  color: Colors.white,
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                          if (dealLabel != null)
                                            Positioned(
                                              left: 8,
                                              right: 8,
                                              bottom: 8,
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      horizontal: 8,
                                                      vertical: 4,
                                                    ),
                                                decoration: BoxDecoration(
                                                  color: Colors.black54,
                                                  borderRadius:
                                                      BorderRadius.circular(10),
                                                ),
                                                child: Text(
                                                  dealLabel,
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white,
                                                    fontSize: 10,
                                                    fontWeight: FontWeight.w700,
                                                  ),
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.fromLTRB(
                                        10,
                                        10,
                                        10,
                                        2,
                                      ),
                                      child: Text(
                                        item.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ),
                                    Padding(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                      ),
                                      child: Row(
                                        children: [
                                          Text(
                                            'LKR ${discountedPrice.toStringAsFixed(0)}',
                                            style: const TextStyle(
                                              color: Color(0xFF1F7A4D),
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(width: 6),
                                          Expanded(
                                            child: Text(
                                              'LKR ${item.price.toStringAsFixed(0)}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                color: Color(0xFF64748B),
                                                decoration:
                                                    TextDecoration.lineThrough,
                                                fontSize: 12,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                  ],
                                ),
                              ),
                            ).animate().fadeIn(
                              delay: (index * 70).ms,
                              duration: 220.ms,
                            );
                          },
                        ),
                      ),
                    ),
                    if (topDeals.isEmpty)
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            pagePadding(context).left,
                            0,
                            pagePadding(context).right,
                            AppSpacing.md,
                          ),
                          child: const PremiumSurfaceCard(
                            child: Text(
                              'No near-expiry discount products available right now.',
                            ),
                          ),
                        ),
                      ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          pagePadding(context).left,
                          AppSpacing.md,
                          pagePadding(context).right,
                          AppSpacing.sm,
                        ),
                        child: const PremiumSectionTitle(
                          title: 'More Shops For You',
                          subtitle: 'Another set of recommended shop cards',
                        ),
                      ),
                    ),
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          pagePadding(context).left - 4,
                          0,
                          pagePadding(context).right - 4,
                          AppSpacing.xl,
                        ),
                        child: MasonryGridView.count(
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          crossAxisCount: 2,
                          itemCount: shopAgain.length.clamp(0, 6),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          itemBuilder: (context, index) {
                            final item = shopAgain[index];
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
                  if (!showHomeSections) ...[
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          pagePadding(context).left,
                          AppSpacing.md,
                          pagePadding(context).right,
                          AppSpacing.xs,
                        ),
                        child: PremiumSectionTitle(
                          title: '${_categoryLabel(_selectedCategory!)} Picks',
                          subtitle: 'Filtered products for this category',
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
                        child: visible.isEmpty
                            ? SizedBox(
                                height: 160,
                                child: Center(
                                  child: Text(
                                    'No products found for this category.',
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ),
                              )
                            : MasonryGridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 2,
                                itemCount: visible.length.clamp(0, 12),
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                itemBuilder: (context, index) {
                                  final item = visible[index];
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
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
