import 'dart:async';

import 'package:flutter/foundation.dart';
import '../../../../core/services/request_alert_service.dart';
import '../data/seller_dashboard_repository.dart';
import '../domain/seller_models.dart';

class SellerDashboardStore extends ChangeNotifier {
  SellerDashboardStore({SellerDashboardRepository? repository})
    : _repository = repository ?? SellerDashboardRepository();

  final SellerDashboardRepository _repository;

  bool loading = false;
  bool mlLoading = false;
  bool demandLoading = false;
  bool catalogLoading = false;
  String? errorMessage;
  String? mlErrorMessage;
  String? demandErrorMessage;
  String? catalogErrorMessage;
  List<SellerProduct> products = const [];
  List<SellerOrder> orders = const [];
  List<SellerMlSuggestion> mlSuggestions = const [];
  List<SellerDemandSuggestion> demandSuggestions = const [];
  List<SellerProduceCatalogItem> produceCatalog = const [];
  String storeStatusLabel = 'Pending Review';

  final Set<String> _updatingOrderIds = <String>{};
  Set<String> _knownIncomingOrderIds = <String>{};
  bool _hasIncomingOrderBaseline = false;
  bool _isRefreshingOrders = false;

  bool isUpdatingOrder(String orderId) => _updatingOrderIds.contains(orderId);

  bool _isIncomingRequest(SellerOrder order) {
    return order.status == SellerOrderStatus.pending ||
        order.status == SellerOrderStatus.pendingSellerConfirmation;
  }

  Set<String> _incomingOrderIds(Iterable<SellerOrder> orders) {
    return orders.where(_isIncomingRequest).map((order) => order.id).toSet();
  }

  bool _syncIncomingRequestAlert({required bool playSound}) {
    final currentIds = _incomingOrderIds(orders);
    if (!_hasIncomingOrderBaseline) {
      _knownIncomingOrderIds = currentIds;
      _hasIncomingOrderBaseline = true;
      return false;
    }

    final hasNewRequest =
        currentIds.difference(_knownIncomingOrderIds).isNotEmpty;
    _knownIncomingOrderIds = currentIds;
    if (playSound && hasNewRequest) {
      RequestAlertService.playIncomingRequestTone();
    }
    return hasNewRequest;
  }

  bool isExpired(SellerProduct product) {
    final expiry = product.expiryDate;
    if (expiry == null) return false;
    final now = DateTime.now();
    final endOfExpiryDay = DateTime(
      expiry.year,
      expiry.month,
      expiry.day,
      23,
      59,
      59,
    );
    return endOfExpiryDay.isBefore(now);
  }

  List<SellerProduct> get activeProducts =>
      products.where((p) => !isExpired(p)).toList();

  List<SellerProduct> get garbageProducts => products.where(isExpired).toList();

