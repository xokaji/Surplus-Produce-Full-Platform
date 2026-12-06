import 'package:dio/dio.dart';

import '../../../core/network/dio_client.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../domain/marketplace_order.dart';
import '../domain/marketplace_product.dart';
import '../domain/marketplace_shop_banner.dart';

class MarketplaceServerCartItem {
  const MarketplaceServerCartItem({
    required this.productId,
    required this.quantity,
    this.productSnapshot,
  });

  final String productId;
  final int quantity;
  final MarketplaceProduct? productSnapshot;
}

class MarketplaceRepository {
  MarketplaceRepository({Dio? dio}) : _dio = dio ?? DioClient.instance;

  final Dio _dio;

  Future<List<MarketplaceProduct>> getProducts() async {
    final response = await _dio.get('/produce');
    final rows = _extractList(response.data);

    return rows.map(_toProduct).toList();
  }

  Future<MarketplaceProduct> getProductById({required String id}) async {
    final response = await _dio.get('/produce/$id');
    if (response.data is Map) {
      return _toProduct(Map<String, dynamic>.from(response.data as Map));
    }
    throw Exception('Invalid product response');
  }

  Future<List<MarketplaceProduct>> getNearbyProducts({
    required double lat,
    required double lng,
    required double radiusKm,
  }) async {
    final response = await _dio.get(
      '/produce/nearby',
      queryParameters: {'lat': lat, 'lng': lng, 'radiusKm': radiusKm},
    );

    final rows = _extractList(response.data);
    return rows.map(_toNearbyProduct).toList();
  }

  Future<List<MarketplaceServerCartItem>> getCart() async {
    final response = await _dio.get('/cart');
    final rows = _extractList(response.data);
    final items = <MarketplaceServerCartItem>[];

    for (final row in rows) {
      final productId =
          (_first(row, const ['produceId', 'productId', 'id']) ?? '')
              .toString()
              .trim();
      final qty = _int(_first(row, const ['quantity', 'qty']));
      if (productId.isEmpty || qty <= 0) continue;

      MarketplaceProduct? snapshot;
      final title = (_first(row, const ['title', 'produceTitle', 'name']) ?? '')
          .toString()
          .trim();
      if (title.isNotEmpty) {
        final rawPrice = _num(
          _first(row, const ['originalPrice', 'basePrice', 'price', 'unitPrice']),
        );
        final rawEffective = _num(
          _first(row, const ['effectivePrice', 'unitPrice', 'price']),
        );
        final rawDiscount = _int(_first(row, const ['discountPercent']));
        final price = rawPrice > 0 ? rawPrice : rawEffective;
        final effectivePrice = rawEffective > 0 ? rawEffective : price;
        final imageUrl = BackendImageUploadService.resolveMediaUrl(
          (_first(row, const ['imageUrl', 'mainImageUrl', 'produceImageUrl']) ??
                  '')
              .toString(),
        );
        final stockQty = _first(row, const ['stockQuantity', 'availableStock']);
        final sellerStoreId =
            (_first(row, const ['sellerStoreId']) ?? '').toString().trim();
        final storeName =
            (_first(row, const ['sellerStoreName', 'storeName']) ?? '')
                .toString()
                .trim();

        snapshot = MarketplaceProduct(
          id: productId,
          title: title,
          category: _categoryLabel(_first(row, const ['category'])),
          price: price,
          effectivePrice: effectivePrice,
          discountPercent: rawDiscount,
          unit: _unitLabel(_first(row, const ['unit'])),
          rating: _num(_first(row, const ['averageRating'])),
          reviews: _int(_first(row, const ['reviewCount'])),
          location: 'Sri Lanka',
          inStock: true,
          isOrganic: _bool(_first(row, const ['isOrganic'])),
          imageUrl: imageUrl,
          sellerStoreId: sellerStoreId.isEmpty ? null : sellerStoreId,
          storeName: storeName.isEmpty ? null : storeName,
          stockQuantity: stockQty == null ? null : _num(stockQty),
        );
      }

      items.add(
        MarketplaceServerCartItem(
          productId: productId,
          quantity: qty,
          productSnapshot: snapshot,
        ),
      );
    }

    return items;
  }

  Future<void> setCartItemQuantity({
    required String productId,
    required int quantity,
  }) async {
    await _dio.put('/cart/items/$productId', data: {'quantity': quantity});
  }

  Future<void> clearCart() async {
    try {
      await _dio.delete('/cart');
    } catch (_) {}
  }

  Future<String> placeOrderFromCart({
    required int fulfillmentType,
    String paymentMethod = 'CashOnDelivery',
    String? deliveryStreet,
    String? deliveryCity,
    String? deliveryDistrict,
    String? contactPhone,
    double? deliveryLat,
    double? deliveryLng,
  }) async {
    final response = await _dio.post(
      '/orders',
      data: {
        'fulfillmentType': fulfillmentType,
        'paymentMethod': paymentMethod,
        'deliveryStreet': deliveryStreet,
        'deliveryCity': deliveryCity,
        'deliveryDistrict': deliveryDistrict,
        'contactPhone': contactPhone,
        'deliveryLat': deliveryLat,
        'deliveryLng': deliveryLng,
      },
    );
    if (response.data is Map) {
      final map = Map<String, dynamic>.from(response.data as Map);
      final id = (map['id'] ?? map['orderId'] ?? '').toString();
      if (id.isNotEmpty) return id;
    }
    return '';
  }

