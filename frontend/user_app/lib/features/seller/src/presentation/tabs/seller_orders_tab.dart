import 'package:flutter/material.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerOrdersTab extends StatelessWidget {
  const SellerOrdersTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final orders = store.recentOrders;
          return ListView(
            padding: pagePadding(context),
            children: [
              const PremiumSectionTitle(
                title: 'Order Management',
                subtitle: 'Mock flow until order endpoints are connected',
              ),
              const SizedBox(height: AppSpacing.md),
              ...orders.map(
                (order) => Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: PremiumSurfaceCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                order.id,
                                style: const TextStyle(fontWeight: FontWeight.w700),
                              ),
                            ),
                            _StatusBadge(status: order.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('${order.buyerName} • ${order.itemCount} items'),
                        const SizedBox(height: 4),
                        Text('LKR ${order.totalAmount.toStringAsFixed(0)}'),
                        const SizedBox(height: AppSpacing.sm),
                        Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: _allowedNextStatuses(order.status)
                              .map(
                                (next) => OutlinedButton(
                                  onPressed: () => store.updateOrderStatus(order.id, next),
                                  child: Text(next.label),
                                ),
                              )
                              .toList(),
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

  List<SellerOrderStatus> _allowedNextStatuses(SellerOrderStatus current) {
    switch (current) {
      case SellerOrderStatus.pending:
        return [SellerOrderStatus.accepted, SellerOrderStatus.cancelled];
      case SellerOrderStatus.accepted:
        return [SellerOrderStatus.packed, SellerOrderStatus.cancelled];
      case SellerOrderStatus.packed:
        return [SellerOrderStatus.dispatched];
      case SellerOrderStatus.dispatched:
        return [SellerOrderStatus.delivered];
      case SellerOrderStatus.delivered:
      case SellerOrderStatus.cancelled:
        return const [];
    }
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status});

  final SellerOrderStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      SellerOrderStatus.pending => const Color(0xFFD97706),
      SellerOrderStatus.accepted => const Color(0xFF0EA5E9),
      SellerOrderStatus.packed => const Color(0xFF7C3AED),
      SellerOrderStatus.dispatched => const Color(0xFF0F766E),
      SellerOrderStatus.delivered => const Color(0xFF15803D),
      SellerOrderStatus.cancelled => const Color(0xFFB91C1C),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(status.label, style: TextStyle(color: color, fontWeight: FontWeight.w600)),
    );
  }
}
