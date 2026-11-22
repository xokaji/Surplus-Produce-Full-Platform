import 'dart:async';

import 'package:dio/dio.dart';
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

  void clearError() {
    if (errorMessage == null) return;
    errorMessage = null;
    notifyListeners();
  }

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

  /// Calendar days remaining until [product.expiryDate] (0 = expires today, negative = expired).
  int? daysUntilExpiry(SellerProduct product) {
    final expiry = product.expiryDate;
    if (expiry == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final expiryDay = DateTime(expiry.year, expiry.month, expiry.day);
    return expiryDay.difference(today).inDays;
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

  Future<bool> saveProduct(SellerProduct updated) async {
    final index = products.indexWhere((p) => p.id == updated.id);
    if (index == -1) return false;

    final syncedRaw = Map<String, dynamic>.from(updated.raw)
      ..['title'] = updated.name
      ..['description'] = updated.description
      ..['price'] = updated.price
      ..['stockQuantity'] = updated.stock.toDouble()
      ..['visibilityStatus'] = updated.isActive ? 1 : 3;
    if (updated.expiryDate != null) {
      syncedRaw['expiryDate'] = updated.expiryDate!.toUtc().toIso8601String();
    }
    final syncedProduct = updated.copyWith(raw: syncedRaw);

    final old = products[index];
    final next = [...products]..[index] = syncedProduct;
    products = next;
    notifyListeners();

    var succeeded = false;
    try {
      await _repository.updateProduct(syncedProduct);
      errorMessage = null;
      succeeded = true;
      unawaited(_refreshMlSuggestionsInBackground());
      unawaited(_refreshDemandSuggestionsInBackground());
    } catch (e) {
      products = [...products]..[index] = old;
      errorMessage = _extractErrorMessage(
        e,
        fallback: 'Saving product failed. Reverted local changes.',
      );
    }
    notifyListeners();
    return succeeded;
  }

  Future<bool> relistProduct(
    SellerProduct product, {
    required int stock,
    required DateTime expiryDate,
    double? price,
  }) async {
    final safeStock = stock < 1 ? 1 : stock;
    final safePrice = (price != null && price > 0) ? price : product.price;
    final utcExpiry = DateTime.utc(
      expiryDate.year,
      expiryDate.month,
      expiryDate.day,
      23,
      59,
      0,
    );
    final updatedRaw = Map<String, dynamic>.from(product.raw)
      ..['expiryDate'] = utcExpiry.toIso8601String()
      ..['harvestDate'] = DateTime.now().toUtc().toIso8601String();

    final relisted = product.copyWith(
      stock: safeStock,
      price: safePrice,
      expiryDate: utcExpiry,
      isActive: true,
      raw: updatedRaw,
    );

    final ok = await saveProduct(relisted);
    if (ok) {
      try {
        products = await _repository.getMyProducts();
        notifyListeners();
      } catch (_) {}
    }
    return ok;
  }

  Future<bool> updateStock(SellerProduct product, int stock) {
    return saveProduct(product.copyWith(stock: stock < 0 ? 0 : stock));
  }

  Future<bool> toggleAvailability(SellerProduct product) {
    return saveProduct(product.copyWith(isActive: !product.isActive));
  }

  Future<bool> deleteProduct(SellerProduct product) async {
    return deleteProductsBatch([product]);
  }

  Future<bool> deleteProductsBatch(List<SellerProduct> targets) async {
    if (targets.isEmpty) return true;

    loading = true;
    errorMessage = null;
    notifyListeners();

    var succeeded = false;
    try {
      for (final product in targets) {
        await _repository.deleteProduct(product.id);
      }
      products = await _repository.getMyProducts();
      unawaited(_refreshMlSuggestionsInBackground());
      unawaited(_refreshDemandSuggestionsInBackground());
      succeeded = true;
    } catch (e) {
      errorMessage = _extractErrorMessage(
        e,
        fallback: targets.length == 1
            ? 'Deleting product failed.'
            : 'Cleaning expired products failed.',
      );
    } finally {
      loading = false;
      notifyListeners();
    }
    return succeeded;
  }

  Future<bool> clearExpiredProducts() {
    return deleteProductsBatch(garbageProducts);
  }

  Future<bool> updateOrderStatus(
    String orderId,
    SellerOrderStatus status, {
    String? reason,
  }) async {
    final index = orders.indexWhere((o) => o.id == orderId);
    if (index == -1) return false;
    if (_updatingOrderIds.contains(orderId)) return false;

    final old = orders[index];
    errorMessage = null;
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

    var succeeded = false;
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
      _syncIncomingRequestAlert(playSound: false);
      errorMessage = null;
      succeeded = true;
    } catch (e) {
      final revertIndex = orders.indexWhere((o) => o.id == orderId);
      if (revertIndex != -1) {
        orders = [
          ...orders.take(revertIndex),
          old,
          ...orders.skip(revertIndex + 1),
        ];
      }
      errorMessage = _extractErrorMessage(e);

      // Re-sync orders silently if backend rejected due to stale order status (400/404/409).
      final statusCode = e is DioException ? e.response?.statusCode : null;
      if (statusCode == 400 || statusCode == 404 || statusCode == 409) {
        try {
          orders = await _repository.getMyStoreOrders();
          _syncIncomingRequestAlert(playSound: false);
        } catch (_) {}
      }
    } finally {
      _updatingOrderIds.remove(orderId);
      notifyListeners();
    }
    return succeeded;
  }

  String _extractErrorMessage(
    Object error, {
    String fallback = 'Updating order failed.',
  }) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final msg = (data['message'] ?? data['title'] ?? data['error'] ?? '')
            .toString()
            .trim();
        if (msg.isNotEmpty) return msg;
      } else if (data is String && data.trim().isNotEmpty && data.length < 180) {
        return data.trim();
      }
    }
    return fallback;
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
      case SellerOrderStatus.cancelled:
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
