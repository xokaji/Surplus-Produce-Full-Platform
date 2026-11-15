import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/services/auth_session_service.dart';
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
  String? _lastCartSyncError;

  bool _prefsLoaded = false;
  bool _isLocating = false;
  bool _cartHydrated = false;
  bool _hydratingCart = false;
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
  String? get lastCartSyncError => _lastCartSyncError;

  double get radiusKm => _radiusKm;
  double? get userLatitude => _userLat;
  double? get userLongitude => _userLng;
  bool get hasUserLocation => _userLat != null && _userLng != null;
  bool get isManualLocation => _isManualLocation;

  /// Consumes and clears the latest cart sync error so the UI can show a
  /// SnackBar once without repeating on unrelated rebuilds.
  String? consumeCartSyncError() {
    final msg = _lastCartSyncError;
    _lastCartSyncError = null;
    return msg;
  }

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

    _userLat = null;
    _userLng = null;
    _isManualLocation = false;
    await prefs.remove('marketplace.userLat');
    await prefs.remove('marketplace.userLng');
    await prefs.remove('marketplace.isManualLocation');

    _prefsLoaded = true;
  }

  /// Hydrates the local cart from `GET /cart` so items persist across app
  /// restarts and sessions.
  Future<void> hydrateCart({bool force = false}) async {
    if (_hydratingCart) return;
    if (_cartHydrated && !force) return;
    if (AuthSessionService.currentUser == null) return;

    _hydratingCart = true;
    try {
      final serverItems = await _repository.getCart();
      _cartByProductId.clear();

      final missingIds = <String>[];
      for (final item in serverItems) {
        _cartByProductId[item.productId] = item.quantity;
        final existing =
            _products.where((p) => p.id == item.productId).firstOrNull ??
            _cartProductsById[item.productId] ??
            item.productSnapshot;
        if (existing != null) {
          _cartProductsById[item.productId] = existing;
        } else {
          missingIds.add(item.productId);
        }
      }

      for (final id in missingIds) {
        try {
          final loaded = await _repository.getProductById(id: id);
          _cartProductsById[id] = loaded;
        } catch (_) {}
      }

      _cartHydrated = true;
      notifyListeners();
    } catch (_) {
      // Non-fatal on cold start; will retry on next refresh.
    } finally {
      _hydratingCart = false;
    }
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
              timeLimit: Duration(seconds: 12),
            )
          : const LocationSettings(
              accuracy: LocationAccuracy.bestForNavigation,
              timeLimit: Duration(seconds: 12),
            );

      final position = await Geolocator.getCurrentPosition(
        locationSettings: locationSettings,
      ).timeout(const Duration(seconds: 12));

      _userLat = position.latitude;
      _userLng = position.longitude;
      _isManualLocation = false;
      if (kIsWeb) {
        _locationMessage =
            'Using browser location. Long-press map to adjust pin.';
      } else {
        _locationMessage = null;
      }

      notifyListeners();
      _startLiveLocationStream();
      if (refreshAfterUpdate) {
        await loadProducts(force: true);
      }
    } catch (_) {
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
            distanceFilter: 25,
            maximumAge: const Duration(seconds: 4),
          )
        : const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 25,
          );

    _positionStreamSub =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen(
          (position) {
            final nextLat = position.latitude;
            final nextLng = position.longitude;
            final hasMeaningfulChange =
                _userLat == null ||
                _userLng == null ||
                (nextLat - _userLat!).abs() > 0.0001 ||
                (nextLng - _userLng!).abs() > 0.0001;

            if (!hasMeaningfulChange) return;

            _userLat = nextLat;
            _userLng = nextLng;
            _isManualLocation = false;
            notifyListeners();

            final now = DateTime.now();
            if (_lastLiveRefreshAt != null &&
                now.difference(_lastLiveRefreshAt!) <
                    const Duration(seconds: 12)) {
              return;
            }
            _lastLiveRefreshAt = now;
            unawaited(loadProducts(force: true));
          },
          onError: (_) {},
        );
  }

  Future<void> _stopLiveLocationStream() async {
    await _positionStreamSub?.cancel();
    _positionStreamSub = null;
  }

  Future<void> loadProducts({bool force = false}) async {
    await _ensurePrefsLoaded();
    if (!_cartHydrated) {
      unawaited(hydrateCart());
    }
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
      _errorMessage = ApiErrorFormatter.format(
        e,
        fallback: 'Failed to load products.',
      );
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
    unawaited(hydrateCart(force: true));
    if (!_isManualLocation) {
      await tryUseDeviceLocation(refreshAfterUpdate: false);
    }
    await loadProducts(force: true);
  }

  Future<void> refreshForShopOpen() async {
    await _ensurePrefsLoaded();
    unawaited(hydrateCart(force: true));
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

  double get cartOriginalSubtotal {
    return cartItems.fold<double>(
      0,
      (sum, item) => sum + item.price * cartQuantity(item.id),
    );
  }

  double get cartEffectiveSubtotal {
    return cartItems.fold<double>(
      0,
      (sum, item) => sum + item.effectivePrice * cartQuantity(item.id),
    );
  }

  double get cartTotalDiscountSaved {
    final saved = cartOriginalSubtotal - cartEffectiveSubtotal;
    return saved > 0 ? saved : 0.0;
  }

  void _scheduleCartSync(String productId, int previousQty) {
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
        } catch (e) {
          _lastCartSyncError = ApiErrorFormatter.format(
            e,
            fallback: 'Could not sync cart item with server.',
          );
          if (previousQty <= 0) {
            _cartByProductId.remove(productId);
            _cartProductsById.remove(productId);
          } else {
            _cartByProductId[productId] = previousQty;
          }
          notifyListeners();
        }
      },
    );
  }

  void setCartQuantity(
    String productId,
    int quantity, {
    bool syncToBackend = true,
  }) {
    final previousQty = cartQuantity(productId);
    final product =
        _cartProductsById[productId] ??
        _products.where((item) => item.id == productId).firstOrNull;

    if (product != null && product.isOwnedByCurrentUser && quantity > 0) {
      _lastCartSyncError = "You can't add your own store's produce to the cart.";
      notifyListeners();
      return;
    }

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
      _scheduleCartSync(productId, previousQty);
    }
  }

  void addToCart(String productId) {
    setCartQuantity(productId, cartQuantity(productId) + 1);
  }

  void removeFromCart(String productId) {
    setCartQuantity(productId, cartQuantity(productId) - 1);
  }

  String? get currentCartStoreId {
    for (final item in cartItems) {
      final sId = item.sellerStoreId?.trim();
      if (sId != null && sId.isNotEmpty) return sId;
    }
    return null;
  }

  String? get currentCartStoreName {
    for (final item in cartItems) {
      final sName = item.storeName?.trim();
      if (sName != null && sName.isNotEmpty) return sName;
    }
    return null;
  }

  bool isDifferentStore(MarketplaceProduct product) {
    if (_cartByProductId.isEmpty) return false;
    final currentStoreId = currentCartStoreId;
    if (currentStoreId == null) return false;
    final newStoreId = product.sellerStoreId?.trim();
    if (newStoreId == null || newStoreId.isEmpty) return false;
    return currentStoreId != newStoreId;
  }

  Future<void> clearCart({bool syncToBackend = true}) async {
    for (final t in _cartSyncTimersByProductId.values) {
      t.cancel();
    }
    _cartSyncTimersByProductId.clear();
    _cartByProductId.clear();
    _cartProductsById.clear();
    notifyListeners();

    if (syncToBackend) {
      await _repository.clearCart();
    }
  }

  /// Completely clears user session state on logout so User B never inherits
  /// User A's cart, products, or active location stream.
  void resetSession() {
    for (final t in _cartSyncTimersByProductId.values) {
      t.cancel();
    }
    _cartSyncTimersByProductId.clear();
    _cartByProductId.clear();
    _cartProductsById.clear();
    _products = const [];
    _errorMessage = null;
    _lastCartSyncError = null;
    _cartHydrated = false;
    unawaited(_stopLiveLocationStream());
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
