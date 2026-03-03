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
          return RefreshIndicator(
            onRefresh: store.refreshOrders,
            child: ListView(
              padding: pagePadding(context),
              children: [
                const PremiumSectionTitle(
                  title: 'Order Management',
                  subtitle: 'Manage incoming orders and update status',
                ),
                const SizedBox(height: AppSpacing.md),
                if (orders.isEmpty)
                  const PremiumSurfaceCard(
                    child: SizedBox(
                      width: double.infinity,
                      height: 140,
                      child: Center(
                        child: Text(
                          'No orders yet',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                        ),
                      ),
                    ),
                  )
                else
                  ...orders.map((order) {
                    final nextStatuses = _allowedNextStatuses(
                      order.status,
                      order.fulfillmentType,
                    );
                    final isUpdating = store.isUpdatingOrder(order.id);

                    return Padding(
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
                            Text(
                              '${order.buyerName} • ${order.itemCount} items • ${order.fulfillmentType.label}',
                            ),
                            if (order.fulfillmentType == SellerOrderFulfillmentType.delivery) ...[
                              const SizedBox(height: 4),
                              Text('Delivery: ${order.deliveryStatus.label}'),
                              const SizedBox(height: 6),
                              if (order.contactPhone != null)
                                Text('Phone: ${order.contactPhone}'),
                              Text(
                                'Address: ${[
                                  order.deliveryStreet,
                                  order.deliveryCity,
                                  order.deliveryDistrict,
                                ].where((e) => (e ?? '').trim().isNotEmpty).join(', ')}',
                              ),
                            ],
                            const SizedBox(height: 4),
                            Text('LKR ${order.totalAmount.toStringAsFixed(0)}'),
                            const SizedBox(height: AppSpacing.sm),
                            Wrap(
                              spacing: 8,
                              runSpacing: 8,
                              children: nextStatuses
                                  .map(
                                    (next) => OutlinedButton(
                                      onPressed: isUpdating
                                          ? null
                                          : () => store.updateOrderStatus(order.id, next),
                                      child: Text(next.label),
                                    ),
                                  )
                                  .toList(),
                            ),
                          ],
                        ),
                      ),
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  List<SellerOrderStatus> _allowedNextStatuses(
    SellerOrderStatus current,
    SellerOrderFulfillmentType fulfillment,
  ) {
    switch (current) {
      case SellerOrderStatus.pending:
      case SellerOrderStatus.pendingSellerConfirmation:
        return [SellerOrderStatus.sellerConfirmed, SellerOrderStatus.rejected];
      case SellerOrderStatus.accepted:
      case SellerOrderStatus.sellerConfirmed:
        return fulfillment == SellerOrderFulfillmentType.pickup
            ? [SellerOrderStatus.readyForPickup, SellerOrderStatus.pickedUp]
            : const [];
      case SellerOrderStatus.dispatched:
        return const [];
      case SellerOrderStatus.readyForPickup:
        return [SellerOrderStatus.pickedUp];
      case SellerOrderStatus.delivered:
      case SellerOrderStatus.pickedUp:
      case SellerOrderStatus.rejected:
      case SellerOrderStatus.completed:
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
      SellerOrderStatus.pending => const Color(0xFFF59E0B),
      SellerOrderStatus.accepted => const Color(0xFF0EA5E9),
      SellerOrderStatus.dispatched => const Color(0xFF1F7A4D),
      SellerOrderStatus.delivered => const Color(0xFF16A34A),
      SellerOrderStatus.readyForPickup => const Color(0xFF7C3AED),
      SellerOrderStatus.pickedUp => const Color(0xFF16A34A),
      SellerOrderStatus.rejected => const Color(0xFFDC2626),
      SellerOrderStatus.completed => const Color(0xFF16A34A),
      SellerOrderStatus.pendingSellerConfirmation => const Color(0xFFF59E0B),
      SellerOrderStatus.sellerConfirmed => const Color(0xFF0EA5E9),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status.label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}