  Future<double> previewDeliveryFee({
    required double deliveryLat,
    required double deliveryLng,
  }) async {
    final response = await _dio.get(
      '/orders/delivery-fee-preview',
      queryParameters: {'deliveryLat': deliveryLat, 'deliveryLng': deliveryLng},
    );
    if (response.data is Map) {
      final value = (response.data as Map)['deliveryFee'];
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0;
    }
    throw Exception('Invalid delivery fee response.');
  }

  Future<List<MarketplaceOrder>> getMyOrders() async {
    final response = await _dio.get('/orders/my');
    final rows = _extractList(response.data);
    return rows.map(MarketplaceOrder.fromJson).toList();
  }

  Future<void> cancelOrder(String orderId) async {
    await _dio.put('/orders/$orderId/cancel');
  }

  Future<void> switchOrderToPickup(String orderId) async {
    await _dio.put('/orders/$orderId/switch-to-pickup');
  }

  Future<void> retryDriverSearch(String orderId) async {
    await _dio.put('/orders/$orderId/retry-driver-search');
  }

  Future<void> confirmDeliveryReceived(String orderId) async {
    await _dio.put('/orders/$orderId/confirm-received');
  }

  Future<void> completeOrder(String orderId) async {
    await _dio.put('/orders/$orderId/complete');
  }

  Future<List<MarketplaceProductReview>> getProductReviews(
    String produceId,
  ) async {
    final response = await _dio.get('/produce/$produceId/reviews');
    final rows = _extractList(response.data);
    return rows.map(MarketplaceProductReview.fromJson).toList();
  }

  Future<void> submitProductReview({
    required String produceId,
    required int rating,
    required String comment,
  }) async {
    await _dio.post(
      '/produce/$produceId/reviews',
      data: {
        'rating': rating.clamp(1, 5),
        'comment': comment.trim(),
      },
    );
  }

