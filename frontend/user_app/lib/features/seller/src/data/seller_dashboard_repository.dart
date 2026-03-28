import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../domain/seller_models.dart';

class SellerDashboardRepository {
  SellerDashboardRepository({Dio? dio}) : _dio = dio ?? DioClient.instance;

  final Dio _dio;

  Future<List<SellerProduct>> getMyProducts() async {
    // NOTE: DioClient.baseUrl already includes `/api`.
    final response = await _dio.get('/produce/my');
    final rows = _extractList(response.data);
    return rows.map(_toProduct).toList();
  }

  Future<void> createProduct(Map<String, dynamic> payload) async {
    await _dio.post('/produce', data: payload);
  }

  Future<void> deleteProduct(String productId) async {
    await _dio.delete('/produce/$productId');
  }

  Future<void> updateProduct(SellerProduct product) async {
    final payload = _buildUpdatePayload(product);
    await _dio.put('/produce/${product.id}', data: payload);
  }

  Future<List<SellerOrder>> getMyStoreOrders() async {
    final response = await _dio.get('/orders/store');
    final rows = _extractList(response.data);
    return rows.map(_toOrder).toList();
  }

  Future<SellerOrder> acceptOrder(String orderId) async {
    final response = await _dio.put('/orders/$orderId/accept');
    return _toOrder(_extractMap(response.data));
  }

  Future<SellerOrder> rejectOrder(String orderId) async {
    final response = await _dio.put('/orders/$orderId/reject');
    return _toOrder(_extractMap(response.data));
  }

  Future<SellerOrder> dispatchOrder(String orderId) async {
    final response = await _dio.put('/orders/$orderId/dispatch');
    return _toOrder(_extractMap(response.data));
  }

  Future<SellerOrder> deliverOrder(String orderId) async {
    final response = await _dio.put('/orders/$orderId/deliver');
    return _toOrder(_extractMap(response.data));
  }

  Future<SellerOrder> readyForPickupOrder(String orderId) async {
    final response = await _dio.put('/orders/$orderId/ready-for-pickup');
    return _toOrder(_extractMap(response.data));
  }

  Future<SellerOrder> pickedUpOrder(String orderId) async {
    final response = await _dio.put('/orders/$orderId/picked-up');
    return _toOrder(_extractMap(response.data));
  }

  SellerDashboardStats computeStats({
    required List<SellerProduct> products,
    required List<SellerOrder> orders,
  }) {
    final completedRevenue = orders
        .where(
          (o) => o.status == SellerOrderStatus.delivered ||
              o.status == SellerOrderStatus.pickedUp ||
              o.status == SellerOrderStatus.completed,
        )
        .fold<double>(0, (sum, o) => sum + o.totalAmount);
    final activeProducts = products.where((p) => p.isActive).length;
    final lowStock = products.where((p) => p.stock <= 5).length;

    return SellerDashboardStats(
      totalRevenue: completedRevenue,
      totalOrders: orders.length,
      activeProducts: activeProducts,
      lowStockProducts: lowStock,
      storeStatusLabel: 'Active',
    );
  }

