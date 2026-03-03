import 'dart:math';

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
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  )
                else
                  ...orders.map((order) {
                    final isUpdating = store.isUpdatingOrder(order.id);
                    final canAccept =
                        !isUpdating &&
                        (order.status == SellerOrderStatus.pending ||
                            order.status ==
                                SellerOrderStatus.pendingSellerConfirmation);
                    final canReject = canAccept;
                    final address = [
                      order.deliveryDistrict,
                      order.deliveryStreet,
                    ].where((e) => (e ?? '').trim().isNotEmpty).join(' - ');

                    return Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: PremiumSurfaceCard(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Text(
                                  _shortOrderCode(order.id),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                _StatusChip(
                                  label: order.status.label,
                                  color: _statusColor(order.status),
                                ),
                                const SizedBox(width: 8),
                                const _StatusChip(
                                  label: 'Paid',
                                  color: Color(0xFF16A34A),
                                ),
                                const Spacer(),
                                Text(
                                  _timeAgo(order.createdAt),
                                  style: TextStyle(color: Colors.grey.shade700),
                                ),
                              ],
                            ),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                const Icon(Icons.person_outline, size: 16),
                                const SizedBox(width: 6),
                                Expanded(child: Text(order.buyerName)),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(Icons.phone_outlined, size: 16),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(order.contactPhone ?? '-'),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                const Icon(
                                  Icons.location_on_outlined,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                Expanded(
                                  child: Text(address.isEmpty ? '-' : address),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Row(
                              children: [
                                const Icon(
                                  Icons.shopping_cart_outlined,
                                  size: 16,
                                ),
                                const SizedBox(width: 6),
                                const Text('Items: '),
                                ..._itemPills(order.itemCount),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Text(
                              'TOTAL: LKR ${order.totalAmount.toStringAsFixed(0)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: AppSpacing.sm),
                            Row(
                              children: [
                                Expanded(
                                  child: FilledButton.tonal(
                                    onPressed: canAccept
                                        ? () => store.updateOrderStatus(
                                            order.id,
                                            SellerOrderStatus.sellerConfirmed,
                                          )
                                        : null,
                                    child: const Text('Accept'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: canReject
                                        ? () => store.updateOrderStatus(
                                            order.id,
                                            SellerOrderStatus.rejected,
                                          )
                                        : null,
                                    child: const Text('Reject'),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: () =>
                                        _showOrderDetails(context, order),
                                    child: const Text('View'),
                                  ),
                                ),
                              ],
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

  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail = clean.isEmpty
        ? '0000'
        : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Color _statusColor(SellerOrderStatus status) {
    switch (status) {
      case SellerOrderStatus.pending:
      case SellerOrderStatus.pendingSellerConfirmation:
        return const Color(0xFFF59E0B);
      case SellerOrderStatus.accepted:
      case SellerOrderStatus.sellerConfirmed:
      case SellerOrderStatus.completed:
      case SellerOrderStatus.delivered:
      case SellerOrderStatus.pickedUp:
      case SellerOrderStatus.readyForPickup:
      case SellerOrderStatus.dispatched:
        return const Color(0xFF16A34A);
      case SellerOrderStatus.rejected:
        return const Color(0xFFDC2626);
    }
  }

  List<Widget> _itemPills(int count) {
    if (count <= 0) return const [_ItemPill(label: 'Item x0')];
    final first = count > 2 ? 2 : count;
    final remain = count - first;
    final widgets = <Widget>[_ItemPill(label: 'Item x$first')];
    if (remain > 0) {
      widgets.add(_ItemPill(label: '+$remain'));
    }
    return widgets;
  }

  void _showOrderDetails(BuildContext context, SellerOrder order) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Order ${_shortOrderCode(order.id)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Status: ${order.status.label}'),
            Text('Buyer: ${order.buyerName}'),
            Text('Phone: ${order.contactPhone ?? '-'}'),
            Text(
              'Address: ${[order.deliveryStreet, order.deliveryCity, order.deliveryDistrict].where((e) => (e ?? '').trim().isNotEmpty).join(', ')}',
            ),
            Text('Items: ${order.itemCount}'),
            Text('Total: LKR ${order.totalAmount.toStringAsFixed(0)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ItemPill extends StatelessWidget {
  const _ItemPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label),
      ),
    );
  }
}
