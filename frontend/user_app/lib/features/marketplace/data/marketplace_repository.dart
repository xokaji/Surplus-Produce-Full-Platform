import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';
import '../domain/marketplace_product.dart';

class MarketplaceRepository {
  MarketplaceRepository({Dio? dio}) : _dio = dio ?? DioClient.instance;

  final Dio _dio;

  Future<List<MarketplaceProduct>> getProducts() async {
    final response = await _dio.get('/produce');
    final rows = _extractList(response.data);

    return rows.map(_toProduct).toList();
  }

  List<Map<String, dynamic>> _extractList(dynamic data) {
    if (data is List) {
      return data
          .whereType<Map>()
          .map((e) => Map<String, dynamic>.from(e))
          .toList();
    }
    if (data is Map) {
      final map = Map<String, dynamic>.from(data);
      final nested = map['data'] ??
          map['items'] ??
          map['results'] ??
          map['produces'] ??
          map['products'];
      if (nested is List) {
        return nested
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }

  MarketplaceProduct _toProduct(Map<String, dynamic> row) {
    final id = (_first(row, const ['id']) ?? '').toString();
    final title = (_first(row, const ['title']) ?? 'Unnamed Produce').toString();
    final category = _categoryLabel(_first(row, const ['category']));
    final price = _num(_first(row, const ['price']));
    final unit = _unitLabel(_first(row, const ['unit']));
    final stockQty = _num(_first(row, const ['stockQuantity']));
    final visibility = _first(row, const ['visibilityStatus']);
    final isOrganic = _bool(_first(row, const ['isOrganic']));
    final imageUrl = (_first(row, const ['mainImageUrl']) ?? '').toString();
    final rating = _num(_first(row, const ['averageRating']));
    final reviews = _int(_first(row, const ['reviewCount']));

    final inStock = stockQty > 0 && _isPublished(visibility);

    return MarketplaceProduct(
      id: id.isEmpty ? 'unknown-${title.hashCode}' : id,
      title: title,
      category: category,
      price: price,
      unit: unit,
      rating: rating,
      reviews: reviews,
      location: 'Sri Lanka',
      inStock: inStock,
      isOrganic: isOrganic,
      imageUrl: imageUrl,
    );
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
    return true;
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
    return 'Vegetables';
  }

  String _unitLabel(dynamic value) {
    if (value is num) {
      switch (value.toInt()) {
        case 0:
          return 'kg';
        case 1:
          return 'g';
        case 2:
          return 'L';
        case 3:
          return 'ml';
        case 4:
          return 'pc';
        case 5:
          return 'pack';
      }
    }
    if (value is String && value.trim().isNotEmpty) return value;
    return 'kg';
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

  bool _bool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value.toInt() != 0;
    if (value is String) {
      final v = value.trim().toLowerCase();
      return v == 'true' || v == '1' || v == 'yes';
    }
    return false;
  }
}
