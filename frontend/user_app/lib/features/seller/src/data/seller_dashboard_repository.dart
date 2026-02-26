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

  Future<void> updateProduct(SellerProduct product) async {
    final payload = _buildUpdatePayload(product);
    await _dio.put('/produce/${product.id}', data: payload);
  }

  List<SellerOrder> mockOrders() {
    return [
      SellerOrder(
        id: 'ORD-2401',
        buyerName: 'Nimal Perera',
        itemCount: 4,
        totalAmount: 3450,
        createdAt: DateTime.now().subtract(const Duration(hours: 2)),
        status: SellerOrderStatus.pending,
      ),
      SellerOrder(
        id: 'ORD-2398',
        buyerName: 'Iresha Silva',
        itemCount: 2,
        totalAmount: 1480,
        createdAt: DateTime.now().subtract(const Duration(hours: 5)),
        status: SellerOrderStatus.accepted,
      ),
      SellerOrder(
        id: 'ORD-2390',
        buyerName: 'Kasun Jay',
        itemCount: 6,
        totalAmount: 5220,
        createdAt: DateTime.now().subtract(const Duration(days: 1)),
        status: SellerOrderStatus.dispatched,
      ),
      SellerOrder(
        id: 'ORD-2388',
        buyerName: 'Dinithi Fernando',
        itemCount: 3,
        totalAmount: 2120,
        createdAt: DateTime.now().subtract(const Duration(days: 2)),
        status: SellerOrderStatus.delivered,
      ),
    ];
  }

  SellerDashboardStats computeStats({
    required List<SellerProduct> products,
    required List<SellerOrder> orders,
  }) {
    final completedRevenue = orders
        .where((o) => o.status == SellerOrderStatus.delivered)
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

  SellerProduct _toProduct(Map<String, dynamic> row) {
    final id = (_first(row, const ['id']) ?? '').toString();
    final name = (_first(row, const ['title']) ?? 'Unnamed Produce').toString();
    final description = (_first(row, const ['description']) ?? '').toString();
    final category = _categoryLabel(_first(row, const ['category']));
    final imageUrl = _first(row, const ['mainImageUrl'])?.toString();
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
      isActive: isActive,
      raw: row,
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
        case 2:
          return 'Dairy';
        case 3:
          return 'Bakery';
      }
    }
    if (value is String && value.trim().isNotEmpty) return value;
    return 'General';
  }

  double _num(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }
}
