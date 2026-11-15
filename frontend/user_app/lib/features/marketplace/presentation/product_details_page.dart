
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:smooth_page_indicator/smooth_page_indicator.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../application/marketplace_store.dart';
import '../data/marketplace_repository.dart';
import '../domain/marketplace_order.dart';
import '../domain/marketplace_product.dart';
import 'widgets/marketplace_bottom_nav.dart';
import 'widgets/store_conflict_dialog.dart';

class ProductDetailsPage extends StatefulWidget {
  const ProductDetailsPage({super.key, required this.productId, this.initial});

  final String productId;
  final MarketplaceProduct? initial;

  @override
  State<ProductDetailsPage> createState() => _ProductDetailsPageState();
}

class _ProductDetailsPageState extends State<ProductDetailsPage> {
  final _repository = MarketplaceRepository();
  final _galleryController = PageController();

  late Future<MarketplaceProduct> _future;
  late Future<List<MarketplaceProductReview>> _reviewsFuture;
  int _selectedQuantity = 1;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  void _loadData() {
    _future = _repository.getProductById(id: widget.productId);
    _future.then((p) {
      MarketplaceStore.instance.upsertProduct(p);
      final inCart = MarketplaceStore.instance.cartQuantity(p.id);
      if (inCart > 0 && mounted) {
        setState(() => _selectedQuantity = inCart);
      }
    }).catchError((_) {});
    _reviewsFuture = _repository
        .getProductReviews(widget.productId)
        .catchError((_) => const <MarketplaceProductReview>[]);
  }

  @override
  void dispose() {
    _galleryController.dispose();
    super.dispose();
  }

