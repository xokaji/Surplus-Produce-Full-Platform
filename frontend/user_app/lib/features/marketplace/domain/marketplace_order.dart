enum MarketplaceOrderStatus {
  pending('Pending'),
  accepted('Accepted'),
  rejected('Rejected'),
  completed('Completed'),
  dispatched('Dispatched'),
  delivered('Delivered'),
  readyForPickup('Ready for pickup'),
  pickedUp('Picked up');

  const MarketplaceOrderStatus(this.label);
  final String label;
}

enum MarketplaceOrderFulfillmentType {
  delivery('Delivery'),
  pickup('Pickup');

  const MarketplaceOrderFulfillmentType(this.label);
  final String label;
}

class MarketplaceOrder {
  const MarketplaceOrder({
    required this.id,
    required this.sellerStoreName,
    required this.createdAt,
    required this.totalAmount,
    required this.status,
    required this.fulfillmentType,
    required this.itemCount,
  });

  final String id;
  final String sellerStoreName;
  final DateTime createdAt;
  final double totalAmount;
  final MarketplaceOrderStatus status;
  final MarketplaceOrderFulfillmentType fulfillmentType;
  final int itemCount;

  factory MarketplaceOrder.fromJson(Map<String, dynamic> json) {
    final id = (json['id'] ?? '').toString();
    final storeName = (json['sellerStoreName'] ?? '').toString();
    final createdAt = DateTime.tryParse((json['createdAt'] ?? '').toString()) ??
        DateTime.now();
    final totalAmount = _num(json['totalAmount']);
    final statusIndex = _int(json['status']);
    final fulfillmentIndex = _int(json['fulfillmentType']);

    final items = json['items'];
    int itemCount = 0;
    if (items is List) {
      for (final it in items) {
        if (it is Map) itemCount += _int(it['quantity']);
      }
    }

    final status = (statusIndex >= 0 &&
            statusIndex < MarketplaceOrderStatus.values.length)
        ? MarketplaceOrderStatus.values[statusIndex]
        : MarketplaceOrderStatus.pending;

    final fulfillment = (fulfillmentIndex >= 0 &&
            fulfillmentIndex < MarketplaceOrderFulfillmentType.values.length)
        ? MarketplaceOrderFulfillmentType.values[fulfillmentIndex]
        : MarketplaceOrderFulfillmentType.pickup;

    return MarketplaceOrder(
      id: id,
      sellerStoreName: storeName.isEmpty ? 'Store' : storeName,
      createdAt: createdAt,
      totalAmount: totalAmount,
      status: status,
      fulfillmentType: fulfillment,
      itemCount: itemCount,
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
}
