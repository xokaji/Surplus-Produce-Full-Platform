class SellerProduct {
  const SellerProduct({
    required this.id,
    required this.name,
    required this.description,
    required this.price,
    required this.stock,
    required this.category,
    this.imageUrl,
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
      isActive: isActive ?? this.isActive,
      raw: raw ?? this.raw,
    );
  }
}

enum SellerOrderStatus {
  pending('Pending'),
  accepted('Accepted'),
  packed('Packed'),
  dispatched('Dispatched'),
  delivered('Delivered'),
  cancelled('Cancelled');

  const SellerOrderStatus(this.label);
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
  });

  final String id;
  final String buyerName;
  final int itemCount;
  final double totalAmount;
  final DateTime createdAt;
  final SellerOrderStatus status;

  SellerOrder copyWith({
    String? id,
    String? buyerName,
    int? itemCount,
    double? totalAmount,
    DateTime? createdAt,
    SellerOrderStatus? status,
  }) {
    return SellerOrder(
      id: id ?? this.id,
      buyerName: buyerName ?? this.buyerName,
      itemCount: itemCount ?? this.itemCount,
      totalAmount: totalAmount ?? this.totalAmount,
      createdAt: createdAt ?? this.createdAt,
      status: status ?? this.status,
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
