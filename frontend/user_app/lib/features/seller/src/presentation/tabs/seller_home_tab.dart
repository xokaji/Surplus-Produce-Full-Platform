import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerHomeTab extends StatelessWidget {
  const SellerHomeTab({super.key, required this.store});

  final SellerDashboardStore store;

  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail =
        clean.isEmpty ? '0000' : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
  }

  void _showRejectOrderDialog(BuildContext context, SellerOrder order) {
    var selectedReason = 'Produce out of stock';
    final textController = TextEditingController(text: selectedReason);
    final presetReasons = [
      'Produce out of stock',
      'Store temporarily closed',
      'Cannot fulfill delivery distance',
      'Pricing / Listing discrepancy',
      'Produce quality / freshness issue',
      'Other (specify below)',
    ];

    showDialog<void>(
      context: context,
      builder: (dialogCtx) {
        return StatefulBuilder(
          builder: (ctx, setDialogState) {
            final isOther = selectedReason == 'Other (specify below)';

            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.cancel_outlined,
                      color: Color(0xFFDC2626),
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Reject Order',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        Text(
                          _shortOrderCode(order.id),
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
                    const Text(
                      'Please select a reason so the buyer understands why their order was rejected:',
                      style: TextStyle(
                        fontSize: 13,
                        color: Color(0xFF475569),
                      ),
                    ),
                    const SizedBox(height: 14),
                    DropdownButtonFormField<String>(
                      initialValue: selectedReason,
                      isExpanded: true,
                      decoration: InputDecoration(
                        labelText: 'Rejection Reason',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 12,
                        ),
                      ),
                      items: presetReasons.map((reason) {
                        return DropdownMenuItem<String>(
                          value: reason,
                          child: Text(
                            reason,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        );
                      }).toList(),
                      onChanged: (value) {
                        if (value != null) {
                          setDialogState(() {
                            selectedReason = value;
                            if (value == 'Other (specify below)') {
                              textController.clear();
                            } else {
                              textController.text = value;
                            }
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: textController,
                      maxLines: 3,
                      decoration: InputDecoration(
                        labelText: isOther
                            ? 'Custom Reason (Required)'
                            : 'Additional Note for Buyer',
                        hintText: isOther
                            ? 'Please describe why the order cannot be fulfilled...'
                            : 'Add optional details or instructions for the buyer...',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        contentPadding: const EdgeInsets.all(12),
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
                    backgroundColor: const Color(0xFFDC2626),
                  ),
                  onPressed: () {
                    final customText = textController.text.trim();
                    final reason = isOther
                        ? (customText.isNotEmpty
                            ? customText
                            : 'Order rejected by seller')
                        : (customText.isNotEmpty ? customText : selectedReason);
                    Navigator.of(dialogCtx).pop();
                    store.updateOrderStatus(
                      order.id,
                      SellerOrderStatus.rejected,
                      reason: reason,
                    );
                  },
                  child: const Text('Confirm Rejection'),
                ),
              ],
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final stats = store.stats;
          final allOrders = store.recentOrders;
          final pendingOrders = allOrders
              .where(
                (o) =>
                    o.status == SellerOrderStatus.pending ||
                    o.status == SellerOrderStatus.pendingSellerConfirmation,
              )
              .toList();
          final nonPendingOrders = allOrders
              .where(
                (o) =>
                    o.status != SellerOrderStatus.pending &&
                    o.status != SellerOrderStatus.pendingSellerConfirmation,
              )
              .take(4)
              .toList();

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

                // Urgent Incoming Orders Banner
                if (pendingOrders.isNotEmpty) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.md),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFFBEB), Color(0xFFFEF3C7)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFCD34D)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x12D97706),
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
                            Container(
                              padding: const EdgeInsets.all(6),
                              decoration: BoxDecoration(
                                color: const Color(0xFFD97706),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Icon(
                                Icons.notifications_active_rounded,
                                color: Colors.white,
                                size: 16,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                '${pendingOrders.length} New Order${pendingOrders.length > 1 ? 's' : ''} Require Action',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 15,
                                  color: Color(0xFF92400E),
                                ),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF59E0B),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Awaiting Confirmation',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 10,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        ...pendingOrders.take(2).map((order) {
                          final isUpdating = store.isUpdatingOrder(order.id);
                          final itemsDesc = order.items.isEmpty
                              ? '${order.itemCount} item(s)'
                              : order.items
                                  .map((i) => '${i.title} x${i.quantity}')
                                  .join(', ');

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(12),
                              border:
                                  Border.all(color: const Color(0xFFFDE68A)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      _shortOrderCode(order.id),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                    const SizedBox(width: 6),
                                    Text(
                                      '• ${order.buyerName.isEmpty ? 'Buyer' : order.buyerName}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF475569),
                                        fontSize: 13,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      'LKR ${order.totalAmount.toStringAsFixed(0)}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                        color: Color(0xFF166534),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  itemsDesc,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.tonal(
                                        style: FilledButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          backgroundColor:
                                              const Color(0xFFEAF6EE),
                                          foregroundColor:
                                              const Color(0xFF166534),
                                        ),
                                        onPressed: isUpdating
                                            ? null
                                            : () => store.updateOrderStatus(
                                                  order.id,
                                                  SellerOrderStatus
                                                      .sellerConfirmed,
                                                ),
                                        child: Text(
                                          isUpdating
                                              ? 'Confirming...'
                                              : 'Accept Order',
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: OutlinedButton(
                                        style: OutlinedButton.styleFrom(
                                          padding: const EdgeInsets.symmetric(
                                            vertical: 8,
                                          ),
                                          side: const BorderSide(
                                            color: Color(0xFFFCA5A5),
                                          ),
                                          foregroundColor:
                                              const Color(0xFFDC2626),
                                        ),
                                        onPressed: isUpdating
                                            ? null
                                            : () => _showRejectOrderDialog(
                                                  context,
                                                  order,
                                                ),
                                        child: const Text(
                                          'Reject',
                                          style: TextStyle(
                                            fontWeight: FontWeight.w700,
                                            fontSize: 13,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ),
                  ),
                ],

                // Store Status Card
                PremiumSurfaceCard(
                  child: Row(
                    children: [
                      Container(
                        width: 44,
                        height: 44,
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

                // 2x2 Metric KPI Tiles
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
                      isAlert: stats.lowStockProducts > 0,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // Recent Orders Section
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Recent Orders',
                            style: GoogleFonts.inter(
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                              letterSpacing: -0.2,
                            ),
                          ),
                          const Spacer(),
                          if (allOrders.isNotEmpty)
                            Text(
                              '${allOrders.length} total',
                              style: const TextStyle(
                                color: Color(0xFF64748B),
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (allOrders.isEmpty)
                        const Padding(
                          padding: EdgeInsets.symmetric(vertical: 12),
                          child: Text(
                            'No customer orders placed yet.',
                            style: TextStyle(color: Color(0xFF64748B)),
                          ),
                        )
                      else ...[
                        ...nonPendingOrders.map(
                          (order) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: _InfoRow(
                              title: order.buyerName.isEmpty
                                  ? 'Buyer'
                                  : order.buyerName,
                              subtitle:
                                  '${_shortOrderCode(order.id)} • ${order.fulfillmentType.label} • ${order.status.label}',
                              trailing:
                                  'LKR ${order.totalAmount.toStringAsFixed(0)}',
                              status: order.status,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Surplify AI Suggestions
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
          style: TextStyle(
            color: accent,
            fontWeight: FontWeight.w700,
            fontSize: 13,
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
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Text(
        text,
        style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
      ),
    );
  }
}

class _CompactMlCard extends StatelessWidget {
  const _CompactMlCard({required this.suggestion});

  final SellerMlSuggestion suggestion;

  Color _badgeColor(SellerMlSuggestionKind kind) {
    switch (kind) {
      case SellerMlSuggestionKind.spoilage:
        return const Color(0xFFB91C1C);
      case SellerMlSuggestionKind.surplus:
        return const Color(0xFF1E40AF);
      case SellerMlSuggestionKind.info:
        return const Color(0xFF0F766E);
    }
  }

  @override
  Widget build(BuildContext context) {
    final badgeColor = _badgeColor(suggestion.kindSafe);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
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
    this.isAlert = false,
  });

  final String label;
  final String value;
  final IconData icon;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    final width =
        (MediaQuery.of(context).size.width -
            pagePadding(context).horizontal -
            AppSpacing.sm) /
        2;
    return SizedBox(
      width: width,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isAlert ? const Color(0xFFFCA5A5) : const Color(0xFFE2E8F0),
          ),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080F172A),
              blurRadius: 6,
              offset: Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: isAlert
                    ? const Color(0xFFFEF2F2)
                    : const Color(0xFFEAF6EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 18,
                color: isAlert
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF1F7A4D),
              ),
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
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                      color: isAlert
                          ? const Color(0xFFDC2626)
                          : const Color(0xFF0F172A),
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
    this.status,
  });

  final String title;
  final String subtitle;
  final String trailing;
  final SellerOrderStatus? status;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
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
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF0F172A),
                  ),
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
          Text(
            trailing,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 13,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}
