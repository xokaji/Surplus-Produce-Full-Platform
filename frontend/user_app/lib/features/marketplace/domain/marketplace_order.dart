enum MarketplaceOrderStatus {
  pending('Pending'),
  accepted('Accepted'),
  rejected('Rejected'),
  completed('Completed'),
  dispatched('Dispatched'),
  delivered('Delivered'),
  readyForPickup('Ready for pickup'),
  pickedUp('Picked up'),
  pendingSellerConfirmation('Pending seller confirmation'),
  sellerConfirmed('Seller confirmed');

  const MarketplaceOrderStatus(this.label);
  final String label;

  static MarketplaceOrderStatus fromJson(dynamic value) {
    if (value is num) {
      final idx = value.toInt();
      if (idx >= 0 && idx < MarketplaceOrderStatus.values.length) {
        return MarketplaceOrderStatus.values[idx];
      }
    }
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      for (final status in MarketplaceOrderStatus.values) {
        if (status.name.toLowerCase() == normalized) return status;
      }
    }
    return MarketplaceOrderStatus.pending;
  }
}

enum MarketplaceOrderFulfillmentType {
  delivery('Delivery'),
  pickup('Pickup');

  const MarketplaceOrderFulfillmentType(this.label);
  final String label;

  static MarketplaceOrderFulfillmentType fromJson(dynamic value) {
    if (value is num) {
      final idx = value.toInt();
      if (idx >= 0 && idx < MarketplaceOrderFulfillmentType.values.length) {
        return MarketplaceOrderFulfillmentType.values[idx];
      }
    }
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      for (final item in MarketplaceOrderFulfillmentType.values) {
        if (item.name.toLowerCase() == normalized) return item;
      }
    }
    return MarketplaceOrderFulfillmentType.pickup;
  }
}

enum MarketplaceDeliveryStatus {
  none('None'),
  pendingAssignment('Pending assignment'),
  assigned('Assigned'),
  pickedUp('Picked up'),
  delivered('Delivered'),
  cancelled('Cancelled'),
  searchingDriver('Searching driver'),
  driverNotAvailable('Driver not available');

  const MarketplaceDeliveryStatus(this.label);
  final String label;

  static MarketplaceDeliveryStatus fromJson(dynamic value) {
    if (value is num) {
      final idx = value.toInt();
      if (idx >= 0 && idx < MarketplaceDeliveryStatus.values.length) {
        return MarketplaceDeliveryStatus.values[idx];
      }
    }
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      for (final item in MarketplaceDeliveryStatus.values) {
        if (item.name.toLowerCase() == normalized) return item;
      }
    }
    return MarketplaceDeliveryStatus.none;
  }
}

class MarketplaceOrder {
  const MarketplaceOrder({
    required this.id,
    required this.sellerStoreName,
    required this.createdAt,
    required this.totalAmount,
    required this.status,
    required this.fulfillmentType,
    required this.deliveryStatus,
    required this.itemCount,
    required this.items,
    this.sellerStoreRating,
    this.contactPhone,
    this.deliveryStreet,
    this.deliveryCity,
    this.deliveryDistrict,
  });

  final String id;
  final String sellerStoreName;
  final DateTime createdAt;
  final double totalAmount;
  final MarketplaceOrderStatus status;
  final MarketplaceOrderFulfillmentType fulfillmentType;
  final MarketplaceDeliveryStatus deliveryStatus;
  final int itemCount;
  final List<MarketplaceOrderItem> items;
  final double? sellerStoreRating;
  final String? contactPhone;
  final String? deliveryStreet;
  final String? deliveryCity;
  final String? deliveryDistrict;

  factory MarketplaceOrder.fromJson(Map<String, dynamic> json) {
    final id = _string(json['id']);
    final storeName = _string(json['sellerStoreName']);
    final createdAt =
        DateTime.tryParse(_string(json['createdAt'])) ?? DateTime.now();
    final totalAmount = _num(json['totalAmount']);

    final status = MarketplaceOrderStatus.fromJson(json['status']);
    final fulfillment = MarketplaceOrderFulfillmentType.fromJson(
      json['fulfillmentType'],
    );
    final deliveryStatus = MarketplaceDeliveryStatus.fromJson(
      json['deliveryStatus'],
    );

    final rawItems = json['items'];
    final parsedItems = <MarketplaceOrderItem>[];
    var itemCount = 0;
    if (rawItems is List) {
      for (final it in rawItems) {
        if (it is Map) {
          final map = Map<String, dynamic>.from(it);
          final item = MarketplaceOrderItem.fromJson(map);
          parsedItems.add(item);
          itemCount += item.quantity;
        }
      }
    }

    return MarketplaceOrder(
      id: id,
      sellerStoreName: storeName.isEmpty ? 'Store' : storeName,
      createdAt: createdAt,
      totalAmount: totalAmount,
      status: status,
      fulfillmentType: fulfillment,
      deliveryStatus: deliveryStatus,
      itemCount: itemCount,
      items: parsedItems,
      sellerStoreRating: _nullableNum(
        json['sellerStoreRating'] ??
            json['storeRating'] ??
            json['averageRating'],
      ),
      contactPhone: _nullableString(json['contactPhone']),
      deliveryStreet: _nullableString(json['deliveryStreet']),
      deliveryCity: _nullableString(json['deliveryCity']),
      deliveryDistrict: _nullableString(json['deliveryDistrict']),
    );
  }

  static double _num(dynamic value) {
    if (value is double) return value;
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value) ?? 0;
    return 0;
  }

  static String _string(dynamic value) {
    if (value == null) return '';
    return value.toString();
  }

  static String? _nullableString(dynamic value) {
    if (value == null) return null;
    final text = value.toString().trim();
    return text.isEmpty ? null : text;
  }

  static double? _nullableNum(dynamic value) {
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }
}

class MarketplaceOrderItem {
  const MarketplaceOrderItem({
    required this.produceId,
    required this.title,
    required this.quantity,
  });

  final String produceId;
  final String title;
  final int quantity;

  factory MarketplaceOrderItem.fromJson(Map<String, dynamic> json) {
    final rawId = json['produceId'] ?? json['productId'] ?? json['id'];
    final rawTitle = json['title'] ?? json['name'];
    final rawQty = json['quantity'];
    final id = rawId == null ? '' : rawId.toString();
    final title = (rawTitle == null ? 'Item' : rawTitle.toString()).trim();

    var qty = 0;
    if (rawQty is int) {
      qty = rawQty;
    } else if (rawQty is num) {
      qty = rawQty.toInt();
    } else if (rawQty is String) {
      qty = int.tryParse(rawQty) ?? 0;
    }

    return MarketplaceOrderItem(
      produceId: id,
      title: title.isEmpty ? 'Item' : title,
      quantity: qty < 0 ? 0 : qty,
    );
  }
}
