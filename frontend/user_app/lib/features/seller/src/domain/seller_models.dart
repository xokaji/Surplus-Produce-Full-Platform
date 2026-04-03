class SellerProduct {
  const SellerProduct({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.stock,
    required this.category,
    this.imageUrl,
    this.expiryDate,
    required this.isActive,
    this.raw = const {},
  });

  final String id;
  final String name;
  final String description;
  final double price;
  final int stock;
  final String category;
  final String? imageUrl;
  final DateTime? expiryDate;
  final bool isActive;
  final Map<String, dynamic> raw;

  SellerProduct copyWith({
    String? id,
    String? name,
    String? description,
    double? price,
    int? stock,
    String? category,
    String? imageUrl,
    DateTime? expiryDate,
    bool? isActive,
    Map<String, dynamic>? raw,
  }) {
    return SellerProduct(
      id: id ?? this.id,
      name: name ?? this.name,
      description: description ?? this.description,
      price: price ?? this.price,
      stock: stock ?? this.stock,
      category: category ?? this.category,
      imageUrl: imageUrl ?? this.imageUrl,
      expiryDate: expiryDate ?? this.expiryDate,
      isActive: isActive ?? this.isActive,
      raw: raw ?? this.raw,
    );
  }
}

enum SellerOrderStatus {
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

  const SellerOrderStatus(this.label);
  final String label;
}

enum SellerOrderFulfillmentType {
  delivery('Delivery'),
  pickup('Pickup');

  const SellerOrderFulfillmentType(this.label);
  final String label;
}

enum SellerDeliveryStatus {
  none('None'),
  pendingAssignment('Pending assignment'),
  assigned('Driver Assigned'),
  pickedUp('Picked Up by Driver'),
  delivered('Delivered'),
  cancelled('Cancelled'),
  searchingDriver('Searching Driver'),
  driverNotAvailable('Driver Not Available');

  const SellerDeliveryStatus(this.label);
  final String label;
}

class SellerOrder {
  const SellerOrder({
    required this.id,
    required this.buyerName,
    required this.itemCount,
    required this.totalAmount,
    required this.createdAt,
    required this.status,
    required this.fulfillmentType,
    required this.deliveryStatus,
    this.contactPhone,
    this.deliveryStreet,
    this.deliveryCity,
    this.deliveryDistrict,
  });

  final String id;
  final String buyerName;
  final int itemCount;
  final double totalAmount;
  final DateTime createdAt;
  final SellerOrderStatus status;
  final SellerOrderFulfillmentType fulfillmentType;
  final SellerDeliveryStatus deliveryStatus;
  final String? contactPhone;
  final String? deliveryStreet;
  final String? deliveryCity;
  final String? deliveryDistrict;

  SellerOrder copyWith({
    String? id,
    String? buyerName,
    int? itemCount,
    double? totalAmount,
    DateTime? createdAt,
    SellerOrderStatus? status,
    SellerOrderFulfillmentType? fulfillmentType,
    SellerDeliveryStatus? deliveryStatus,
    String? contactPhone,
    String? deliveryStreet,
    String? deliveryCity,
    String? deliveryDistrict,
  }) {
    return SellerOrder(
      id: id ?? this.id,
      buyerName: buyerName ?? this.buyerName,
      itemCount: itemCount ?? this.itemCount,
      totalAmount: totalAmount ?? this.totalAmount,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
      fulfillmentType: fulfillmentType ?? this.fulfillmentType,
      deliveryStatus: deliveryStatus ?? this.deliveryStatus,
      contactPhone: contactPhone ?? this.contactPhone,
      deliveryStreet: deliveryStreet ?? this.deliveryStreet,
      deliveryCity: deliveryCity ?? this.deliveryCity,
      deliveryDistrict: deliveryDistrict ?? this.deliveryDistrict,
    );
  }
}

class SellerDashboardStats {
  const SellerDashboardStats({
    required this.totalRevenue,
    required this.totalOrders,
    required this.activeProducts,
    required this.lowStockProducts,
    required this.storeStatusLabel,
  });

  final double totalRevenue;
  final int totalOrders;
  final int activeProducts;
  final int lowStockProducts;
  final String storeStatusLabel;
}

enum SellerMlSuggestionKind {
  spoilage,
  surplus,
  info,
}

class SellerMlSuggestion {
  const SellerMlSuggestion({
    required this.productId,
    required this.productName,
    required this.priority,
    this.kind,
    required this.title,
    required this.message,
    required this.action,
    this.productImageUrl,
    this.includeProductName = true,
  });

  final String productId;
  final String productName;
  final int priority;
  final SellerMlSuggestionKind? kind;
  final String title;
  final String message;
  final String action;
  final String? productImageUrl;
  final bool includeProductName;

  SellerMlSuggestionKind get kindSafe => kind ?? SellerMlSuggestionKind.info;
}

class SellerDemandSuggestion {
  const SellerDemandSuggestion({
    required this.productId,
    required this.productName,
    required this.demandOutlook,
    required this.action,
    required this.priceBand,
    required this.stockTarget,
    required this.listingTiming,
    this.productImageUrl,
  });

  final String productId;
  final String productName;
  final String demandOutlook;
  final String action;
  final String priceBand;
  final String stockTarget;
  final String listingTiming;
  final String? productImageUrl;
}

class SellerProduceCatalogItem {
  const SellerProduceCatalogItem({
    required this.name,
    required this.categoryLabel,
    required this.subTypes,
  });

  final String name;
  final String categoryLabel;
  final List<String> subTypes;
}
