import 'package:flutter/material.dart';

import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerGarbageTab extends StatelessWidget {
  const SellerGarbageTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final garbageProducts = store.garbageProducts;
          final totalPotentialLoss = garbageProducts.fold<double>(
            0,
            (sum, p) => sum + (p.price * p.stock),
          );

          return ListView(
            padding: pagePadding(context),
            children: [
              const Text(
                'Expired products are moved here automatically',
                style: TextStyle(color: Color(0xFF64748B)),
              ),
              const SizedBox(height: AppSpacing.md),
              if (garbageProducts.isNotEmpty)
                Container(
                  margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(14),
                    color: const Color(0xFFFFF7ED),
                    border: Border.all(color: const Color(0xFFFED7AA)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Cleanup Center',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF9A3412),
                        ),
                      ),
                      const SizedBox(height: 6),
                      Text(
                        '${garbageProducts.length} expired products  •  Potential loss: LKR ${totalPotentialLoss.toStringAsFixed(0)}',
                        style: const TextStyle(color: Color(0xFF7C2D12)),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: () => _cleanAll(context),
                          icon: const Icon(Icons.delete_sweep_outlined),
                          label: const Text('Clean All Expired Products'),
                        ),
                      ),
                    ],
                  ),
                ),
              if (garbageProducts.isEmpty)
                const PremiumSurfaceCard(
                  child: Text('No expired products to clean.'),
                )
              else
                ...garbageProducts.map(
                  (product) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                    child: PremiumSurfaceCard(
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _ProductThumb(imageUrl: product.imageUrl),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      product.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      'Expired ${_daysExpiredLabel(product.expiryDate)}',
                                      style: const TextStyle(
                                        color: Color(0xFFB91C1C),
                                        fontWeight: FontWeight.w700,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: [
                                        _Tag(
                                          label: product.category,
                                          color: const Color(0xFF475569),
                                        ),
                                        _Tag(
                                          label: 'Stock ${product.stock}',
                                          color: const Color(0xFF0369A1),
                                        ),
                                        _Tag(
                                          label: 'Loss LKR ${(product.price * product.stock).toStringAsFixed(0)}',
                                          color: const Color(0xFFB91C1C),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: AppSpacing.sm),
                          Row(
                            children: [
                              Expanded(
                                child: OutlinedButton.icon(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: const Color(0xFFB91C1C),
                                    side: const BorderSide(color: Color(0xFFFCA5A5)),
                                  ),
                                  onPressed: () => _deleteOne(context, product),
                                  icon: const Icon(Icons.delete_outline),
                                  label: const Text('Clean Product'),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _deleteOne(BuildContext context, SellerProduct product) async {
    await store.deleteProduct(product);
    if (!context.mounted) return;
    final message = store.errorMessage ?? 'Expired product cleaned.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _cleanAll(BuildContext context) async {
    await store.clearExpiredProducts();
    if (!context.mounted) return;
    final message = store.errorMessage ?? 'All expired products cleaned.';
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  String _daysExpiredLabel(DateTime? date) {
    if (date == null) return 'date unknown';
    final days = _daysExpired(date);
    if (days <= 0) return 'today';
    if (days == 1) return '1 day ago';
    return '$days days ago';
  }

  int _daysExpired(DateTime date) {
    final today = DateTime.now();
    final nowDay = DateTime(today.year, today.month, today.day);
    final expiredDay = DateTime(date.year, date.month, date.day);
    final diff = nowDay.difference(expiredDay).inDays;
    return diff < 0 ? 0 : diff;
  }
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        image: hasImage
            ? DecorationImage(
                image: NetworkImage(imageUrl!.trim()),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: hasImage
          ? null
          : const Icon(
              Icons.inventory_2_outlined,
              color: Color(0xFF64748B),
            ),
    );
  }
}

class _Tag extends StatelessWidget {
  const _Tag({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}
