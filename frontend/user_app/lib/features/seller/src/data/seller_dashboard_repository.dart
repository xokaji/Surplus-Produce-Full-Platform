import 'package:dio/dio.dart';
import '../../../../core/network/dio_client.dart';
import '../domain/seller_models.dart';

class SellerDashboardRepository {
  SellerDashboardRepository({Dio? dio}) : _dio = dio ?? DioClient.instance;

  final Dio _dio;

  Future<List<SellerProduct>> getMyProducts() async {
    final response = await _dio.get('/api/produce/my');
    final rows = _extractList(response.data);
    return rows.map(_toProduct).toList();
  }

  Future<void> updateProduct(SellerProduct product) async {
    final payload = _buildUpdatePayload(product);
    await _dio.put('/api/produce/${product.id}', data: payload);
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
    final id = (_first(row, const ['id', 'produceId', 'productId']) ?? '').toString();
    final name = (_first(row, const ['name', 'title', 'produceName']) ?? 'Unnamed Produce')
        .toString();
    final description = (_first(row, const ['description', 'details']) ?? '').toString();
    final category = (_first(row, const ['category', 'categoryName']) ?? 'General').toString();
    final imageUrl = _first(row, const ['imageUrl', 'thumbnailUrl', 'image'])?.toString();
    final price = _num(_first(row, const ['price', 'unitPrice', 'amount']));
    final stock = _int(_first(row, const ['quantity', 'stock', 'availableQuantity']));
    final isActive = _bool(_first(row, const ['isAvailable', 'isActive', 'active'])) ?? true;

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

    _setExistingOrDefault(payload, const ['name', 'title', 'produceName'], product.name);
    _setExistingOrDefault(
      payload,
      const ['description', 'details'],
      product.description,
    );
    _setExistingOrDefault(payload, const ['price', 'unitPrice', 'amount'], product.price);
    _setExistingOrDefault(
      payload,
      const ['quantity', 'stock', 'availableQuantity'],
      product.stock,
    );
    _setExistingOrDefault(
      payload,
      const ['category', 'categoryName'],
      product.category,
    );
    _setExistingOrDefault(
      payload,
      const ['imageUrl', 'thumbnailUrl', 'image'],
      product.imageUrl ?? '',
    );
    _setExistingOrDefault(
      payload,
      const ['isAvailable', 'isActive', 'active'],
      product.isActive,
    );

    return payload;
  }

  void _setExistingOrDefault(Map<String, dynamic> map, List<String> keys, dynamic value) {
    final existingKey = map.keys.firstWhere(
      (k) => keys.any((target) => target.toLowerCase() == k.toLowerCase()),
      orElse: () => '',
    );
    if (existingKey.isNotEmpty) {
      map[existingKey] = value;
      return;
    }
    map[keys.first] = value;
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

  int _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  double _num(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  bool? _bool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.toLowerCase().trim();
      if (normalized == 'true' || normalized == '1' || normalized == 'yes') return true;
      if (normalized == 'false' || normalized == '0' || normalized == 'no') return false;
    }
    return null;
  }
}
