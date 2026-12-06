import 'dart:developer' as dev;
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

  Future<List<SellerProduceCatalogItem>> getProduceCatalog() async {
    final response = await _dio.get('/produce/catalog');
    final rows = _extractList(response.data);
    return rows
        .map((row) {
          final name = (row['name'] ?? '').toString().trim();
          final categoryRaw = (row['category'] ?? '').toString().trim();
          final categoryLabel = _normalizeCategoryLabel(categoryRaw);
          final subTypesRaw = row['suggestedSubTypes'];
          final subTypes = subTypesRaw is List
              ? subTypesRaw
                    .map((e) => e.toString().trim())
                    .where((e) => e.isNotEmpty)
                    .toList()
              : <String>[];
          return SellerProduceCatalogItem(
            name: name,
            categoryLabel: categoryLabel,
            subTypes: subTypes,
          );
        })
        .where((item) => item.name.isNotEmpty)
        .toList();
  }

  Future<void> createProduct(Map<String, dynamic> payload) async {
    dev.log('[CREATE_PRODUCT] payload: $payload', name: 'SellerRepo');
    try {
      final response = await _dio.post('/produce', data: payload);
      dev.log(
        '[CREATE_PRODUCT] success: ${response.statusCode}',
        name: 'SellerRepo',
      );
    } on DioException catch (e) {
      dev.log(
        '[CREATE_PRODUCT] FAILED\n'
        '  Status : ${e.response?.statusCode}\n'
        '  Body   : ${e.response?.data}\n'
        '  Message: ${e.message}',
        name: 'SellerRepo',
        error: e,
      );
      rethrow;
    }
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

  Future<SellerOrder> rejectOrder(String orderId, {String? reason}) async {
    final trimmed = reason?.trim() ?? '';
    final response = await _dio.put(
      '/orders/$orderId/reject',
      data: trimmed.isNotEmpty
          ? {'reason': trimmed}
          : <String, dynamic>{},
    );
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

  Future<List<SellerMlSuggestion>> buildMlSuggestions(
    List<SellerProduct> products,
  ) async {
    if (products.isEmpty) return const [];

    final now = DateTime.now();
    final candidates = [...products]
      ..sort((a, b) {
        final aExpiry = a.expiryDate ?? now.add(const Duration(days: 365));
        final bExpiry = b.expiryDate ?? now.add(const Duration(days: 365));
        final expiryCmp = aExpiry.compareTo(bExpiry);
        if (expiryCmp != 0) return expiryCmp;
        return b.stock.compareTo(a.stock);
      });

    final selected = candidates.take(6).toList();
    final suggestions = <SellerMlSuggestion>[];
    var successfulMlResponses = 0;

    for (final product in selected) {
      final spoilageSuggestion = await _trySpoilageSuggestion(product, now);
      if (spoilageSuggestion != null &&
          spoilageSuggestion.title != '__ML_CALL_FAILED__') {
        suggestions.add(spoilageSuggestion);
      }
      if (spoilageSuggestion != null &&
          spoilageSuggestion.title != '__ML_CALL_FAILED__') {
        successfulMlResponses += 1;
      }

      final surplusSuggestion = await _trySurplusSuggestion(product, now);
      if (surplusSuggestion != null &&
          surplusSuggestion.title != '__ML_CALL_FAILED__') {
        suggestions.add(surplusSuggestion);
      }
      if (surplusSuggestion != null &&
          surplusSuggestion.title != '__ML_CALL_FAILED__') {
        successfulMlResponses += 1;
      }
    }

    if (successfulMlResponses == 0) {
      throw Exception('ML service is unreachable from mobile app/backend.');
    }

    if (suggestions.isEmpty && selected.isNotEmpty) {
      final product = selected.first;
      suggestions.add(
        SellerMlSuggestion(
          productId: product.id,
          productName: product.name,
          priority: 5,
          kind: SellerMlSuggestionKind.info,
          title: 'Monitoring Update',
          message: 'No urgent risks detected.',
          action: 'Keep stock and expiry updated.',
          productImageUrl: product.imageUrl,
          includeProductName: false,
        ),
      );
    }

    suggestions.sort((a, b) => a.priority.compareTo(b.priority));
    return suggestions.take(8).toList();
  }

  Future<List<SellerDemandSuggestion>> buildDemandSuggestions(
    List<SellerProduct> products,
  ) async {
    if (products.isEmpty) return const [];

    final selected = [...products]..sort((a, b) => a.stock.compareTo(b.stock));
    final suggestions = <SellerDemandSuggestion>[];

    for (final product in selected.take(6)) {
      final suggestion = await predictDemandForDraft(
        productId: product.id,
        productName: product.name,
        category: product.category,
        price: product.price,
        stock: product.stock.toDouble(),
        imageUrl: product.imageUrl,
      );
      if (suggestion != null) suggestions.add(suggestion);
    }

    return suggestions;
  }

  Future<SellerDemandSuggestion?> predictDemandForDraft({
    required String productId,
    required String productName,
    required String category,
    required double price,
    required double stock,
    String? imageUrl,
  }) async {
    try {
      final now = DateTime.now();
      final weekOfYear =
          ((now.difference(DateTime(now.year, 1, 1)).inDays) / 7).floor() + 1;
      final safePrice = price <= 0 ? 1.0 : price;
      final payload = {
        'meal_id': _stablePositiveInt(productName, modulo: 2500, offset: 1),
        'center_id': _stablePositiveInt(category, modulo: 180, offset: 1),
        'week': weekOfYear.clamp(1, 52),
        'checkout_price': safePrice,
        'base_price': (safePrice * 1.10),
        'emailer_for_promotion': 0,
        'homepage_featured': 0,
      };

      final response = await _dio.post('/ml/demand/predict', data: payload);
      final map = _extractMap(response.data);
      final outlook = (map['demand_class'] ?? '').toString();
      if (outlook.isEmpty) return null;

      final action = _toDemandAction(outlook: outlook, stock: stock);
      final priceBand = _toPriceBand(price: safePrice, outlook: outlook);
      final stockTarget = _toStockTarget(outlook: outlook, stock: stock);
      final listingTiming = _toListingTiming(outlook: outlook);

      return SellerDemandSuggestion(
        productId: productId,
        productName: productName,
        demandOutlook: outlook,
        action: action,
        priceBand: priceBand,
        stockTarget: stockTarget,
        listingTiming: listingTiming,
        productImageUrl: imageUrl,
      );
    } catch (_) {
      return null;
    }
  }

  Future<SellerPriceRecommendation?> predictPriceForDraft({
    required String productName,
    String? category,
    double? currentPrice,
    double? stockQuantity,
    int? daysToExpiry,
  }) async {
    try {
      final payload = <String, dynamic>{
        'item_name': productName,
        if (currentPrice != null && currentPrice > 0) 'prev_price': currentPrice,
        if (stockQuantity != null && stockQuantity > 0) 'stock_quantity': stockQuantity,
        if (daysToExpiry != null && daysToExpiry >= 0) 'days_to_expiry': daysToExpiry,
        'month': DateTime.now().month,
        'day_of_week': DateTime.now().weekday - 1,
      };

      final response = await _dio.post('/ml/price/predict', data: payload);
      final map = _extractMap(response.data);
      if (map.isEmpty) return null;

      final range = _extractMap(map['recommended_price_range']);
      final bench = _extractMap(map['reference_benchmark']);

      return SellerPriceRecommendation(
        item: (map['item'] ?? productName).toString(),
        category: (map['category'] ?? category ?? '').toString(),
        unit: (map['unit'] ?? 'LKR per kg').toString(),
        predictedPriceLkr:
            (map['predicted_price_lkr'] as num?)?.toDouble() ?? 0.0,
        baseBenchmarkPriceLkr:
            (map['base_benchmark_price_lkr'] as num?)?.toDouble(),
        estimatedLotRevenueLkr:
            (map['estimated_lot_revenue_lkr'] as num?)?.toDouble(),
        stockQuantity:
            (map['stock_quantity'] as num?)?.toDouble() ?? stockQuantity,
        daysToExpiry:
            (map['days_to_expiry'] as num?)?.toInt() ?? daysToExpiry,
        minPriceLkr: (range['min_lkr'] as num?)?.toDouble() ?? 0.0,
        maxPriceLkr: (range['max_lkr'] as num?)?.toDouble() ?? 0.0,
        latestObservedPriceLkr:
            (bench['latest_observed_price_lkr'] as num?)?.toDouble() ?? 0.0,
        rollingAvg7dLkr:
            (bench['rolling_avg_7d_lkr'] as num?)?.toDouble() ?? 0.0,
        rollingAvg30dLkr:
            (bench['rolling_avg_30d_lkr'] as num?)?.toDouble() ?? 0.0,
        priceTrendPct: (bench['price_trend_pct'] as num?)?.toDouble() ?? 0.0,
        lastReportedDate: (bench['last_reported_date'] ?? '').toString(),
        season: (map['season'] ?? '').toString(),
        modelName: (map['model_name'] ?? '').toString(),
      );
    } catch (_) {
      return null;
    }
  }

  SellerDashboardStats computeStats({
    required List<SellerProduct> products,
    required List<SellerOrder> orders,
  }) {
    final completedRevenue = orders
        .where((o) => o.status == SellerOrderStatus.completed)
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

  Future<SellerMlSuggestion?> _trySpoilageSuggestion(
    SellerProduct product,
    DateTime now,
  ) async {
    try {
      final expiry = product.expiryDate;
      final daysToExpiry = expiry == null
          ? 3
          : DateTime(
              expiry.year,
              expiry.month,
              expiry.day,
            ).difference(DateTime(now.year, now.month, now.day)).inDays;

      final daysSinceHarvest = _computeDaysSinceHarvest(
        product,
        now,
        daysToExpiry,
      );
      final harvestMonth = _extractHarvestMonth(product, now);

      final payload = {
        'product_name': _normalizeProductName(product),
        'days_since_harvest': daysSinceHarvest,
        'storage_temp_c': 28.0,
        'humidity_pct': 84.0,
        'co2_ppm': 800.0,
        'light_lux': 220.0,
        'packaging_type': 'crate',
        'transport_type': 'three_wheeler',
        'transport_hours': 2.0,
        'physical_damage': 0.2,
        'initial_quality': 4,
        'harvest_month': harvestMonth,
      };

      final response = await _dio.post('/ml/spoilage/predict', data: payload);
      final map = _extractMap(response.data);
      final spoilageRisk = (map['spoilage_risk'] ?? '').toString();
      if (spoilageRisk.isEmpty) return null;

      final probabilities = Map<String, dynamic>.from(
        (map['probabilities'] is Map) ? map['probabilities'] as Map : const {},
      );
      final confidence = _num(probabilities[spoilageRisk]) * 100;
      final risk = spoilageRisk.toLowerCase();
      final priority = risk == 'high'
          ? 1
          : risk == 'medium'
          ? 2
          : 4;

      return SellerMlSuggestion(
        productId: product.id,
        productName: product.name,
        priority: priority,
        kind: SellerMlSuggestionKind.spoilage,
        title: spoilageRisk,
        message: '${confidence.toStringAsFixed(0)}% confidence',
        action: risk == 'high'
            ? 'Discount now'
            : risk == 'medium'
            ? 'Feature today'
            : 'Keep normal pricing',
        productImageUrl: product.imageUrl,
      );
    } catch (_) {
      return const SellerMlSuggestion(
        productId: '',
        productName: '',
        priority: 99,
        kind: SellerMlSuggestionKind.info,
        title: '__ML_CALL_FAILED__',
        message: '',
        action: '',
      );
    }
  }

  Future<SellerMlSuggestion?> _trySurplusSuggestion(
    SellerProduct product,
    DateTime now,
  ) async {
    try {
      final expiry = product.expiryDate;
      final daysToExpiry = expiry == null
          ? 4
          : DateTime(
              expiry.year,
              expiry.month,
              expiry.day,
            ).difference(DateTime(now.year, now.month, now.day)).inDays;
      final nearExpiry = daysToExpiry <= 2;

      final payload = {
        'order_quantity': product.stock < 0 ? 0 : product.stock,
        'product_price': product.price,
        'profit_per_order': (product.price * 0.15),
        'discount_rate': nearExpiry ? 0.2 : 0.05,
        'shipping_days': 2,
        'category': product.category,
        'region': _extractRegion(product),
        'delivery_status': 'Advance shipping',
      };

      final response = await _dio.post('/ml/surplus/detect', data: payload);
      final map = _extractMap(response.data);
      final detected = map['surplus_detected'] == true;
      if (!detected) {
        return null;
      }

      final probability = _num(map['surplus_probability']) * 100;
      return SellerMlSuggestion(
        productId: product.id,
        productName: product.name,
        priority: 3,
        kind: SellerMlSuggestionKind.surplus,
        title: 'Possible Surplus',
        message: '${probability.toStringAsFixed(0)}% probability',
        action: 'Bundle or flash sale',
        productImageUrl: product.imageUrl,
      );
    } catch (_) {
      return const SellerMlSuggestion(
        productId: '',
        productName: '',
        priority: 99,
        kind: SellerMlSuggestionKind.info,
        title: '__ML_CALL_FAILED__',
        message: '',
        action: '',
      );
    }
  }

  int _computeDaysSinceHarvest(
    SellerProduct product,
    DateTime now,
    int daysToExpiry,
  ) {
    final rawHarvest = _first(product.raw, const ['harvestDate']);
    if (rawHarvest is String) {
      final parsed = DateTime.tryParse(rawHarvest);
      if (parsed != null) {
        final delta = now.difference(parsed).inDays;
        return delta < 0 ? 0 : delta;
      }
    }

    final safeDaysToExpiry = daysToExpiry < 0 ? 0 : daysToExpiry;
    final estimate = (7 - safeDaysToExpiry).clamp(0, 14);
    return estimate.toInt();
  }

  int _extractHarvestMonth(SellerProduct product, DateTime now) {
    final rawHarvest = _first(product.raw, const ['harvestDate']);
    if (rawHarvest is String) {
      final parsed = DateTime.tryParse(rawHarvest);
      if (parsed != null) return parsed.month;
    }
    return now.month;
  }

  String _extractRegion(SellerProduct product) {
    final rawDistrict = _first(product.raw, const [
      'district',
      'deliveryDistrict',
    ]);
    if (rawDistrict is String && rawDistrict.trim().isNotEmpty) {
      return rawDistrict.trim();
    }
    return 'South Asia';
  }

  String _normalizeProductName(SellerProduct product) {
    final supported = <String>[
      'Tomato',
      'Banana',
      'Mango',
      'Carrot',
      'Potato',
      'Onion',
      'Cabbage',
      'Beans',
      'Cucumber',
      'Pumpkin',
      'Orange',
      'Papaya',
      'Pineapple',
    ];

    final title = product.name.trim().toLowerCase();
    for (final item in supported) {
      final key = item.toLowerCase();
      if (title.contains(key)) return item;
    }

    final subType = (_first(product.raw, const ['subType']) ?? '')
        .toString()
        .toLowerCase();
    if (subType.contains('root')) return 'Carrot';
    if (subType.contains('leaf')) return 'Cabbage';

    return product.category.toLowerCase() == 'fruits' ? 'Banana' : 'Tomato';
  }

  String _normalizeCategoryLabel(String value) {
    final v = value.trim().toLowerCase();
    if (v == 'fruits' || v == 'fruit' || v == '1') return 'Fruits';
    return 'Vegetables';
  }

  int _stablePositiveInt(String input, {required int modulo, int offset = 0}) {
    var hash = 0;
    for (final code in input.codeUnits) {
      hash = (hash * 31 + code) & 0x7fffffff;
    }
    return (hash % modulo) + offset;
  }

  String _toDemandAction({required String outlook, required double stock}) {
    final level = outlook.toLowerCase();
    if (level == 'high' && stock <= 5) return 'Restock now';
    if (level == 'low' && stock >= 12) return 'Bundle/discount';
    return 'Keep normal pricing';
  }

  String _toPriceBand({required double price, required String outlook}) {
    final level = outlook.toLowerCase();
    final min = level == 'low' ? price * 0.90 : price * 0.95;
    final max = level == 'high' ? price * 1.08 : price * 1.03;
    return 'LKR ${min.toStringAsFixed(0)} - ${max.toStringAsFixed(0)}';
  }

  String _toStockTarget({required String outlook, required double stock}) {
    final level = outlook.toLowerCase();
    if (level == 'high') return '${(stock + 8).round()} units target';
    if (level == 'low') {
      return '${(stock * 0.7).round().clamp(1, 9999)} units target';
    }
    return '${stock.round()} units target';
  }

  String _toListingTiming({required String outlook}) {
    final level = outlook.toLowerCase();
    if (level == 'high') return 'Prioritize today';
    if (level == 'low') return 'Evening promo slot';
    return 'Normal daily slot';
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
          map['data'] ?? map['items'] ?? map['results'] ?? map['produces'];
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
    final deliveryStatus = _parseDeliveryStatus(
      _first(row, const ['deliveryStatus']),
    );

    final fulfillment = _parseFulfillmentType(
      _first(row, const ['fulfillmentType']),
    );

    final items = _first(row, const ['items']);
    int itemCount = 0;
    final parsedItems = <SellerOrderItem>[];
    if (items is List) {
      for (final it in items) {
        if (it is Map) {
          final quantity = _int(it['quantity']);
          itemCount += quantity;
          final title = (it['title'] ?? it['name'] ?? 'Item').toString().trim();
          parsedItems.add(
            SellerOrderItem(
              title: title.isEmpty ? 'Item' : title,
              quantity: quantity,
            ),
          );
        }
      }
    }

    return SellerOrder(
      id: id,
      buyerName: buyerName,
      itemCount: itemCount,
      items: parsedItems,
      totalAmount: totalAmount,
      createdAt: createdAt,
      status: status,
      fulfillmentType: fulfillment,
      deliveryStatus: deliveryStatus,
      buyerPhone:
          (_first(row, const ['buyerPhone']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['buyerPhone']) ?? '').toString(),
      buyerAddressLine1:
          (_first(row, const ['buyerAddressLine1']) ?? '')
              .toString()
              .trim()
              .isEmpty
          ? null
          : (_first(row, const ['buyerAddressLine1']) ?? '').toString(),
      buyerCity:
          (_first(row, const ['buyerCity']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['buyerCity']) ?? '').toString(),
      buyerCountry:
          (_first(row, const ['buyerCountry']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['buyerCountry']) ?? '').toString(),
      buyerPostalCode:
          (_first(row, const ['buyerPostalCode']) ?? '')
              .toString()
              .trim()
              .isEmpty
          ? null
          : (_first(row, const ['buyerPostalCode']) ?? '').toString(),
      contactPhone:
          (_first(row, const ['contactPhone']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['contactPhone']) ?? '').toString(),
      deliveryStreet:
          (_first(row, const ['deliveryStreet']) ?? '')
              .toString()
              .trim()
              .isEmpty
          ? null
          : (_first(row, const ['deliveryStreet']) ?? '').toString(),
      deliveryCity:
          (_first(row, const ['deliveryCity']) ?? '').toString().trim().isEmpty
          ? null
          : (_first(row, const ['deliveryCity']) ?? '').toString(),
      deliveryDistrict:
          (_first(row, const ['deliveryDistrict']) ?? '')
              .toString()
              .trim()
              .isEmpty
          ? null
          : (_first(row, const ['deliveryDistrict']) ?? '').toString(),
      rejectionReason:
          (_first(row, const ['rejectionReason', 'RejectionReason']) ?? '')
              .toString()
              .trim()
              .isEmpty
          ? null
          : (_first(row, const ['rejectionReason', 'RejectionReason']) ?? '')
              .toString(),
      paymentMethod:
          (_first(row, const ['paymentMethod', 'PaymentMethod']) ??
                  'CashOnDelivery')
              .toString(),
      paymentStatus:
          (_first(row, const ['paymentStatus', 'PaymentStatus']) ??
                  'NotRequired')
              .toString(),
      produceSubtotal: _num(
        _first(row, const ['produceSubtotal', 'ProduceSubtotal']),
      ),
      deliveryFee: _num(_first(row, const ['deliveryFee', 'DeliveryFee'])),
      isPrepaidOnline:
          _first(row, const ['isPrepaidOnline', 'IsPrepaidOnline']) == true,
      isSettled: _first(row, const ['isSettled', 'IsSettled']) == true,
    );
  }

  Map<String, dynamic> _buildUpdatePayload(SellerProduct product) {
    final payload = Map<String, dynamic>.from(product.raw);

    // Backend expects UpdateProduceRequest (PascalCase fields, but JSON is case-insensitive).
    payload['title'] = product.name;
    payload['description'] = product.description;
    payload['price'] = product.price;
    payload['stockQuantity'] = product.stock.toDouble();
    payload['mainImageUrl'] =
        (payload['mainImageUrl'] ?? product.imageUrl ?? '').toString();

    // Keep required fields from existing raw when present, while honoring updated expiryDate.
    payload['category'] = payload['category'] ?? 0;
    payload['unit'] = payload['unit'] ?? 0;
    if (product.expiryDate != null) {
      payload['expiryDate'] = product.expiryDate!.toUtc().toIso8601String();
    } else {
      payload['expiryDate'] =
          payload['expiryDate'] ??
          DateTime.now().add(const Duration(days: 1)).toUtc().toIso8601String();
    }
    payload['harvestDate'] = payload['harvestDate'];
    payload['subType'] = payload['subType'];
    payload['isOrganic'] = payload['isOrganic'] ?? false;
    payload['galleryImageUrls'] =
        payload['galleryImageUrls'] ?? const <String>[];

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
      final asInt = int.tryParse(raw.trim());
      if (asInt != null &&
          asInt >= 0 &&
          asInt < SellerOrderStatus.values.length) {
        return SellerOrderStatus.values[asInt];
      }
      final normalized = raw
          .trim()
          .toLowerCase()
          .replaceAll(RegExp(r'[\s_-]+'), '');
      if (normalized == 'canceled') return SellerOrderStatus.cancelled;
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

  SellerOrderFulfillmentType _parseFulfillmentType(dynamic raw) {
    if (raw is num) {
      final i = raw.toInt();
      if (i >= 0 && i < SellerOrderFulfillmentType.values.length) {
        return SellerOrderFulfillmentType.values[i];
      }
    }
    if (raw is String) {
      final normalized = raw.trim().toLowerCase();
      for (final s in SellerOrderFulfillmentType.values) {
        if (s.name.toLowerCase() == normalized) return s;
      }
    }
    return SellerOrderFulfillmentType.delivery;
  }
}
