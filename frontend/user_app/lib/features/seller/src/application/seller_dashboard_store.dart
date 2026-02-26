import 'package:flutter/foundation.dart';
import '../data/seller_dashboard_repository.dart';
import '../domain/seller_models.dart';

class SellerDashboardStore extends ChangeNotifier {
  SellerDashboardStore({SellerDashboardRepository? repository})
    : _repository = repository ?? SellerDashboardRepository() {
    orders = _repository.mockOrders();
  }

  final SellerDashboardRepository _repository;

  bool loading = false;
  String? errorMessage;
  List<SellerProduct> products = const [];
  List<SellerOrder> orders = const [];
  String storeStatusLabel = 'Pending Review';

  Future<void> load() async {
    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      products = await _repository.getMyProducts();
      storeStatusLabel = 'Active';
    } catch (_) {
      errorMessage = 'Could not load products from API. Showing dashboard with mock summaries.';
      products = const [];
      storeStatusLabel = 'Pending Review';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> refreshProducts() async {
    try {
      products = await _repository.getMyProducts();
      errorMessage = null;
    } catch (_) {
      errorMessage = 'Product refresh failed.';
    }
    notifyListeners();
  }

  Future<void> createProduct(Map<String, dynamic> payload) async {
    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.createProduct(payload);
      products = await _repository.getMyProducts();
    } catch (_) {
      errorMessage = 'Adding product failed.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> saveProduct(SellerProduct updated) async {
    final index = products.indexWhere((p) => p.id == updated.id);
    if (index == -1) return;

    final old = products[index];
    final next = [...products]..[index] = updated;
    products = next;
    notifyListeners();

    try {
      await _repository.updateProduct(updated);
      errorMessage = null;
    } catch (_) {
      products = [...products]..[index] = old;
      errorMessage = 'Saving product failed. Reverted local changes.';
    }
    notifyListeners();
  }

  Future<void> updateStock(SellerProduct product, int stock) async {
    await saveProduct(product.copyWith(stock: stock < 0 ? 0 : stock));
  }

  Future<void> toggleAvailability(SellerProduct product) async {
    await saveProduct(product.copyWith(isActive: !product.isActive));
  }

  void updateOrderStatus(String orderId, SellerOrderStatus status) {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    orders = [
      ...orders.take(index),
      orders[index].copyWith(status: status),
      ...orders.skip(index + 1),
    ];
    notifyListeners();
  }

  SellerDashboardStats get stats {
    final raw = _repository.computeStats(products: products, orders: orders);
    return SellerDashboardStats(
      totalRevenue: raw.totalRevenue,
      totalOrders: raw.totalOrders,
      activeProducts: raw.activeProducts,
      lowStockProducts: raw.lowStockProducts,
      storeStatusLabel: storeStatusLabel,
    );
  }

  List<SellerOrder> get recentOrders => [...orders]
    ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
}
