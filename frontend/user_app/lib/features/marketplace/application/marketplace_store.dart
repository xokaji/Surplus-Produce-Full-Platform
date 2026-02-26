import 'package:flutter/foundation.dart';
import '../data/marketplace_repository.dart';
import '../domain/marketplace_product.dart';

class MarketplaceStore extends ChangeNotifier {
  MarketplaceStore._({MarketplaceRepository? repository})
      : _repository = repository ?? MarketplaceRepository();

  static final MarketplaceStore instance = MarketplaceStore._();
  final MarketplaceRepository _repository;

  List<MarketplaceProduct> _products = const [];
  bool _isLoading = false;
  String? _errorMessage;

  final Map<String, int> _cartByProductId = {};
  final Set<String> _wishlistProductIds = {};

  List<MarketplaceProduct> get products => _products;

  bool get isLoading => _isLoading;
  String? get errorMessage => _errorMessage;

  List<String> get categories {
    final set = <String>{};
    for (final p in _products) {
      if (p.category.trim().isNotEmpty) set.add(p.category);
    }
    return set.toList()..sort();
  }

  Future<void> loadProducts({bool force = false}) async {
    if (_isLoading) return;
    if (!force && _products.isNotEmpty) return;

    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final next = await _repository.getProducts();
      _products = next;
    } catch (e) {
      _errorMessage = 'Failed to load products';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshProducts() => loadProducts(force: true);

  int get cartCount => _cartByProductId.values.fold(0, (a, b) => a + b);
  int get wishlistCount => _wishlistProductIds.length;

  bool isInWishlist(String productId) => _wishlistProductIds.contains(productId);
  int cartQuantity(String productId) => _cartByProductId[productId] ?? 0;

  void toggleWishlist(String productId) {
    if (_wishlistProductIds.contains(productId)) {
      _wishlistProductIds.remove(productId);
    } else {
      _wishlistProductIds.add(productId);
    }
    notifyListeners();
  }

  void addToCart(String productId) {
    _cartByProductId[productId] = (_cartByProductId[productId] ?? 0) + 1;
    notifyListeners();
  }

  void removeFromCart(String productId) {
    final qty = _cartByProductId[productId] ?? 0;
    if (qty <= 1) {
      _cartByProductId.remove(productId);
    } else {
      _cartByProductId[productId] = qty - 1;
    }
    notifyListeners();
  }

  List<MarketplaceProduct> get wishlistItems {
    return products.where((p) => _wishlistProductIds.contains(p.id)).toList();
  }

  List<MarketplaceProduct> get cartItems {
    return products.where((p) => _cartByProductId.containsKey(p.id)).toList();
  }
}

