import 'package:flutter/foundation.dart';
import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../data/marketplace_repository.dart';
import '../domain/marketplace_product.dart';
import '../domain/marketplace_shop_banner.dart';

class MarketplaceStore extends ChangeNotifier {
  MarketplaceStore._({MarketplaceRepository? repository})
    : _repository = repository ?? MarketplaceRepository();

  static final MarketplaceStore instance = MarketplaceStore._();
  final MarketplaceRepository _repository;

  List<MarketplaceProduct> _products = const [];
  List<MarketplaceShopBanner> _shopBanners = const [];
  bool _isLoading = false;
  String? _errorMessage;
  String? _locationMessage;

  bool _prefsLoaded = false;
  bool _isLocating = false;
  double _radiusKm = 2;
  double? _userLat;
  double? _userLng;
  bool _isManualLocation = false;

  final Map<String, int> _cartByProductId = {};
  final Map<String, Timer> _cartSyncTimersByProductId = {};
  final Set<String> _wishlistProductIds = {};

  List<MarketplaceProduct> get products => _products;
  List<MarketplaceShopBanner> get shopBanners => _shopBanners;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;
  String? get locationMessage => _locationMessage;

  double get radiusKm => _radiusKm;
  double? get userLatitude => _userLat;
  double? get userLongitude => _userLng;
  bool get hasUserLocation => _userLat != null && _userLng != null;
  bool get isManualLocation => _isManualLocation;

  List<String> get categories {
    final set = <String>{};
    for (final p in _products) {
      if (p.category.trim().isNotEmpty) set.add(p.category);
    }
    return set.toList()..sort();
  }

  Future<void> _ensurePrefsLoaded() async {
    if (_prefsLoaded) return;
    final prefs = await SharedPreferences.getInstance();

    _radiusKm = prefs.getDouble('marketplace.radiusKm') ?? 2;
    if (_radiusKm < 2) _radiusKm = 2;
    if (_radiusKm > 5) _radiusKm = 5;

    _userLat = prefs.getDouble('marketplace.userLat');
    _userLng = prefs.getDouble('marketplace.userLng');
    _isManualLocation = prefs.getBool('marketplace.isManualLocation') ?? false;

    _prefsLoaded = true;
  }

  Future<void> setRadiusKm(double km) async {
    await _ensurePrefsLoaded();
    final next = km.clamp(2, 5).toDouble();
    if (next == _radiusKm) return;

    _radiusKm = next;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('marketplace.radiusKm', _radiusKm);
    notifyListeners();
    await refreshProducts();
  }

  Future<void> setManualLocation({
    required double lat,
    required double lng,
  }) async {
    await _ensurePrefsLoaded();
    _userLat = lat;
    _userLng = lng;
    _isManualLocation = true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.setDouble('marketplace.userLat', lat);
    await prefs.setDouble('marketplace.userLng', lng);
    await prefs.setBool('marketplace.isManualLocation', true);
    notifyListeners();
    await refreshProducts();
  }

  Future<void> tryUseDeviceLocation() async {
    await _ensurePrefsLoaded();
    if (_isLocating) return;
    _isLocating = true;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        _locationMessage = 'Enable location for nearby results';
        notifyListeners();
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        _locationMessage = 'Enable location for nearby results';
        notifyListeners();
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      _userLat = position.latitude;
      _userLng = position.longitude;
      _isManualLocation = false;
      _locationMessage = null;
      final prefs = await SharedPreferences.getInstance();
      await prefs.setDouble('marketplace.userLat', _userLat!);
      await prefs.setDouble('marketplace.userLng', _userLng!);
      await prefs.setBool('marketplace.isManualLocation', false);

      notifyListeners();
      await refreshProducts();
    } catch (e) {
      _locationMessage = 'Enable location for nearby results';
      notifyListeners();
    } finally {
      _isLocating = false;
    }
  }

  Future<void> loadProducts({bool force = false}) async {
    await _ensurePrefsLoaded();
    if (_isLoading) return;
    if (!force && _products.isNotEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final banners = await _repository.getShopBanners();
      _shopBanners = banners;
    } catch (_) {
      // Keep existing/fallback banners if banner API fails.
    }

    try {
      final next = hasUserLocation
          ? await _repository.getNearbyProducts(
              lat: _userLat!,
              lng: _userLng!,
              radiusKm: _radiusKm,
            )
          : await _repository.getProducts();
      _products = next;
    } catch (e) {
      _errorMessage = 'Failed to load products';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  void upsertProduct(MarketplaceProduct product) {
    final index = _products.indexWhere((p) => p.id == product.id);
    if (index >= 0) {
      final next = [..._products];
      next[index] = product;
      _products = next;
    } else {
      _products = [product, ..._products];
    }
    notifyListeners();
  }

  Future<void> refreshProducts() => loadProducts(force: true);

  Future<void> refreshForShopOpen() async {
    await _ensurePrefsLoaded();
    if (!_isManualLocation) {
      await tryUseDeviceLocation();
      if (!hasUserLocation) {
        await refreshProducts();
      }
      return;
    }
    await refreshProducts();
  }

  int get cartCount => _cartByProductId.values.fold(0, (a, b) => a + b);
  int get wishlistCount => _wishlistProductIds.length;

  bool isInWishlist(String productId) =>
      _wishlistProductIds.contains(productId);
  int cartQuantity(String productId) => _cartByProductId[productId] ?? 0;

  void _scheduleCartSync(String productId) {
    _cartSyncTimersByProductId[productId]?.cancel();

    _cartSyncTimersByProductId[productId] = Timer(
      const Duration(milliseconds: 250),
      () async {
        final qty = cartQuantity(productId);
        try {
          await _repository.setCartItemQuantity(
            productId: productId,
            quantity: qty,
          );
        } catch (_) {
          // Keep UI optimistic; we'll re-sync on next change.
        }
      },
    );
  }

  void setCartQuantity(
    String productId,
    int quantity, {
    bool syncToBackend = true,
  }) {
    final nextQty = quantity < 0 ? 0 : quantity;

    if (nextQty <= 0) {
      _cartByProductId.remove(productId);
    } else {
      _cartByProductId[productId] = nextQty;
    }

    notifyListeners();

    if (syncToBackend) {
      _scheduleCartSync(productId);
    }
  }

  void toggleWishlist(String productId) {
    if (_wishlistProductIds.contains(productId)) {
      _wishlistProductIds.remove(productId);
    } else {
      _wishlistProductIds.add(productId);
    }
    notifyListeners();
  }

  void addToCart(String productId) {
    setCartQuantity(productId, cartQuantity(productId) + 1);
  }

  void removeFromCart(String productId) {
    setCartQuantity(productId, cartQuantity(productId) - 1);
  }

  void clearCart() {
    for (final t in _cartSyncTimersByProductId.values) {
      t.cancel();
    }
    _cartSyncTimersByProductId.clear();
    _cartByProductId.clear();
    notifyListeners();
  }

  List<MarketplaceProduct> get wishlistItems {
    return products.where((p) => _wishlistProductIds.contains(p.id)).toList();
  }

  List<MarketplaceProduct> get cartItems {
    return products.where((p) => _cartByProductId.containsKey(p.id)).toList();
  }
}