  void _setCartQuantity(String productId, int desiredQty) {
    MarketplaceStore.instance.setCartQuantity(productId, desiredQty);
    final err = MarketplaceStore.instance.consumeCartSyncError();
    if (err != null && err.isNotEmpty && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(err),
          backgroundColor: const Color(0xFFB91C1C),
        ),
      );
    }
  }

  Future<bool> _ensureStoreCompatibility(MarketplaceProduct product) async {
    final store = MarketplaceStore.instance;
    if (store.isDifferentStore(product)) {
      final confirmed = await showStoreConflictDialog(
        context,
        currentStoreName: store.currentCartStoreName ?? 'another store',
        newStoreName: product.storeName ?? 'this store',
      );
      if (!confirmed) return false;
      await store.clearCart(syncToBackend: true);
    }
    return true;
  }

  Future<void> _showDirectQuantityDialog(
    BuildContext context,
    MarketplaceProduct product,
    int stockMax,
  ) async {
    final controller = TextEditingController(text: '$_selectedQuantity');
    final confirmed = await showDialog<int>(
      context: context,
      builder: (dialogCtx) {
        var tempQty = _selectedQuantity;
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF6EE),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.shopping_bag_outlined,
                      color: Color(0xFF1F7A4D),
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Select Quantity',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          'Available: $stockMax ${product.unit}',
                          style: const TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      autofocus: true,
                      decoration: InputDecoration(
                        labelText: 'Enter Quantity (${product.unit})',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 14,
                          vertical: 12,
                        ),
                        suffixText: product.unit,
                      ),
                      onChanged: (val) {
                        final parsed = int.tryParse(val);
                        if (parsed != null) {
                          setDialogState(() {
                            tempQty = parsed.clamp(1, stockMax);
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        _presetChip('+1', () {
                          setDialogState(() {
                            tempQty = (tempQty + 1).clamp(1, stockMax);
                            controller.text = '$tempQty';
                          });
                        }),
                        if (stockMax >= 5)
                          _presetChip('+5', () {
                            setDialogState(() {
                              tempQty = (tempQty + 5).clamp(1, stockMax);
                              controller.text = '$tempQty';
                            });
                          }),
                        if (stockMax >= 10)
                          _presetChip('+10', () {
                            setDialogState(() {
                              tempQty = (tempQty + 10).clamp(1, stockMax);
                              controller.text = '$tempQty';
                            });
                          }),
                        _presetChip('Max ($stockMax)', () {
                          setDialogState(() {
                            tempQty = stockMax;
                            controller.text = '$tempQty';
                          });
                        }),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(10),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          const Text(
                            'Estimated Total:',
                            style: TextStyle(
                              color: Color(0xFF64748B),
                              fontWeight: FontWeight.w600,
                              fontSize: 13,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            CurrencyFormatter.lkr(
                              product.effectivePrice * tempQty,
                              decimals: 2,
                            ),
                            style: const TextStyle(
                              color: Color(0xFF1F7A4D),
                              fontWeight: FontWeight.w900,
                              fontSize: 15,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(dialogCtx).pop(),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xFF1F7A4D),
                  ),
                  onPressed: () {
                    final finalQty =
                        (int.tryParse(controller.text) ?? tempQty)
                            .clamp(1, stockMax);
                    Navigator.of(dialogCtx).pop(finalQty);
                  },
                  child: const Text('Apply'),
                ),
              ],
            );
          },
        );
      },
    );

    if (confirmed != null && mounted) {
      setState(() => _selectedQuantity = confirmed);
    }
  }

  Widget _presetChip(String label, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(8),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: const Color(0xFFCBD5E1)),
        ),
        child: Text(
          label,
          style: const TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: Color(0xFF334155),
          ),
        ),
      ),
    );
  }

  int? _daysUntilExpiry(DateTime? expiryDate) {
    if (expiryDate == null) return null;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final local = expiryDate.toLocal();
    final expiry = DateTime(local.year, local.month, local.day);
    return expiry.difference(today).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      bottomNavigationBar: const MarketplaceBottomNav(selectedIndex: 0),
      body: FutureBuilder<MarketplaceProduct>(
        future: _future,
        builder: (context, snapshot) {
          final product = snapshot.data ?? widget.initial;

          if (snapshot.connectionState == ConnectionState.waiting &&
              product == null) {
            return const SafeArea(
              child: Center(child: CircularProgressIndicator()),
            );
          }

          if (snapshot.hasError && product == null) {
            final errMsg = ApiErrorFormatter.format(
              snapshot.error,
              fallback: 'Failed to load product details.',
            );
            return SafeArea(
              child: Center(
                child: Padding(
                  padding: pagePadding(context),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.error_outline_rounded,
                        size: 42,
                        color: Color(0xFFDC2626),
                      ),
                      const SizedBox(height: 10),
                      Text(
                        errMsg,
                        textAlign: TextAlign.center,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        onPressed: () => setState(_loadData),
                        icon: const Icon(Icons.refresh),
                        label: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          if (product == null) {
            return const SafeArea(
              child: Center(child: Text('Product not found.')),
            );
          }

          final gallery = <String>{
            if (product.imageUrl.trim().isNotEmpty) product.imageUrl.trim(),
            ...product.galleryImageUrls
                .map((e) => e.trim())
                .where((e) => e.isNotEmpty),
          }.toList();

          final canPurchase = product.inStock && !product.isOwnedByCurrentUser;
          final stockMax = (product.stockQuantity != null && product.stockQuantity! > 0)
              ? product.stockQuantity!.floor()
              : 999;
          final daysLeft = _daysUntilExpiry(product.expiryDate);

          return AnimatedBuilder(
            animation: MarketplaceStore.instance,
            builder: (context, _) {
              final qtyInCart = MarketplaceStore.instance.cartQuantity(
                product.id,
              );

              return CustomScrollView(
                slivers: [
                  SliverAppBar(
                    expandedHeight: 280,
                    pinned: true,
                    backgroundColor: Colors.white,
                    surfaceTintColor: Colors.white,
                    leading: Padding(
                      padding: const EdgeInsets.all(6),
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: Colors.white.withValues(alpha: 0.9),
                          shape: BoxShape.circle,
                        ),
                        child: AppBackButton(
                          onFallback: () => context.go('/dashboard/buyer'),
                        ),
                      ),
                    ),
                    title: Text(
                      product.title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                    flexibleSpace: FlexibleSpaceBar(
                      background: Stack(
                        fit: StackFit.expand,
                        children: [
                          if (gallery.isEmpty)
                            Container(
                              color: const Color(0xFFDCE7DF),
                              child: const Center(
                                child: Icon(
                                  Icons.eco_outlined,
                                  size: 56,
                                  color: Color(0xFF1F7A4D),
                                ),
                              ),
                            )
                          else
                            PageView.builder(
                              controller: _galleryController,
                              itemCount: gallery.length,
                              itemBuilder: (context, index) {
                                final url = gallery[index];
                                return Image.network(
                                  url,
                                  fit: BoxFit.cover,
                                  loadingBuilder: (context, child, progress) {
                                    if (progress == null) return child;
                                    return Container(
                                      color: const Color(0xFFE2E8F0),
                                      alignment: Alignment.center,
                                      child: const CircularProgressIndicator(
                                        strokeWidth: 2.2,
                                      ),
                                    );
                                  },
                                  errorBuilder: (_, _, _) => Container(
                                    color: const Color(0xFFDCE7DF),
                                    child: const Center(
                                      child: Icon(
                                        Icons.image_not_supported_outlined,
                                        size: 40,
                                      ),
                                    ),
                                  ),
                                );
                              },
                            ),
                          if (gallery.length > 1)
                            Positioned(
                              bottom: 14,
                              left: 0,
                              right: 0,
                              child: Center(
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black54,
                                    borderRadius: BorderRadius.circular(999),
                                  ),
                                  child: SmoothPageIndicator(
                                    controller: _galleryController,
                                    count: gallery.length,
                                    effect: const ExpandingDotsEffect(
                                      dotHeight: 6,
                                      dotWidth: 6,
                                      expansionFactor: 2.5,
                                      activeDotColor: Colors.white,
                                      dotColor: Colors.white54,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          if (product.hasDiscount)
                            Positioned(
                              right: 16,
                              bottom: 16,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 6,
                                ),
                                decoration: BoxDecoration(
                                  color: product.discountPercent >= 50
                                      ? const Color(0xFFDC2626)
                                      : const Color(0xFFD97706),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  '-${product.discountPercent}% RESCUE DEAL',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  SliverPadding(
                    padding: pagePadding(context),
                    sliver: SliverList(
                      delegate: SliverChildListDelegate([
                        // Title, effective price & savings banner
                        PremiumSurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Expanded(
                                    child: Text(
                                      product.title,
                                      style: theme.textTheme.headlineSmall
                                          ?.copyWith(
                                            fontWeight: FontWeight.w900,
                                          ),
                                    ),
                                  ),
                                  if (product.isOrganic)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 10,
                                        vertical: 5,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFF1F7A4D),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Text(
                                        'Organic',
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Wrap(
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 10,
                                runSpacing: 4,
                                children: [
                                  Text(
                                    '${CurrencyFormatter.lkr(product.effectivePrice, decimals: 2)} / ${product.unit}',
                                    style: theme.textTheme.titleLarge?.copyWith(
                                      color: product.hasDiscount
                                          ? const Color(0xFFB91C1C)
                                          : const Color(0xFF1F7A4D),
                                      fontWeight: FontWeight.w900,
                                    ),
                                  ),
                                  if (product.hasDiscount)
                                    Text(
                                      '${CurrencyFormatter.lkr(product.price, decimals: 2)} / ${product.unit}',
                                      style: const TextStyle(
                                        color: Color(0xFF94A3B8),
                                        fontWeight: FontWeight.w600,
                                        decoration: TextDecoration.lineThrough,
                                      ),
                                    ),
                                ],
                              ),
                              if (product.hasDiscount) ...[
                                const SizedBox(height: 8),
                                Container(
                                  width: double.infinity,
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 12,
                                    vertical: 8,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFEF2F2),
                                    borderRadius: BorderRadius.circular(12),
                                    border: Border.all(
                                      color: const Color(0xFFFECACA),
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      const Icon(
                                        Icons.volunteer_activism_outlined,
                                        size: 18,
                                        color: Color(0xFFB91C1C),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Near-Expiry Rescue Deal: Save ${CurrencyFormatter.lkr(product.unitSavings, decimals: 2)} per ${product.unit} (${product.discountPercent}% OFF) and prevent food waste!',
                                          style: const TextStyle(
                                            color: Color(0xFF991B1B),
                                            fontWeight: FontWeight.w700,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.star_rounded,
                                    color: Colors.amber,
                                    size: 18,
                                  ),
                                  const SizedBox(width: 4),
                                  Text(
                                    '${product.rating.toStringAsFixed(1)} (${product.reviews} reviews)',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  const Spacer(),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 4,
                                    ),
                                    decoration: BoxDecoration(
                                      color: product.inStock
                                          ? const Color(0xFFDCFCE7)
                                          : const Color(0xFFFEE2E2),
                                      borderRadius: BorderRadius.circular(999),
                                    ),
                                    child: Text(
                                      product.inStock
                                          ? 'In Stock'
                                          : 'Out of Stock',
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w800,
                                        color: product.inStock
                                            ? const Color(0xFF166534)
                                            : const Color(0xFF991B1B),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Freshness & Expiry Urgency Bar
                        if (product.expiryDate != null ||
                            product.harvestDate != null) ...[
                          PremiumSurfaceCard(
                            child: Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: (daysLeft != null && daysLeft <= 2)
                                        ? const Color(0xFFFEF3C7)
                                        : const Color(0xFFDCFCE7),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    (daysLeft != null && daysLeft <= 2)
                                        ? Icons.schedule_rounded
                                        : Icons.eco_rounded,
                                    color: (daysLeft != null && daysLeft <= 2)
                                        ? const Color(0xFFB45309)
                                        : const Color(0xFF166534),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        daysLeft == null
                                            ? 'Fresh Harvest'
                                            : daysLeft <= 0
                                            ? 'Best consumed today'
                                            : daysLeft == 1
                                            ? 'Urgent Rescue - Expires Tomorrow'
                                            : 'Freshness Window - $daysLeft days remaining',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF0F172A),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        [
                                          if (product.harvestDate != null)
                                            'Harvested: ${_formatDate(product.harvestDate!)}',
                                          if (product.expiryDate != null)
                                            'Best Before: ${_formatDate(product.expiryDate!)}',
                                        ].join('  •  '),
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        if (product.isOwnedByCurrentUser) ...[
                          PremiumSurfaceCard(
                            child: Row(
                              children: [
                                const Icon(
                                  Icons.info_outline,
                                  size: 18,
                                  color: Color(0xFFB45309),
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    "You can't buy products from your own store.",
                                    style: TextStyle(
                                      color: Colors.grey.shade800,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: AppSpacing.md),
                        ],

                        // Seller Store & Product Specifications Card
                        PremiumSurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.storefront_outlined,
                                    size: 18,
                                    color: Color(0xFF1F7A4D),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      product.storeName?.trim().isNotEmpty ==
                                              true
                                          ? product.storeName!.trim()
                                          : 'Verified Community Seller',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 15,
                                      ),
                                    ),
                                  ),
                                  if (product.distanceKm != null)
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 3,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFE0F2FE),
                                        borderRadius: BorderRadius.circular(8),
                                      ),
                                      child: Text(
                                        '${product.distanceKm!.toStringAsFixed(1)} km away',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: Color(0xFF0369A1),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              const Divider(height: 20),
                              _detailRow('Category', product.category),
                              if (product.stockQuantity != null)
                                _detailRow(
                                  'Available Stock',
                                  '${_formatQuantity(product.stockQuantity!)} ${product.unit}',
                                ),
                              _detailRow('Location', product.location),
                              _detailRow(
                                'Payment',
                                'Cash on Delivery (LKR)',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Description
                        PremiumSurfaceCard(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Description',
                                style: TextStyle(fontWeight: FontWeight.w800),
                              ),
                              const SizedBox(height: 8),
                              Text(
                                product.description?.trim().isNotEmpty == true
                                    ? product.description!.trim()
                                    : 'Freshly harvested community produce available for pickup or local delivery.',
                                style: TextStyle(
                                  color: Colors.grey.shade700,
                                  height: 1.4,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.md),

                        // Customer Reviews Section (GET /produce/{id}/reviews)
                        FutureBuilder<List<MarketplaceProductReview>>(
                          future: _reviewsFuture,
                          builder: (context, reviewSnap) {
                            final reviews = reviewSnap.data ?? const [];
                            return PremiumSurfaceCard(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Text(
                                        'Customer Reviews',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 15,
                                        ),
                                      ),
                                      const Spacer(),
                                      const Icon(
                                        Icons.star_rounded,
                                        color: Colors.amber,
                                        size: 18,
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${product.rating.toStringAsFixed(1)} (${reviews.isNotEmpty ? reviews.length : product.reviews})',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 13,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  if (reviewSnap.connectionState ==
                                      ConnectionState.waiting)
                                    const Padding(
                                      padding: EdgeInsets.symmetric(
                                        vertical: 16,
                                      ),
                                      child: Center(
                                        child: SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                          ),
                                        ),
                                      ),
                                    )
                                  else if (reviews.isEmpty)
                                    Container(
                                      width: double.infinity,
                                      padding: const EdgeInsets.all(12),
                                      decoration: BoxDecoration(
                                        color: const Color(0xFFF8FAFC),
                                        borderRadius: BorderRadius.circular(12),
                                        border: Border.all(
                                          color: const Color(0xFFE2E8F0),
                                        ),
                                      ),
                                      child: const Text(
                                        'No buyer reviews yet. Verified buyers can leave a review from the Orders tab after delivery.',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF64748B),
                                        ),
                                      ),
                                    )
                                  else
                                    ...reviews.take(6).map((rev) {
                                      return Container(
                                        margin: const EdgeInsets.only(
                                          bottom: 10,
                                        ),
                                        padding: const EdgeInsets.all(12),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF8FAFC),
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: const Color(0xFFE2E8F0),
                                          ),
                                        ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                CircleAvatar(
                                                  radius: 14,
                                                  backgroundColor: const Color(0xFFE2E8F0),
                                                  child: Text(
                                                    rev.userName.isNotEmpty ? rev.userName[0].toUpperCase() : 'U',
                                                    style: const TextStyle(
                                                      fontSize: 11,
                                                      fontWeight: FontWeight.w700,
                                                      color: Color(0xFF334155),
                                                    ),
                                                  ),
                                                ),
                                                const SizedBox(width: 8),
                                                Expanded(
                                                  child: Column(
                                                    crossAxisAlignment: CrossAxisAlignment.start,
                                                    children: [
                                                      Text(
                                                        rev.userName.trim().isNotEmpty && rev.userName != 'Verified Buyer'
                                                            ? rev.userName
                                                            : 'Community Buyer',
                                                        style: const TextStyle(
                                                          fontWeight: FontWeight.w800,
                                                          fontSize: 13,
                                                          color: Color(0xFF0F172A),
                                                        ),
                                                      ),
                                                      const Row(
                                                        children: [
                                                          Icon(
                                                            Icons.verified,
                                                            size: 12,
                                                            color: Color(0xFF16A34A),
                                                          ),
                                                          SizedBox(width: 3),
                                                          Text(
                                                            'Verified Purchase',
                                                            style: TextStyle(
                                                              fontSize: 10,
                                                              fontWeight: FontWeight.w600,
                                                              color: Color(0xFF16A34A),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ],
                                                  ),
                                                ),
                                                Row(
                                                  mainAxisSize:
                                                      MainAxisSize.min,
                                                  children: List.generate(
                                                    5,
                                                    (idx) => Icon(
                                                      idx < rev.rating
                                                          ? Icons.star_rounded
                                                          : Icons
                                                                .star_border_rounded,
                                                      color: Colors.amber,
                                                      size: 15,
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                            if (rev.comment.isNotEmpty) ...[
                                              const SizedBox(height: 6),
                                              Text(
                                                rev.comment,
                                                style: const TextStyle(
                                                  fontSize: 13,
                                                  color: Color(0xFF334155),
                                                ),
                                              ),
                                            ],
                                            const SizedBox(height: 4),
                                            Text(
                                              _formatDate(rev.createdAt),
                                              style: const TextStyle(
                                                fontSize: 11,
                                                color: Color(0xFF94A3B8),
                                              ),
                                            ),
                                          ],
                                        ),
                                      );
                                    }),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: AppSpacing.lg),

                        // Inline Quantity & Action Card
                        Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x0C0F172A),
                                blurRadius: 10,
                                offset: Offset(0, 4),
                              ),
                            ],
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        const Text(
                                          'Select Quantity',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w800,
                                            fontSize: 14,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        const SizedBox(height: 2),
                                        Text(
                                          'Available: $stockMax ${product.unit}',
                                          style: TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey.shade600,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  // Quantity Stepper with direct typing support
                                  IconButton.filledTonal(
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    onPressed: _selectedQuantity <= 1
                                        ? null
                                        : () => setState(() => _selectedQuantity -= 1),
                                    icon: const Icon(Icons.remove, size: 16),
                                  ),
                                  const SizedBox(width: 4),
                                  Tooltip(
                                    message: 'Tap to enter exact quantity',
                                    child: InkWell(
                                      onTap: () => _showDirectQuantityDialog(
                                        context,
                                        product,
                                        stockMax,
                                      ),
                                      borderRadius: BorderRadius.circular(8),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFF1F5F9),
                                          borderRadius: BorderRadius.circular(8),
                                          border: Border.all(
                                            color: const Color(0xFFCBD5E1),
                                          ),
                                        ),
                                        child: Row(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Text(
                                              '$_selectedQuantity',
                                              style: const TextStyle(
                                                fontSize: 15,
                                                fontWeight: FontWeight.w900,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                            const SizedBox(width: 4),
                                            const Icon(
                                              Icons.edit_outlined,
                                              size: 13,
                                              color: Color(0xFF64748B),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 4),
                                  IconButton.filledTonal(
                                    constraints: const BoxConstraints(
                                      minWidth: 36,
                                      minHeight: 36,
                                    ),
                                    onPressed: _selectedQuantity >= stockMax
                                        ? null
                                        : () => setState(() => _selectedQuantity += 1),
                                    icon: const Icon(Icons.add, size: 16),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              // Live Subtotal Bar
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 8,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF8FAFC),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Row(
                                  children: [
                                    const Text(
                                      'Payable Amount:',
                                      style: TextStyle(
                                        color: Color(0xFF64748B),
                                        fontWeight: FontWeight.w600,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      CurrencyFormatter.lkr(
                                        product.effectivePrice * _selectedQuantity,
                                        decimals: 2,
                                      ),
                                      style: const TextStyle(
                                        color: Color(0xFF1F7A4D),
                                        fontWeight: FontWeight.w900,
                                        fontSize: 16,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 14),
                              // Action Buttons
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: canPurchase
                                          ? () async {
                                              final ok = await _ensureStoreCompatibility(product);
                                              if (!ok || !context.mounted) return;
                                              _setCartQuantity(
                                                product.id,
                                                _selectedQuantity,
                                              );
                                              ScaffoldMessenger.of(context)
                                                ..hideCurrentSnackBar()
                                                ..showSnackBar(
                                                  SnackBar(
                                                    content: Text(
                                                      'Added $_selectedQuantity ${product.unit} of ${product.title} to cart',
                                                    ),
                                                    duration: const Duration(
                                                      milliseconds: 1200,
                                                    ),
                                                  ),
                                                );
                                            }
                                          : null,
                                      icon: const Icon(
                                        Icons.add_shopping_cart_outlined,
                                      ),
                                      label: Text(
                                        qtyInCart > 0
                                            ? 'In Cart ($qtyInCart)'
                                            : 'Add to Cart',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: PremiumPrimaryButton(
                                      label: 'Buy Now',
                                      leading: const Icon(
                                        Icons.payments_outlined,
                                        size: 18,
                                      ),
                                      onPressed: canPurchase
                                          ? () async {
                                              final ok = await _ensureStoreCompatibility(product);
                                              if (!ok || !context.mounted) return;
                                              _setCartQuantity(
                                                product.id,
                                                _selectedQuantity,
                                              );
                                              context.push('/marketplace/checkout');
                                            }
                                          : null,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: AppSpacing.lg),
                      ]),
                    ),
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  String _formatQuantity(double quantity) {
    return quantity == quantity.truncateToDouble()
        ? quantity.toStringAsFixed(0)
        : quantity.toStringAsFixed(2);
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 118,
            child: Text(
              label,
              style: TextStyle(
                color: Colors.grey.shade700,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  String _formatDate(DateTime date) {
    final d = date.toLocal();
    final mm = d.month.toString().padLeft(2, '0');
    final dd = d.day.toString().padLeft(2, '0');
    return '${d.year}-$mm-$dd';
  }
}
