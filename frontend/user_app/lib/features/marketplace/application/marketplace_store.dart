import 'package:flutter/foundation.dart';
import '../data/mock_marketplace_repository.dart';
import '../domain/marketplace_product.dart';

class MarketplaceStore extends ChangeNotifier {
  MarketplaceStore._();

  static final MarketplaceStore instance = MarketplaceStore._();
  static const MockMarketplaceRepository _repository = MockMarketplaceRepository();

  final Map<String, int> _cartByProductId = {};
  final Set<String> _wishlistProductIds = {};

  List<MarketplaceProduct> get products => _repository.getProducts();
  List<String> get categories => _repository.getCategories();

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
