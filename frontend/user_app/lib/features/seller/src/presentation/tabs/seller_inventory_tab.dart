import 'package:flutter/material.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerInventoryTab extends StatelessWidget {
  const SellerInventoryTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final suggestions = store.demandSuggestions.take(6).toList();
          final highCount = suggestions.where((s) => s.demandOutlook.toLowerCase() == 'high').length;
          final mediumCount = suggestions.where((s) => s.demandOutlook.toLowerCase() == 'medium').length;
          final lowCount = suggestions.where((s) => s.demandOutlook.toLowerCase() == 'low').length;

          return Stack(
            children: [
              RefreshIndicator(
                onRefresh: store.refreshDemandSuggestions,
                child: ListView(
                  padding: pagePadding(context),
                  children: [
                    const Text(
                      'Use demand outlook to plan stock and pricing for the next few days.',
                      style: TextStyle(
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFEEF6FF), Color(0xFFF8FAFF)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFD9E7FF)),
                      ),
                      child: Row(
                        children: [
                          _CountPill(label: 'High', count: highCount, color: const Color(0xFF166534)),
                          const SizedBox(width: 8),
                          _CountPill(label: 'Medium', count: mediumCount, color: const Color(0xFF1E40AF)),
                          const SizedBox(width: 8),
                          _CountPill(label: 'Low', count: lowCount, color: const Color(0xFFB45309)),
                        ],
                      ),
                    ),
                    const SizedBox(height: AppSpacing.md),
                    if (store.demandLoading)
                      const PremiumSurfaceCard(
                        child: LinearProgressIndicator(minHeight: 2),
                      )
                    else if (store.demandErrorMessage != null)
                      PremiumSurfaceCard(
                        child: Text(
                          store.demandErrorMessage!,
                          style: const TextStyle(
                            color: Color(0xFFB45309),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      )
                    else if (suggestions.isEmpty)
                      const PremiumSurfaceCard(
                        child: Text('Demand outlook is not available yet. Pull to refresh.'),
                      )
                    else
                      ...suggestions.map(
                        (s) => Padding(
                          padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                          child: _DemandCard(suggestion: s),
                        ),
                      ),
                    const SizedBox(height: 88),
                  ],
                ),
              ),
              Positioned(
                right: AppSpacing.lg,
                bottom: AppSpacing.lg,
                child: FloatingActionButton(
                  heroTag: 'inventory-demand-refresh',
                  tooltip: 'Update outlook',
                  onPressed: store.demandLoading ? null : store.refreshDemandSuggestions,
                  backgroundColor: const Color(0xFF0F766E),
                  foregroundColor: Colors.white,
                  child: store.demandLoading
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.autorenew_rounded),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _CountPill extends StatelessWidget {
  const _CountPill({
    required this.label,
    required this.count,
    required this.color,
  });

  final String label;
  final int count;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(11),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w800,
                fontSize: 15,
              ),
            ),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontWeight: FontWeight.w700,
                fontSize: 11,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DemandCard extends StatelessWidget {
  const _DemandCard({required this.suggestion});

  final SellerDemandSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final outlook = suggestion.demandOutlook.toLowerCase();
    final color = outlook == 'high'
        ? const Color(0xFF166534)
        : outlook == 'low'
            ? const Color(0xFFB45309)
            : const Color(0xFF1E40AF);

    return PremiumSurfaceCard(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _DemandThumb(url: suggestion.productImageUrl),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        suggestion.productName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        suggestion.demandOutlook,
                        style: TextStyle(
                          color: color,
                          fontWeight: FontWeight.w800,
                          fontSize: 11,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  suggestion.action,
                  style: const TextStyle(
                    color: Color(0xFF0F172A),
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    _MetaChip(label: suggestion.priceBand),
                    _MetaChip(label: suggestion.stockTarget),
                    _MetaChip(label: suggestion.listingTiming),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: const TextStyle(
          color: Color(0xFF475569),
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }
}

class _DemandThumb extends StatelessWidget {
  const _DemandThumb({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final hasImage = url != null && url!.trim().isNotEmpty;
    return Container(
      width: 54,
      height: 54,
      decoration: BoxDecoration(
        color: const Color(0xFFE2E8F0),
        borderRadius: BorderRadius.circular(11),
        image: hasImage
            ? DecorationImage(
                image: NetworkImage(url!.trim()),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: hasImage
          ? null
          : const Icon(
              Icons.image_outlined,
              size: 18,
              color: Color(0xFF64748B),
            ),
    );
  }
}
