class MarketplaceShopBanner {
  const MarketplaceShopBanner({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.imageUrl,
    required this.sortOrder,
    this.createdAt,
  });

  final String id;
  final String title;
  final String subtitle;
  final String imageUrl;
  final int sortOrder;
  final DateTime? createdAt;

  /// Returns `true` when Admin added this promotion within the last 72 hours.
  bool get isNew {
    final created = createdAt;
    if (created == null) return false;
    final diff = DateTime.now().toUtc().difference(created.toUtc());
    return diff.inMinutes >= -60 && diff.inHours <= 72;
  }
}