  List<Map<String, dynamic>> _extractList(dynamic data) {
    if (data is List) {
      return data.whereType<Map>().map((e) => Map<String, dynamic>.from(e)).toList();
    }
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final nested = map['data'] ?? map['items'] ?? map['results'] ?? map['produces'];
      if (nested is List) {
        return nested
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }

  Map<String, dynamic> _extractMap(dynamic data) {
    if (data is Map) return Map<String, dynamic>.from(data);
    return <String, dynamic>{};
  }

  SellerProduct _toProduct(Map<String, dynamic> row) {
    final id = (_first(row, const ['id']) ?? '').toString();
    final name = (_first(row, const ['title']) ?? 'Unnamed Produce').toString();
    final description = (_first(row, const ['description']) ?? '').toString();
    final category = _categoryLabel(_first(row, const ['category']));
    final imageUrl = _first(row, const ['mainImageUrl'])?.toString();
    final expiryDate = _date(_first(row, const ['expiryDate']));
    final price = _num(_first(row, const ['price']));
    final stockQty = _num(_first(row, const ['stockQuantity']));
    final stock = stockQty < 0 ? 0 : stockQty.round();
    final isActive = _isPublished(_first(row, const ['visibilityStatus']));

    return SellerProduct(
      id: id.isEmpty ? 'unknown-${name.hashCode}' : id,
      name: name,
      description: description,
      price: price,
      stock: stock,
      category: category,
      imageUrl: imageUrl,
      expiryDate: expiryDate,
      isActive: isActive,
      raw: row,
    );
  }

  SellerOrder _toOrder(Map<String, dynamic> row) {
    final id = (_first(row, const ['id']) ?? '').toString();
    final buyerName = (_first(row, const ['buyerName']) ?? 'Buyer').toString();
    final createdAt = _date(_first(row, const ['createdAt'])) ?? DateTime.now();
    final totalAmount = _num(_first(row, const ['totalAmount']));

    final status = _parseOrderStatus(_first(row, const ['status']));
    final deliveryStatus = _parseDeliveryStatus(_first(row, const ['deliveryStatus']));

    final fulfillmentIndex = _int(_first(row, const ['fulfillmentType']));
    final fulfillment = (fulfillmentIndex >= 0 && fulfillmentIndex < SellerOrderFulfillmentType.values.length)
        ? SellerOrderFulfillmentType.values[fulfillmentIndex]
        : SellerOrderFulfillmentType.pickup;

    final items = _first(row, const ['items']);
    int itemCount = 0;
    if (items is List) {
      for (final it in items) {
        if (it is Map) {
          itemCount += _int(it['quantity']);
        }
      }
    }

    return SellerOrder(
      id: id,
      buyerName: buyerName,
      itemCount: itemCount,
      totalAmount: totalAmount,
      createdAt: createdAt,
      status: status,
      fulfillmentType: fulfillment,
      deliveryStatus: deliveryStatus,
      contactPhone: (_first(row, const ['contactPhone']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['contactPhone']) ?? '').toString(),
      deliveryStreet: (_first(row, const ['deliveryStreet']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['deliveryStreet']) ?? '').toString(),
      deliveryCity: (_first(row, const ['deliveryCity']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['deliveryCity']) ?? '').toString(),
      deliveryDistrict: (_first(row, const ['deliveryDistrict']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['deliveryDistrict']) ?? '').toString(),
    );
  }

  Map<String, dynamic> _buildUpdatePayload(SellerProduct product) {
    final payload = Map<String, dynamic>.from(product.raw);

    // Backend expects UpdateProduceRequest (PascalCase fields, but JSON is case-insensitive).
    payload['title'] = product.name;
    payload['description'] = product.description;
    payload['price'] = product.price;
    payload['stockQuantity'] = product.stock.toDouble();
    payload['mainImageUrl'] = (payload['mainImageUrl'] ?? product.imageUrl ?? '').toString();

    // Keep required fields from existing raw when present.
    payload['category'] = payload['category'] ?? 0;
    payload['unit'] = payload['unit'] ?? 0;
    payload['expiryDate'] = payload['expiryDate'] ?? DateTime.now().add(const Duration(days: 1)).toIso8601String();
    payload['harvestDate'] = payload['harvestDate'];
    payload['subType'] = payload['subType'];
    payload['isOrganic'] = payload['isOrganic'] ?? false;
    payload['galleryImageUrls'] = payload['galleryImageUrls'] ?? const <String>[];

    // Map the UI availability switch to visibility status.
    payload['visibilityStatus'] = product.isActive ? 1 : 3;

    return payload;
  }

  dynamic _first(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final exact = map[key];
      if (exact != null) return exact;
      final fallbackKey = map.keys.firstWhere(
        (existing) => existing.toLowerCase() == key.toLowerCase(),
        orElse: () => '',
      );
      if (fallbackKey.isNotEmpty) return map[fallbackKey];
    }
    return null;
  }

  bool _isPublished(dynamic value) {
    if (value is num) return value.toInt() == 1;
    if (value is String) return value.trim().toLowerCase() == 'published';
    return false;
  }

  String _categoryLabel(dynamic value) {
    if (value is num) {
      switch (value.toInt()) {
        case 0:
          return 'Vegetables';
        case 1:
          return 'Fruits';
      }
    }
    if (value is String && value.trim().isNotEmpty) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'vegetables' || normalized == 'vegetable') {
        return 'Vegetables';
      }
      if (normalized == 'fruits' || normalized == 'fruit') {
        return 'Fruits';
      }
    }
    return 'Vegetables';
  }

  double _num(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  int _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  DateTime? _date(dynamic value) {
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  SellerOrderStatus _parseOrderStatus(dynamic raw) {
    if (raw is num) {
      final i = raw.toInt();
      if (i >= 0 && i < SellerOrderStatus.values.length) {
        return SellerOrderStatus.values[i];
      }
    }
    if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      for (final s in SellerOrderStatus.values) {
        if (s.name.toLowerCase() == normalized) return s;
      }
    }
    return SellerOrderStatus.pending;
  }

  SellerDeliveryStatus _parseDeliveryStatus(dynamic raw) {
    if (raw is num) {
      final i = raw.toInt();
      if (i >= 0 && i < SellerDeliveryStatus.values.length) {
        return SellerDeliveryStatus.values[i];
      }
    }
    if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      for (final s in SellerDeliveryStatus.values) {
        if (s.name.toLowerCase() == normalized) return s;
      }
    }
    return SellerDeliveryStatus.none;
  }
}
