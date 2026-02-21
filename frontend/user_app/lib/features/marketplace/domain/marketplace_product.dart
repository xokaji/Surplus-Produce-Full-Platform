class MarketplaceProduct {
  final String id;
  final String title;
  final String category;
  final double price;
  final String unit;
  final double rating;
  final int reviews;
  final String location;
  final bool inStock;
  final bool isOrganic;
  final String imageUrl;

  const MarketplaceProduct({
    required this.id,
    required this.title,
    required this.category,
    required this.price,
    required this.unit,
    required this.rating,
    required this.reviews,
    required this.location,
    required this.inStock,
    required this.isOrganic,
    required this.imageUrl,
  });
}