  Future<List<MarketplaceShopBanner>> getShopBanners() async {
    final response = await _dio.get('/marketplace/shop-banners');
    final rows = _extractList(response.data);
    final baseUri = Uri.parse(DioClient.apiBaseUrl);
    return rows
        .map(
          (row) => MarketplaceShopBanner(
            id: (_first(row, const ['id']) ?? '').toString(),
            title: (_first(row, const ['title']) ?? '').toString().trim(),
            subtitle: (_first(row, const ['subtitle']) ?? '').toString().trim(),
            imageUrl: _resolveImageUrl(
              (_first(row, const ['imageUrl']) ?? '').toString(),
              baseUri,
            ),
            sortOrder: _int(_first(row, const ['sortOrder'])),
            createdAt: DateTime.tryParse(
              (_first(row, const ['createdAt']) ?? '').toString(),
            ),
          ),
        )
        .where(
          (b) => b.imageUrl.trim().isNotEmpty || b.title.trim().isNotEmpty,
        )
        .toList()
      ..sort((a, b) {
        final byOrder = a.sortOrder.compareTo(b.sortOrder);
        if (byOrder != 0) return byOrder;
        final aTime = a.createdAt?.millisecondsSinceEpoch ?? 0;
        final bTime = b.createdAt?.millisecondsSinceEpoch ?? 0;
        return bTime.compareTo(aTime);
      });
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
      final nested =
          map['data'] ??
          map['items'] ??
          map['results'] ??
          map['produces'] ??
          map['products'] ??
          map['reviews'];
      if (nested is List) {
        return nested
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList();
      }
    }
    return const [];
  }

  int _computeFallbackDiscountPercent(DateTime? expiryDate) {
    if (expiryDate == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final localExpiry = expiryDate.toLocal();
    final expiryDay = DateTime(
      localExpiry.year,
      localExpiry.month,
      localExpiry.day,
    );
    final daysLeft = expiryDay.difference(today).inDays;
    if (daysLeft == 1) return 50;
    if (daysLeft == 2) return 20;
    return 0;
  }

  MarketplaceProduct _toProduct(Map<String, dynamic> row) {
    final id = (_first(row, const ['id']) ?? '').toString();
    final title = (_first(row, const ['title']) ?? 'Unnamed Produce')
        .toString();
    final sellerStoreId = (_first(row, const ['sellerStoreId']) ?? '')
        .toString()
        .trim();
    final storeName =
        (_first(row, const ['sellerStoreName', 'storeName']) ?? '')
            .toString()
            .trim();
    final description = (_first(row, const ['description']) ?? '').toString();
    final category = _categoryLabel(_first(row, const ['category']));
    final price = _num(_first(row, const ['price']));
    final unit = _unitLabel(_first(row, const ['unit']));
    final stockQty = _num(_first(row, const ['stockQuantity']));
    final expiryDate = _date(_first(row, const ['expiryDate']));
    final harvestDate = _date(_first(row, const ['harvestDate']));
    final visibility = _first(row, const ['visibilityStatus']);
    final isOrganic = _bool(_first(row, const ['isOrganic']));
    final rawImageUrl = (_first(row, const ['mainImageUrl']) ?? '').toString();
    final imageUrl = BackendImageUploadService.resolveMediaUrl(rawImageUrl);
    final gallery = _stringList(
      _first(row, const ['galleryImageUrls', 'gallery']),
    ).map(BackendImageUploadService.resolveMediaUrl).where((e) => e.isNotEmpty).toList();
    final rating = _num(_first(row, const ['averageRating']));
    final reviews = _int(_first(row, const ['reviewCount']));

    final rawDiscount = _first(row, const ['discountPercent']);
    final discountPercent = rawDiscount != null
        ? _int(rawDiscount)
        : _computeFallbackDiscountPercent(expiryDate);

    final rawEffectivePrice = _first(row, const ['effectivePrice']);
    final effectivePrice = rawEffectivePrice != null && _num(rawEffectivePrice) > 0
        ? _num(rawEffectivePrice)
        : (discountPercent > 0
              ? double.parse(
                  (price * (1 - (discountPercent / 100.0))).toStringAsFixed(2),
                )
              : price);

    final isOwnedByCurrentUser = _bool(
      _first(row, const ['isOwnedByCurrentUser']),
    );

    final inStock = stockQty > 0 && _isPublished(visibility);

    return MarketplaceProduct(
      id: id.isEmpty ? 'unknown-${title.hashCode}' : id,
      title: title,
      category: category,
      price: price,
      effectivePrice: effectivePrice,
      discountPercent: discountPercent,
      unit: unit,
      rating: rating,
      reviews: reviews,
      location: 'Sri Lanka',
      inStock: inStock,
      isOrganic: isOrganic,
      imageUrl: imageUrl,
      sellerStoreId: sellerStoreId.isEmpty ? null : sellerStoreId,
      storeName: storeName.isEmpty ? null : storeName,
      isOwnedByCurrentUser: isOwnedByCurrentUser,
      description: description.trim().isEmpty ? null : description.trim(),
      stockQuantity: stockQty,
      expiryDate: expiryDate,
      harvestDate: harvestDate,
      galleryImageUrls: gallery,
    );
  }

  MarketplaceProduct _toNearbyProduct(Map<String, dynamic> row) {
    final base = _toProduct(row);

    final storeName =
        (_first(row, const ['sellerStoreName', 'storeName']) ?? '').toString();
    final sellerStoreId = (_first(row, const ['sellerStoreId']) ?? '')
        .toString()
        .trim();
    final city = (_first(row, const ['sellerCity', 'city']) ?? '').toString();
    final district = (_first(row, const ['sellerDistrict', 'district']) ?? '')
        .toString();

    final rawDistance = _first(row, const ['distanceKm', 'distance']);
    final rawLat = _first(row, const ['storeLatitude', 'latitude', 'lat']);
    final rawLng = _first(row, const ['storeLongitude', 'longitude', 'lng']);

    final distanceKm = rawDistance == null ? null : _num(rawDistance);
    final lat = rawLat == null ? null : _num(rawLat);
    final lng = rawLng == null ? null : _num(rawLng);

    final labelBase = city.trim().isNotEmpty
        ? city.trim()
        : (district.trim().isNotEmpty ? district.trim() : base.location);

    final locationLabel = distanceKm == null
        ? labelBase
        : '$labelBase • ${distanceKm.toStringAsFixed(1)} km';

    return MarketplaceProduct(
      id: base.id,
      title: base.title,
      category: base.category,
      price: base.price,
      effectivePrice: base.effectivePrice,
      discountPercent: base.discountPercent,
      unit: base.unit,
      rating: base.rating,
      reviews: base.reviews,
      location: locationLabel,
      inStock: base.inStock,
      isOrganic: base.isOrganic,
      imageUrl: base.imageUrl,
      sellerStoreId: sellerStoreId.isEmpty ? base.sellerStoreId : sellerStoreId,
      isOwnedByCurrentUser: base.isOwnedByCurrentUser,
      description: base.description,
      stockQuantity: base.stockQuantity,
      expiryDate: base.expiryDate,
      harvestDate: base.harvestDate,
      galleryImageUrls: base.galleryImageUrls,
      distanceKm: distanceKm,
      latitude: lat,
      longitude: lng,
      storeName: storeName.trim().isEmpty ? base.storeName : storeName.trim(),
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

  DateTime? _date(dynamic value) {
    if (value == null) return null;
    if (value is DateTime) return value;
    if (value is String) return DateTime.tryParse(value);
    return null;
  }

  List<String> _stringList(dynamic value) {
    if (value is List) {
      return value
          .map((e) => e?.toString() ?? '')
          .where((e) => e.trim().isNotEmpty)
          .toList();
    }
    return const [];
  }

  int _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
  }

  String _resolveImageUrl(String raw, Uri baseUri) {
    final value = raw.trim();
    if (value.isEmpty) return '';
    return BackendImageUploadService.resolveMediaUrl(value);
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
