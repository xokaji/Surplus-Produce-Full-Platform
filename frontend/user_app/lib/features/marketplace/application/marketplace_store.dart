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
  StreamSubscription<Position>? _positionStreamSub;
  DateTime? _lastLiveRefreshAt;

  final Map<String, int> _cartByProductId = {};
  final Map<String, MarketplaceProduct> _cartProductsById = {};
  final Map<String, Timer> _cartSyncTimersByProductId = {};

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

    // Do not persist location coordinates across launches; stale browser/device
    // geolocation can make users appear stuck at an old point.
    _userLat = null;
    _userLng = null;
    _isManualLocation = false;
    await prefs.remove('marketplace.userLat');
    await prefs.remove('marketplace.userLng');
    await prefs.remove('marketplace.isManualLocation');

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
    await _stopLiveLocationStream();
    notifyListeners();
    await refreshProducts();
  }

  Future<void> tryUseDeviceLocation({bool refreshAfterUpdate = true}) async {
    await _ensurePrefsLoaded();
    if (_isLocating) return;
    _isLocating = true;

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        await _stopLiveLocationStream();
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
        await _stopLiveLocationStream();
        _locationMessage = 'Enable location for nearby results';
        notifyListeners();
        return;
      }

      final locationSettings = kIsWeb
          ? WebSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              maximumAge: Duration.zero,
              timeLimit: Duration(seconds: 15),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              timeLimit: Duration(seconds: 15),
            );

      final position = await Geolocator.getCurrentPosition(
        locationSettings: locationSettings,
      );

      _userLat = position.latitude;
      _userLng = position.longitude;
      _isManualLocation = false;
      if (kIsWeb) {
        _locationMessage =
            'Using browser location. If inaccurate, disable VPN/proxy and allow precise location in browser/site settings.';
      } else {
        _locationMessage = null;
      }

      notifyListeners();
      _startLiveLocationStream();
      if (refreshAfterUpdate) {
        await loadProducts(force: true);
      }
    } catch (e) {
      await _stopLiveLocationStream();
      _locationMessage = 'Enable location for nearby results';
      notifyListeners();
    } finally {
      _isLocating = false;
    }
  }

  void _startLiveLocationStream() {
    if (_isManualLocation) return;
    _positionStreamSub?.cancel();

    final locationSettings = kIsWeb
        ? WebSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 15,
            maximumAge: const Duration(seconds: 2),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 15,
          );

    _positionStreamSub =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (position) {
            final nextLat = position.latitude;
            final nextLng = position.longitude;
            final hasMeaningfulChange =
                _userLat == null ||
                _userLng == null ||
                (nextLat - _userLat!).abs() > 0.00005 ||
                (nextLng - _userLng!).abs() > 0.00005;

            if (!hasMeaningfulChange) return;

            _userLat = nextLat;
            _userLng = nextLng;
            _isManualLocation = false;
            notifyListeners();

            final now = DateTime.now();
            if (_lastLiveRefreshAt != null &&
                now.difference(_lastLiveRefreshAt!) <
                    const Duration(seconds: 8)) {
              return;
            }
            _lastLiveRefreshAt = now;
            unawaited(loadProducts(force: true));
          },
        );
  }

  Future<void> _stopLiveLocationStream() async {
    await _positionStreamSub?.cancel();
    _positionStreamSub = null;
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
      for (final product in next) {
        if (_cartByProductId.containsKey(product.id)) {
          _cartProductsById[product.id] = product;
        }
      }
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
    if (_cartByProductId.containsKey(product.id)) {
      _cartProductsById[product.id] = product;
    }
    notifyListeners();
  }

  Future<void> refreshProducts() async {
    await _ensurePrefsLoaded();
    if (!_isManualLocation) {
      await tryUseDeviceLocation(refreshAfterUpdate: false);
    }
    await loadProducts(force: true);
  }

  Future<void> refreshForShopOpen() async {
    await _ensurePrefsLoaded();
    if (!_isManualLocation) {
      await tryUseDeviceLocation(refreshAfterUpdate: false);
      if (!hasUserLocation) {
        await refreshProducts();
      }
      return;
    }
    await refreshProducts();
  }

  int get cartCount => _cartByProductId.values.fold(0, (a, b) => a + b);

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
    final product =
        _cartProductsById[productId] ??
        _products.where((item) => item.id == productId).firstOrNull;
    final stockLimit = product?.stockQuantity?.floor();
    final cappedQuantity = stockLimit == null
        ? quantity
        : quantity.clamp(0, stockLimit);
    final nextQty = cappedQuantity < 0 ? 0 : cappedQuantity;

    if (nextQty <= 0) {
      _cartByProductId.remove(productId);
      _cartProductsById.remove(productId);
    } else {
      _cartByProductId[productId] = nextQty;
      if (product != null) _cartProductsById[productId] = product;
    }

    notifyListeners();

    if (syncToBackend) {
      _scheduleCartSync(productId);
    }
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
    _cartProductsById.clear();
    notifyListeners();
  }

  List<MarketplaceProduct> get cartItems {
    return _cartByProductId.keys
        .map(
          (id) =>
              _cartProductsById[id] ??
              products.where((p) => p.id == id).firstOrNull,
        )
        .whereType<MarketplaceProduct>()
        .toList();
  }

  @override
  void dispose() {
    for (final t in _cartSyncTimersByProductId.values) {
      t.cancel();
    }
    _cartSyncTimersByProductId.clear();
    unawaited(_stopLiveLocationStream());
    super.dispose();
  }
}
