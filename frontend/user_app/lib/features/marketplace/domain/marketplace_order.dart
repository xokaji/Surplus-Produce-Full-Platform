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

    final items = json['items'];
    var itemCount = 0;
    if (items is List) {
      for (final it in items) {
        if (it is Map) {
          itemCount += _int(it['quantity']);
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
      contactPhone: _nullableString(json['contactPhone']),
      deliveryStreet: _nullableString(json['deliveryStreet']),
      deliveryCity: _nullableString(json['deliveryCity']),
      deliveryDistrict: _nullableString(json['deliveryDistrict']),
    );
  }

  static int _int(dynamic value) {
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value) ?? 0;
    return 0;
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
}
