import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:go_router/go_router.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/config/map_tile_config.dart';
import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/premium_widgets.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../application/marketplace_store.dart';
import '../../domain/marketplace_product.dart';
import '../../domain/marketplace_shop_banner.dart';
import '../widgets/product_card.dart';
import '../widgets/shop_banner_carousel.dart';

enum ProductSort { featured, priceLowToHigh, priceHighToLow, topRated }

enum QuickShopFilter {
  all,
  nearExpiryDeals,
  vegetables,
  fruits,
  organic,
  priceLowToHigh,
}

class MarketplaceShopTab extends StatefulWidget {
  const MarketplaceShopTab({super.key});

  @override
  State<MarketplaceShopTab> createState() => _MarketplaceShopTabState();
}

class _MarketplaceShopTabState extends State<MarketplaceShopTab> {
  final _store = MarketplaceStore.instance;
  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _mapController = MapController();

  bool _attemptedAutoLocate = false;
  LatLng? _lastMapCenter;

  final List<String> _categorySlots = const ['Fruits', 'Vegetables'];

  static const List<MarketplaceShopBanner> _fallbackBanners = [
    MarketplaceShopBanner(
      id: 'fallback-1',
      title: 'Rescue Deals Live',
      subtitle: 'Save up to 50% on fresh near-expiry produce nearby.',
      imageUrl: '',
      sortOrder: 0,
    ),
    MarketplaceShopBanner(
      id: 'fallback-2',
      title: 'Fresh Community Harvests',
      subtitle: 'Support local growers and reduce food waste today.',
      imageUrl: '',
      sortOrder: 1,
    ),
    MarketplaceShopBanner(
      id: 'fallback-3',
      title: 'Cash on Delivery',
      subtitle: 'Convenient LKR payment on pickup or doorstep delivery.',
      imageUrl: '',
      sortOrder: 2,
    ),
  ];

  String? _selectedCategory;
  QuickShopFilter _quickFilter = QuickShopFilter.all;
  ProductSort _selectedSort = ProductSort.featured;
  bool _inStockOnly = false;
  bool _organicOnly = false;

  String _categoryAssetPath(String category) {
    switch (category) {
      case 'Fruits':
        return 'assets/categories/fruits.jpg';
      case 'Vegetables':
      default:
        return 'assets/categories/vegetables.jpg';
    }
  }

  int _countForCategory(String category) {
    return _store.products
        .where(
          (product) => _categoryMatches(
            productCategory: product.category,
            selectedCategory: category,
          ),
        )
        .length;
  }

