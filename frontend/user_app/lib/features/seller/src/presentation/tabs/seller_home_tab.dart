import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerHomeTab extends StatelessWidget {
  const SellerHomeTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final stats = store.stats;
          final recentOrders = store.recentOrders.take(3).toList();
          final spoilageSuggestions = store.mlSuggestions
              .where((s) => s.kindSafe == SellerMlSuggestionKind.spoilage)
              .take(3)
              .toList();
          final surplusSuggestions = store.mlSuggestions
              .where((s) => s.kindSafe == SellerMlSuggestionKind.surplus)
              .take(3)
              .toList();
          final infoSuggestions = store.mlSuggestions
              .where((s) => s.kindSafe == SellerMlSuggestionKind.info)
              .take(1)
              .toList();

          return RefreshIndicator(
            onRefresh: store.load,
            child: ListView(
              padding: pagePadding(context).copyWith(top: 0),
              children: [
                if (store.errorMessage != null) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Text(
                    store.errorMessage!,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                      color: const Color(0xFFB45309),
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.md),
                PremiumSurfaceCard(
                  child: Row(
                    children: [
                      Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: const Color(0xFFEAF6EE),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.storefront_outlined,
                          color: Color(0xFF1F7A4D),
                        ),
                      ),
                      const SizedBox(width: AppSpacing.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Store Status',
                              style: TextStyle(
                                color: Color(0xFF64748B),
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                            ),
                            Text(
                              stats.storeStatusLabel,
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFDDF3E5),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: const Text(
                          'Live',
                          style: TextStyle(
                            color: Color(0xFF166534),
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                Wrap(
                  spacing: AppSpacing.sm,
                  runSpacing: AppSpacing.sm,
                  children: [
                    _StatTile(
                      label: 'Revenue',
                      value: 'LKR ${stats.totalRevenue.toStringAsFixed(0)}',
                      icon: Icons.payments_outlined,
                    ),
                    _StatTile(
                      label: 'Orders',
                      value: '${stats.totalOrders}',
                      icon: Icons.receipt_long_outlined,
                    ),
                    _StatTile(
                      label: 'Active Products',
                      value: '${stats.activeProducts}',
                      icon: Icons.inventory_2_outlined,
                    ),
                    _StatTile(
                      label: 'Low Stock',
                      value: '${stats.lowStockProducts}',
                      icon: Icons.warning_amber_rounded,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Recent Orders',
                        style: GoogleFonts.inter(
                          fontWeight: FontWeight.w700,
                          fontSize: 18,
                          letterSpacing: -0.2,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (recentOrders.isEmpty)
                        const Text('No orders available')
                      else
                        ...recentOrders.map(
                          (order) => Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: _InfoRow(
                              title: order.buyerName,
                              subtitle:
                                  '${order.id.substring(0, order.id.length > 8 ? 8 : order.id.length)} • ${order.status.label}',
                              trailing:
                                  'LKR ${order.totalAmount.toStringAsFixed(0)}',
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Surplify AI Suggestions',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const Spacer(),
                          _AiRefreshButton(
                            loading: store.mlLoading,
                            onPressed: store.refreshMlSuggestions,
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (store.mlLoading)
                        const LinearProgressIndicator(minHeight: 2)
                      else if (store.mlErrorMessage != null)
                        Text(
                          store.mlErrorMessage!,
                          style: const TextStyle(
                            color: Color(0xFFB45309),
                            fontWeight: FontWeight.w600,
                          ),
                        )
                      else if (store.mlSuggestions.isEmpty)
                        const Text(
                          'No suggestions yet. Refresh after product updates.',
                        )
                      else ...[
                        _DetectionHeader(
                          title: 'Spoilage Detection',
                          icon: Icons.health_and_safety_outlined,
                          accent: const Color(0xFFB91C1C),
                        ),
                        const SizedBox(height: 8),
                        if (spoilageSuggestions.isEmpty)
                          const _EmptyDetection(text: 'No spoilage alerts now')
                        else
                          ...spoilageSuggestions.map(
                            (s) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _CompactMlCard(suggestion: s),
                            ),
                          ),
                        const SizedBox(height: 10),
                        _DetectionHeader(
                          title: 'Surplus Detection',
                          icon: Icons.inventory_2_outlined,
                          accent: const Color(0xFF1E40AF),
                        ),
                        const SizedBox(height: 8),
                        if (surplusSuggestions.isEmpty)
                          const _EmptyDetection(text: 'No surplus alerts now')
                        else
                          ...surplusSuggestions.map(
                            (s) => Padding(
                              padding: const EdgeInsets.only(bottom: 8),
                              child: _CompactMlCard(suggestion: s),
                            ),
                          ),
                        if (infoSuggestions.isNotEmpty) ...[
                          const SizedBox(height: 10),
                          _CompactMlCard(suggestion: infoSuggestions.first),
                        ],
                      ],
                    ],
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _AiRefreshButton extends StatelessWidget {
  const _AiRefreshButton({required this.loading, required this.onPressed});

  final bool loading;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: loading ? 'Refreshing...' : 'Refresh AI suggestions',
      child: Material(
        color: Colors.transparent,
        child: Ink(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: loading ? const Color(0xFFE2E8F0) : const Color(0xFFEAF6EE),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFD1D5DB)),
          ),
          child: InkWell(
            borderRadius: BorderRadius.circular(999),
            onTap: loading ? null : onPressed,
            child: Center(
              child: loading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF64748B),
                      ),
                    )
                  : const Icon(
                      Icons.autorenew_rounded,
                      size: 18,
                      color: Color(0xFF166534),
                    ),
            ),
          ),
        ),
      ),
    );
  }
}

class _DetectionHeader extends StatelessWidget {
  const _DetectionHeader({
    required this.title,
    required this.icon,
    required this.accent,
  });

  final String title;
  final IconData icon;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, size: 16, color: accent),
        const SizedBox(width: 6),
        Text(
          title,
          style: const TextStyle(
            fontWeight: FontWeight.w700,
            color: Color(0xFF0F172A),
          ),
        ),
      ],
    );
  }
}

class _EmptyDetection extends StatelessWidget {
  const _EmptyDetection({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(
          color: Color(0xFF64748B),
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _CompactMlCard extends StatelessWidget {
  const _CompactMlCard({required this.suggestion});

  final SellerMlSuggestion suggestion;

  @override
  Widget build(BuildContext context) {
    final isUrgent = suggestion.priority <= 1;
    final badgeColor = isUrgent
        ? const Color(0xFFB91C1C)
        : const Color(0xFF1E40AF);

    return Container(
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          _ProductThumb(url: suggestion.productImageUrl),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  suggestion.includeProductName
                      ? suggestion.productName
                      : suggestion.title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  suggestion.includeProductName
                      ? suggestion.title
                      : suggestion.message,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 5),
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: badgeColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        suggestion.message,
                        style: TextStyle(
                          color: badgeColor,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE2E8F0),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        suggestion.action,
                        style: const TextStyle(
                          color: Color(0xFF334155),
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      ),
                    ),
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

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final hasImage = url != null && url!.trim().isNotEmpty;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: const Color(0xFFE2E8F0),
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

class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    final width =
        (MediaQuery.of(context).size.width -
            pagePadding(context).horizontal -
            AppSpacing.sm) /
        2;
    return SizedBox(
      width: width,
      child: PremiumSurfaceCard(
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF1F7A4D)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                  Text(
                    value,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({
    required this.title,
    required this.subtitle,
    required this.trailing,
  });

  final String title;
  final String subtitle;
  final String trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 3),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Text(trailing, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}