  Future<void> load() async {
    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      products = await _repository.getMyProducts();
      orders = await _repository.getMyStoreOrders();
      _syncIncomingRequestAlert(playSound: false);
      storeStatusLabel = 'Active';
      unawaited(_refreshMlSuggestionsInBackground());
      unawaited(_refreshDemandSuggestionsInBackground());
      unawaited(ensureProduceCatalogLoaded());
    } catch (_) {
      errorMessage = 'Could not load seller dashboard from API.';
      products = const [];
      orders = const [];
      mlSuggestions = const [];
      demandSuggestions = const [];
      produceCatalog = const [];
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
      unawaited(_refreshMlSuggestionsInBackground());
      unawaited(_refreshDemandSuggestionsInBackground());
    } catch (_) {
      errorMessage = 'Product refresh failed.';
    }
    notifyListeners();
  }

  Future<void> refreshOrders() async {
    await refreshOrdersWithAlert();
  }

  Future<bool> refreshOrdersWithAlert() async {
    if (_isRefreshingOrders) return false;
    _isRefreshingOrders = true;
    var hasNewRequest = false;
    try {
      orders = await _repository.getMyStoreOrders();
      errorMessage = null;
      hasNewRequest = _syncIncomingRequestAlert(playSound: true);
    } catch (_) {
      errorMessage = 'Order refresh failed.';
    } finally {
      _isRefreshingOrders = false;
      notifyListeners();
    }
    return hasNewRequest;
  }

  Future<void> refreshMlSuggestions() async {
    if (products.isEmpty) {
      mlSuggestions = const [];
      mlErrorMessage = null;
      return;
    }

    mlLoading = true;
    mlErrorMessage = null;
    notifyListeners();

    try {
      mlSuggestions = await _repository.buildMlSuggestions(activeProducts);
      mlErrorMessage = null;
    } catch (e) {
      mlSuggestions = const [];
      final raw = e.toString();
      if (raw.contains('ML service is unreachable')) {
        mlErrorMessage =
            'AI support is offline at the moment. Please try again later';
      } else {
        mlErrorMessage = 'AI suggestions unavailable right now.';
      }
    } finally {
      mlLoading = false;
      notifyListeners();
    }
  }

  Future<void> refreshDemandSuggestions() async {
    if (products.isEmpty) {
      demandSuggestions = const [];
      demandErrorMessage = null;
      return;
    }

    demandLoading = true;
    demandErrorMessage = null;
    notifyListeners();

    try {
      demandSuggestions = await _repository.buildDemandSuggestions(
        activeProducts,
      );
      demandErrorMessage = null;
    } catch (_) {
      demandSuggestions = const [];
      demandErrorMessage = 'Demand outlook unavailable right now.';
    } finally {
      demandLoading = false;
      notifyListeners();
    }
  }

  Future<void> ensureProduceCatalogLoaded() async {
    if (produceCatalog.isNotEmpty || catalogLoading) return;

    catalogLoading = true;
    catalogErrorMessage = null;
    notifyListeners();

    try {
      produceCatalog = await _repository.getProduceCatalog();
      catalogErrorMessage = null;
    } catch (_) {
      produceCatalog = const [];
      catalogErrorMessage = 'Could not load produce catalog.';
    } finally {
      catalogLoading = false;
      notifyListeners();
    }
  }

  Future<void> createProduct(Map<String, dynamic> payload) async {
    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.createProduct(payload);
      products = await _repository.getMyProducts();
      unawaited(_refreshMlSuggestionsInBackground());
      unawaited(_refreshDemandSuggestionsInBackground());
    } catch (e) {
      // Extract backend error message if available
      String? backendMsg;
      try {
        final dynamic err = e;
        final response = err?.response;
        final data = response?.data;
        if (data is Map) {
          backendMsg = data['message']?.toString() ?? data['title']?.toString();
        } else if (data is String && data.isNotEmpty) {
          backendMsg = data;
        }
      } catch (_) {}
      errorMessage = backendMsg ?? 'Adding product failed. Please try again.';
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
      unawaited(_refreshMlSuggestionsInBackground());
      unawaited(_refreshDemandSuggestionsInBackground());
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

  Future<void> deleteProduct(SellerProduct product) async {
    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      await _repository.deleteProduct(product.id);
      products = await _repository.getMyProducts();
      unawaited(_refreshMlSuggestionsInBackground());
      unawaited(_refreshDemandSuggestionsInBackground());
    } catch (_) {
      errorMessage = 'Deleting product failed.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> clearExpiredProducts() async {
    final expired = garbageProducts;
    if (expired.isEmpty) return;

    loading = true;
    errorMessage = null;
    notifyListeners();

    try {
      for (final product in expired) {
        await _repository.deleteProduct(product.id);
      }
      products = await _repository.getMyProducts();
      unawaited(_refreshMlSuggestionsInBackground());
      unawaited(_refreshDemandSuggestionsInBackground());
    } catch (_) {
      errorMessage = 'Cleaning expired products failed.';
    } finally {
      loading = false;
      notifyListeners();
    }
  }

  Future<void> updateOrderStatus(
    String orderId,
    SellerOrderStatus status, {
    String? reason,
  }) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return;
    if (_updatingOrderIds.contains(orderId)) return;

    final old = orders[index];
    orders = [
      ...orders.take(index),
      old.copyWith(
        status: status,
        rejectionReason:
            status == SellerOrderStatus.rejected ? reason : old.rejectionReason,
      ),
      ...orders.skip(index + 1),
    ];
    _updatingOrderIds.add(orderId);
    notifyListeners();

    try {
      final updated = await _applyRemoteStatus(orderId, status, reason: reason);
      final nextIndex = orders.indexWhere((o) => o.id == orderId);
      if (nextIndex != -1) {
        orders = [
          ...orders.take(nextIndex),
          updated,
          ...orders.skip(nextIndex + 1),
        ];
      }
      errorMessage = null;
    } catch (_) {
      final revertIndex = orders.indexWhere((o) => o.id == orderId);
      if (revertIndex != -1) {
        orders = [
          ...orders.take(revertIndex),
          old,
          ...orders.skip(revertIndex + 1),
        ];
      }
      errorMessage = 'Updating order failed.';
    } finally {
      _updatingOrderIds.remove(orderId);
      notifyListeners();
    }
  }

  Future<SellerOrder> _applyRemoteStatus(
    String orderId,
    SellerOrderStatus status, {
    String? reason,
  }) {
    switch (status) {
      case SellerOrderStatus.accepted:
      case SellerOrderStatus.sellerConfirmed:
        return _repository.acceptOrder(orderId);
      case SellerOrderStatus.rejected:
        return _repository.rejectOrder(orderId, reason: reason);
      case SellerOrderStatus.dispatched:
        return _repository.dispatchOrder(orderId);
      case SellerOrderStatus.delivered:
        return _repository.deliverOrder(orderId);
      case SellerOrderStatus.readyForPickup:
        return _repository.readyForPickupOrder(orderId);
      case SellerOrderStatus.pickedUp:
        return _repository.pickedUpOrder(orderId);
      case SellerOrderStatus.pending:
      case SellerOrderStatus.completed:
      case SellerOrderStatus.pendingSellerConfirmation:
        throw Exception('Unsupported status update');
    }
  }

  SellerDashboardStats get stats {
    final raw = _repository.computeStats(
      products: activeProducts,
      orders: orders,
    );
    return SellerDashboardStats(
      totalRevenue: raw.totalRevenue,
      totalOrders: raw.totalOrders,
      activeProducts: raw.activeProducts,
      lowStockProducts: raw.lowStockProducts,
      storeStatusLabel: storeStatusLabel,
    );
  }

  List<SellerOrder> get recentOrders =>
      [...orders]..sort((a, b) => b.createdAt.compareTo(a.createdAt));

  Future<void> _refreshMlSuggestionsInBackground() async {
    try {
      await refreshMlSuggestions();
    } catch (_) {
      // refreshMlSuggestions already updates mlErrorMessage on failure.
    }
  }

  Future<void> _refreshDemandSuggestionsInBackground() async {
    try {
      await refreshDemandSuggestions();
    } catch (_) {
      // refreshDemandSuggestions already updates demandErrorMessage on failure.
    }
  }

  Future<SellerDemandSuggestion?> previewDemandForDraft({
    required String productName,
    required String category,
    required double price,
    required double stock,
  }) {
    return _repository.predictDemandForDraft(
      productId: 'draft',
      productName: productName,
      category: category,
      price: price,
      stock: stock,
    );
  }

  Future<SellerPriceRecommendation?> recommendPriceForDraft({
    required String productName,
    String? category,
    double? currentPrice,
    double? stockQuantity,
    int? daysToExpiry,
  }) {
    return _repository.predictPriceForDraft(
      productName: productName,
      category: category,
      currentPrice: currentPrice,
      stockQuantity: stockQuantity,
      daysToExpiry: daysToExpiry,
    );
  }
}