  String _categoryLabel(String category) {
    switch (category) {
      case 'Vegetables':
        return 'Vegetables';
      default:
        return category;
    }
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
      try {
        final currentZoom = _mapController.camera.zoom;
        final targetZoom = currentZoom < 12.5 ? 12.5 : currentZoom;
        _mapController.move(nextCenter, targetZoom);
      } catch (_) {}
    });
  }

  @override
  void initState() {
    super.initState();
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
    _searchController.dispose();
    _scrollController.dispose();
    _store.removeListener(_syncMapWithLatestLocation);
    _mapController.dispose();
    super.dispose();
  }

  void _applyQuickFilter(QuickShopFilter filter) {
    setState(() {
      _quickFilter = filter;
      switch (filter) {
        case QuickShopFilter.all:
          _selectedCategory = null;
          _organicOnly = false;
          _selectedSort = ProductSort.featured;
          break;
        case QuickShopFilter.nearExpiryDeals:
          _selectedCategory = null;
          _organicOnly = false;
          _selectedSort = ProductSort.featured;
          break;
        case QuickShopFilter.vegetables:
          _selectedCategory = 'Vegetables';
          break;
        case QuickShopFilter.fruits:
          _selectedCategory = 'Fruits';
          break;
        case QuickShopFilter.organic:
          _selectedCategory = null;
          _organicOnly = true;
          break;
        case QuickShopFilter.priceLowToHigh:
          _selectedCategory = null;
          _selectedSort = ProductSort.priceLowToHigh;
          break;
      }
    });
  }

  void _activateNearExpiryDealsFromBanner() {
    _applyQuickFilter(QuickShopFilter.nearExpiryDeals);
    if (_scrollController.hasClients) {
      _scrollController.animateTo(
        0,
        duration: const Duration(milliseconds: 350),
        curve: Curves.easeOutCubic,
      );
    }
  }

  Future<void> _openFilterSheet() async {
    bool tempInStock = _inStockOnly;
    bool tempOrganic = _organicOnly;

    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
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
                        if (_organicOnly) {
                          _quickFilter = QuickShopFilter.organic;
                        }
                      });
                      Navigator.pop(context);
                    },
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1F7A4D),
                    ),
                    child: const Text('Apply Filters'),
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

  String _quickFilterLabel(QuickShopFilter filter) {
    switch (filter) {
      case QuickShopFilter.all:
        return 'All';
      case QuickShopFilter.nearExpiryDeals:
        return 'Near-Expiry Deals';
      case QuickShopFilter.vegetables:
        return 'Vegetables';
      case QuickShopFilter.fruits:
        return 'Fruits';
      case QuickShopFilter.organic:
        return 'Organic';
      case QuickShopFilter.priceLowToHigh:
        return 'Price: Low to High';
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
          product.location.toLowerCase().contains(query) ||
          (product.storeName?.toLowerCase().contains(query) ?? false);
      final stockMatch = !_inStockOnly || product.inStock;
      final organicMatch = !_organicOnly || product.isOrganic;
      final nearExpiryMatch =
          _quickFilter != QuickShopFilter.nearExpiryDeals ||
          product.hasDiscount;
      return categoryMatch &&
          searchMatch &&
          stockMatch &&
          organicMatch &&
          nearExpiryMatch;
    }).toList();

    switch (_selectedSort) {
      case ProductSort.featured:
        break;
      case ProductSort.priceLowToHigh:
        list.sort((a, b) => a.effectivePrice.compareTo(b.effectivePrice));
        break;
      case ProductSort.priceHighToLow:
        list.sort((a, b) => b.effectivePrice.compareTo(a.effectivePrice));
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
        final banners = _store.shopBanners.isNotEmpty
            ? _store.shopBanners
            : _fallbackBanners;
        final trending = [...visible]
          ..sort((a, b) => b.rating.compareTo(a.rating));
        final freshSurplusPicks = [...visible]
          ..sort((a, b) => a.effectivePrice.compareTo(b.effectivePrice));
        final communityFavorites = [...visible]
          ..sort((a, b) => b.reviews.compareTo(a.reviews));
        final topDeals = visible.where((p) => p.hasDiscount).toList()
          ..sort((a, b) {
            if (a.discountPercent != b.discountPercent) {
              return b.discountPercent.compareTo(a.discountPercent);
            }
            final expiryA = a.expiryDate ?? DateTime(9999, 12, 31);
            final expiryB = b.expiryDate ?? DateTime(9999, 12, 31);
            return expiryA.compareTo(expiryB);
          });

        final hasActiveFilter =
            _quickFilter != QuickShopFilter.all ||
            _selectedCategory != null ||
            _searchController.text.trim().isNotEmpty;
        final showHomeSections = !hasActiveFilter;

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
                controller: _scrollController,
                physics: const AlwaysScrollableScrollPhysics(),
                slivers: [
                  // Search + Quick Filter Chips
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
                                    hintText: 'Search surplus produce or stores...',
                                    prefixIcon: const Icon(Icons.search),
                                    suffixIcon:
                                        _searchController.text.isNotEmpty
                                        ? IconButton(
                                            tooltip: 'Clear search',
                                            onPressed: () {
                                              _searchController.clear();
                                              setState(() {});
                                            },
                                            icon: const Icon(Icons.close),
                                          )
                                        : null,
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(16),
                                    ),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 8),
                              IconButton.filledTonal(
                                tooltip: 'Filter listings',
                                onPressed: _openFilterSheet,
                                icon: const Icon(Icons.tune),
                                style: IconButton.styleFrom(
                                  backgroundColor: const Color(0xFFDCE7DF),
                                  foregroundColor: const Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 8),
                              PopupMenuButton<ProductSort>(
                                tooltip: 'Sort listings',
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
                                  height: 48,
                                  width: 48,
                                  alignment: Alignment.center,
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
                          const SizedBox(height: 10),
                          SizedBox(
                            height: 38,
                            child: ListView.separated(
                              scrollDirection: Axis.horizontal,
                              itemCount: QuickShopFilter.values.length,
                              separatorBuilder: (_, _) =>
                                  const SizedBox(width: 8),
                              itemBuilder: (context, idx) {
                                final filter = QuickShopFilter.values[idx];
                                final selected = _quickFilter == filter;
                                return ChoiceChip(
                                  label: Text(_quickFilterLabel(filter)),
                                  selected: selected,
                                  onSelected: (_) => _applyQuickFilter(filter),
                                  selectedColor: const Color(0xFF1F7A4D),
                                  backgroundColor: Colors.white,
                                  labelStyle: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.w700,
                                    color: selected
                                        ? Colors.white
                                        : const Color(0xFF334155),
                                  ),
                                  side: BorderSide(
                                    color: selected
                                        ? const Color(0xFF1F7A4D)
                                        : const Color(0xFFDCE7DF),
                                  ),
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(duration: 240.ms).slideY(begin: -0.04),
                  ),

                  // Nearby Map Discovery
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
                                'Nearby Harvests',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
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
                          const SizedBox(height: 6),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(16),
                            child: SizedBox(
                              height: 180,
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
                                    urlTemplate: MapTileConfig.primaryTileUrl,
                                    fallbackUrl: MapTileConfig.fallbackTileUrl,
                                    userAgentPackageName:
                                        MapTileConfig.userAgentPackageName,
                                    maxNativeZoom: MapTileConfig.maxNativeZoom,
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
                          const SizedBox(height: 6),
                          Text(
                            _store.hasUserLocation
                                ? (_store.isManualLocation
                                      ? 'Using selected pin (${_store.userLatitude!.toStringAsFixed(4)}, ${_store.userLongitude!.toStringAsFixed(4)}). Long-press map to change.'
                                      : 'Using device GPS (${_store.userLatitude!.toStringAsFixed(4)}, ${_store.userLongitude!.toStringAsFixed(4)}).')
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

                  // Categories (Local Studio Art Split Cards)
                  SliverToBoxAdapter(
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        pagePadding(context).left,
                        AppSpacing.xs,
                        pagePadding(context).right,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Expanded(
                                child: PremiumSectionTitle(
                                  title: 'Categories',
                                  subtitle: 'Fresh local harvests nearby',
                                ),
                              ),
                              if (_selectedCategory != null)
                                Material(
                                  color: const Color(0xFFECFDF5),
                                  borderRadius: BorderRadius.circular(999),
                                  child: InkWell(
                                    borderRadius: BorderRadius.circular(999),
                                    onTap: () => setState(() {
                                      _selectedCategory = null;
                                      _quickFilter = QuickShopFilter.all;
                                    }),
                                    child: Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 4,
                                      ),
                                      decoration: BoxDecoration(
                                        borderRadius: BorderRadius.circular(999),
                                        border: Border.all(
                                          color: const Color(0xFFA7F3D0),
                                        ),
                                      ),
                                      child: const Text(
                                        'Clear',
                                        style: TextStyle(
                                          fontSize: 11.5,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF1F7A4D),
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              for (var i = 0; i < _categorySlots.length; i++) ...[
                                if (i > 0) const SizedBox(width: 10),
                                Expanded(
                                  child: ShopCategorySplitCard(
                                    category: _categorySlots[i],
                                    label: _categoryLabel(_categorySlots[i]),
                                    itemCount: _countForCategory(
                                      _categorySlots[i],
                                    ),
                                    assetPath: _categoryAssetPath(
                                      _categorySlots[i],
                                    ),
                                    active:
                                        _selectedCategory == _categorySlots[i],
                                    onTap: () => setState(() {
                                      final category = _categorySlots[i];
                                      final isSame =
                                          _selectedCategory == category;
                                      _selectedCategory =
                                          isSame ? null : category;
                                      _quickFilter = _selectedCategory == null
                                          ? QuickShopFilter.all
                                          : (_selectedCategory == 'Vegetables'
                                                ? QuickShopFilter.vegetables
                                                : QuickShopFilter.fruits);
                                    }),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),

                  if (showHomeSections) ...[
                    // Banner Carousel (pauses while touching, CTA activates Near-Expiry Deals)
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.only(top: AppSpacing.md),
                        child: ShopBannerCarousel(
                          banners: banners,
                          liveDealCount: topDeals.length,
                          onShopDealsPressed: _activateNearExpiryDealsFromBanner,
                        ),
                      ),
                    ),

                    // Top Rescue Deals
                    if (topDeals.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            pagePadding(context).left,
                            AppSpacing.md,
                            pagePadding(context).right,
                            AppSpacing.sm,
                          ),
                          child: const PremiumSectionTitle(
                            title: 'Top Rescue Deals',
                            subtitle:
                                'Up to 50% OFF near-expiry produce to stop food waste',
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            pagePadding(context).left - 4,
                            0,
                            pagePadding(context).right - 4,
                            AppSpacing.sm,
                          ),
                          child: MasonryGridView.count(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            crossAxisCount: 2,
                            itemCount: topDeals.length.clamp(0, 6),
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            itemBuilder: (context, index) {
                              final item = topDeals[index];
                              return ProductCard(
                                product: item,
                                onTap: () => context.push(
                                  '/marketplace/product/${item.id}',
                                  extra: item,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],

                    // Fresh Surplus Picks
                    SliverToBoxAdapter(
                      child: Padding(
                        padding: EdgeInsets.fromLTRB(
                          pagePadding(context).left,
                          AppSpacing.md,
                          pagePadding(context).right,
                          AppSpacing.xs,
                        ),
                        child: const PremiumSectionTitle(
                          title: 'Fresh Surplus Picks',
                          subtitle: 'Best everyday value from community growers',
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
                        child: freshSurplusPicks.isEmpty
                            ? SizedBox(
                                height: 170,
                                child: Center(
                                  child: _store.isLoading
                                      ? const CircularProgressIndicator()
                                      : Text(
                                          _store.errorMessage ??
                                              'No surplus produce found right now.',
                                        ),
                                ),
                              )
                            : MasonryGridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 2,
                                itemCount: freshSurplusPicks.length.clamp(
                                  0,
                                  12,
                                ),
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                itemBuilder: (context, index) {
                                  final item = freshSurplusPicks[index];
                                  return ProductCard(
                                    product: item,
                                    onTap: () => context.push(
                                      '/marketplace/product/${item.id}',
                                      extra: item,
                                    ),
                                  );
                                },
                              ),
                      ),
                    ),

                    // Top Rated Carousel
                    if (trending.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            pagePadding(context).left,
                            AppSpacing.xs,
                            pagePadding(context).right,
                            AppSpacing.xs,
                          ),
                          child: const PremiumSectionTitle(
                            title: 'Top Rated Nearby',
                            subtitle: 'Highest rated picks from verified sellers',
                          ),
                        ),
                      ),
                      SliverToBoxAdapter(
                        child: SizedBox(
                          height: 196,
                          child: ListView.separated(
                            padding: EdgeInsets.symmetric(
                              horizontal: pagePadding(context).left,
                            ),
                            scrollDirection: Axis.horizontal,
                            itemCount: trending.length.clamp(0, 8),
                            separatorBuilder: (_, _) =>
                                const SizedBox(width: 12),
                            itemBuilder: (context, index) {
                              final item = trending[index];
                              return SizedBox(
                                width: 152,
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
                                            height: 100,
                                            width: double.infinity,
                                            child: item.imageUrl.trim().isEmpty
                                                ? Container(
                                                    color: const Color(
                                                      0xFFDCE7DF,
                                                    ),
                                                    child: const Icon(
                                                      Icons.eco_outlined,
                                                      color: Color(0xFF1F7A4D),
                                                    ),
                                                  )
                                                : Image.network(
                                                    item.imageUrl,
                                                    fit: BoxFit.cover,
                                                    errorBuilder: (_, _, _) =>
                                                        Container(
                                                          color: const Color(
                                                            0xFFDCE7DF,
                                                          ),
                                                          child: const Icon(
                                                            Icons
                                                                .image_not_supported_outlined,
                                                          ),
                                                        ),
                                                  ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            10,
                                            8,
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
                                          child: Text(
                                            '${CurrencyFormatter.lkr(item.effectivePrice, decimals: 0)} / ${item.unit}',
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              color: Color(0xFF1F7A4D),
                                              fontWeight: FontWeight.w800,
                                              fontSize: 12,
                                            ),
                                          ),
                                        ),
                                        Padding(
                                          padding: const EdgeInsets.fromLTRB(
                                            10,
                                            4,
                                            10,
                                            8,
                                          ),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.star_rounded,
                                                color: Colors.amber,
                                                size: 14,
                                              ),
                                              const SizedBox(width: 2),
                                              Text(
                                                item.rating.toStringAsFixed(1),
                                                style: const TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],

                    // Community Favorites
                    if (communityFavorites.isNotEmpty) ...[
                      SliverToBoxAdapter(
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            pagePadding(context).left,
                            AppSpacing.md,
                            pagePadding(context).right,
                            AppSpacing.sm,
                          ),
                          child: const PremiumSectionTitle(
                            title: 'Community Favorites',
                            subtitle: 'Most reviewed surplus produce listings',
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
                            itemCount: communityFavorites.length.clamp(0, 6),
                            mainAxisSpacing: 10,
                            crossAxisSpacing: 10,
                            itemBuilder: (context, index) {
                              final item = communityFavorites[index];
                              return ProductCard(
                                product: item,
                                onTap: () => context.push(
                                  '/marketplace/product/${item.id}',
                                  extra: item,
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ],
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
                        child: Row(
                          children: [
                            Expanded(
                              child: PremiumSectionTitle(
                                title:
                                    _quickFilter ==
                                        QuickShopFilter.nearExpiryDeals
                                    ? 'Near-Expiry Rescue Deals'
                                    : _selectedCategory != null
                                    ? '${_categoryLabel(_selectedCategory!)} Picks'
                                    : 'Filtered Listings',
                                subtitle: '${visible.length} listing(s) matched',
                              ),
                            ),
                            TextButton(
                              onPressed: () {
                                _searchController.clear();
                                _applyQuickFilter(QuickShopFilter.all);
                              },
                              child: const Text('Reset'),
                            ),
                          ],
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
                        child: visible.isEmpty
                            ? PremiumSurfaceCard(
                                child: Padding(
                                  padding: const EdgeInsets.symmetric(
                                    vertical: 28,
                                    horizontal: 12,
                                  ),
                                  child: Column(
                                    children: [
                                      const Icon(
                                        Icons.search_off_rounded,
                                        size: 36,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        _quickFilter ==
                                                QuickShopFilter.nearExpiryDeals
                                            ? 'No near-expiry rescue deals available right now.'
                                            : 'No matching listings found.',
                                        textAlign: TextAlign.center,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF334155),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              )
                            : MasonryGridView.count(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                crossAxisCount: 2,
                                itemCount: visible.length,
                                mainAxisSpacing: 10,
                                crossAxisSpacing: 10,
                                itemBuilder: (context, index) {
                                  final item = visible[index];
                                  return ProductCard(
                                    product: item,
                                    onTap: () => context.push(
                                      '/marketplace/product/${item.id}',
                                      extra: item,
                                    ),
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

class ShopCategorySplitCard extends StatelessWidget {
  const ShopCategorySplitCard({
    super.key,
    required this.category,
    required this.label,
    required this.itemCount,
    required this.assetPath,
    required this.active,
    required this.onTap,
  });

  final String category;
  final String label;
  final int itemCount;
  final String assetPath;
  final bool active;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final isFruits = category.toLowerCase() == 'fruits';

    // Right gradient stop matches each studio asset's exact background color
    // (#FBEDD3 for fruits.jpg, #E8F9EF for vegetables.jpg) for a seamless cutout look.
    final startColor = isFruits
        ? const Color(0xFFFFFDF7)
        : const Color(0xFFF6FDF9);
    final edgeColor = isFruits
        ? const Color(0xFFFBEDD3)
        : const Color(0xFFE8F9EF);
    final restBorder = isFruits
        ? const Color(0xFFFAD7A8)
        : const Color(0xFFBBE7CD);
    final accentColor = isFruits
        ? const Color(0xFFEA580C)
        : const Color(0xFF1F7A4D);
    final ctaColor = isFruits
        ? const Color(0xFFC2410C)
        : const Color(0xFF166534);

    final countLabel = itemCount > 0
        ? (itemCount == 1 ? '1 item' : '$itemCount items')
        : 'Fresh picks';

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(18),
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
          height: 104,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(18),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [startColor, edgeColor, edgeColor],
              stops: const [0.0, 0.52, 1.0],
            ),
            border: Border.all(
              color: active ? accentColor : restBorder,
              width: active ? 2.0 : 1.1,
            ),
            boxShadow: [
              BoxShadow(
                color: active
                    ? accentColor.withValues(alpha: 0.16)
                    : const Color(0x0D0F172A),
                blurRadius: active ? 12 : 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          clipBehavior: Clip.antiAlias,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final artWidth = constraints.maxWidth < 165
                  ? 62.0
                  : (constraints.maxWidth * 0.46).clamp(70.0, 96.0);
              return Stack(
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(11, 10, 2, 10),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 14,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                  letterSpacing: -0.2,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                countLabel,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF475569),
                                ),
                              ),
                              const Spacer(),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Flexible(
                                    child: Text(
                                      active ? 'Selected' : 'Browse',
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: ctaColor,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 2),
                                  Icon(
                                    active
                                        ? Icons.check_rounded
                                        : Icons.arrow_forward_rounded,
                                    size: 12,
                                    color: ctaColor,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(
                        width: artWidth,
                        height: double.infinity,
                        child: ShaderMask(
                          shaderCallback: (rect) {
                            return const LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [Colors.transparent, Colors.white],
                              stops: [0.0, 0.16],
                            ).createShader(rect);
                          },
                          blendMode: BlendMode.dstIn,
                          child: Image.asset(
                            assetPath,
                            fit: BoxFit.cover,
                            alignment: Alignment.centerRight,
                            errorBuilder: (_, _, _) => Center(
                              child: Icon(
                                isFruits
                                    ? Icons.spa_rounded
                                    : Icons.eco_rounded,
                                size: 28,
                                color: accentColor,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  if (active)
                    Positioned(
                      top: 7,
                      right: 7,
                      child: Container(
                        width: 18,
                        height: 18,
                        decoration: BoxDecoration(
                          color: accentColor,
                          shape: BoxShape.circle,
                          border: Border.all(color: Colors.white, width: 1.5),
                        ),
                        child: const Icon(
                          Icons.check_rounded,
                          size: 11,
                          color: Colors.white,
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
