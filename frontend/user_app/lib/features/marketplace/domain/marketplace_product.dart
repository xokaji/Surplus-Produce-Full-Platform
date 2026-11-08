class MarketplaceProduct {
  final String id;
  final String title;
  final String category;
  final double price;
  final double effectivePrice;
  final int discountPercent;
  final String unit;
  final double rating;
  final int reviews;
  final String location;
  final bool inStock;
  final bool isOrganic;
  final String imageUrl;
  final String? sellerStoreId;

  final bool isOwnedByCurrentUser;

  final String? description;
  final double? stockQuantity;
  final DateTime? expiryDate;
  final DateTime? harvestDate;
  final List<String> galleryImageUrls;

  final double? distanceKm;
  final double? latitude;
  final double? longitude;
  final String? storeName;

  const MarketplaceProduct({
    required this.id,
    required this.title,
    required this.category,
    required this.price,
    double? effectivePrice,
    this.discountPercent = 0,
    required this.unit,
    required this.rating,
    required this.reviews,
    required this.location,
    required this.inStock,
    required this.isOrganic,
    required this.imageUrl,
    this.sellerStoreId,
    this.isOwnedByCurrentUser = false,
    this.description,
    this.stockQuantity,
    this.expiryDate,
    this.harvestDate,
    this.galleryImageUrls = const [],
    this.distanceKm,
    this.latitude,
    this.longitude,
    this.storeName,
  }) : effectivePrice = effectivePrice ?? price;

  bool get hasDiscount => discountPercent > 0 && effectivePrice < price;

  double get unitSavings => hasDiscount ? (price - effectivePrice) : 0.0;
}
