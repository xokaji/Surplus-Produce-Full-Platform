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
                const Text(
                  'Manage incoming orders with faster action controls',
                  style: TextStyle(color: Color(0xFF64748B)),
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
                      child: Container(
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          boxShadow: const [
                            BoxShadow(
                              color: Color(0x120F172A),
                              blurRadius: 10,
                              offset: Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                10,
                              ),
                              decoration: BoxDecoration(
                                color: _displayStatusColor(
                                  order,
                                ).withValues(alpha: 0.08),
                                borderRadius: const BorderRadius.vertical(
                                  top: Radius.circular(16),
                                ),
                              ),
                              child: Row(
                                children: [
                                  Icon(
                                    _displayStatusIcon(order),
                                    size: 18,
                                    color: _displayStatusColor(order),
                                  ),
                                  const SizedBox(width: 6),
                                  Text(
                                    _shortOrderCode(order.id),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  _StatusChip(
                                    label: _displayStatusLabel(order),
                                    color: _displayStatusColor(order),
                                  ),
                                  const Spacer(),
                                  Text(
                                    'LKR ${order.totalAmount.toStringAsFixed(0)}',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(
                                12,
                                10,
                                12,
                                12,
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.person_outline,
                                        size: 16,
                                        color: Color(0xFF475569),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          order.buyerName.trim().isEmpty
                              ? 'Unknown buyer'
                              : order.buyerName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w700,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                      ),
                                      Text(
                                        _timeAgo(order.createdAt),
                                        style: const TextStyle(
                                          color: Color(0xFF64748B),
                                          fontSize: 12,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      _MetaChip(
                                        icon: Icons.payments_outlined,
                                        label: 'Paid',
                                        color: const Color(0xFF16A34A),
                                      ),
                                      const SizedBox(width: 6),
                                      _MetaChip(
                                        icon:
                                            order.fulfillmentType ==
                                                SellerOrderFulfillmentType
                                                    .pickup
                                            ? Icons
                                                  .store_mall_directory_outlined
                                            : Icons.local_shipping_outlined,
                                        label: order.fulfillmentType.label,
                                        color: const Color(0xFF0EA5E9),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.phone_outlined,
                                        size: 16,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          order.contactPhone ?? '-',
                                          style: const TextStyle(
                                            color: Color(0xFF334155),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.location_on_outlined,
                                        size: 16,
                                        color: Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          address.isEmpty ? '-' : address,
                                          style: const TextStyle(
                                            color: Color(0xFF334155),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 10),
                                  Row(
                                    children: [
                                      const Icon(
                                        Icons.shopping_cart_outlined,
                                        size: 16,
                                        color: Color(0xFF475569),
                                      ),
                                      const SizedBox(width: 6),
                                      Expanded(
                                        child: Wrap(
                                          spacing: 6,
                                          runSpacing: 6,
                                          children: _itemPills(order.itemCount),
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: AppSpacing.sm),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton.tonal(
                                          onPressed: canAccept
                                              ? () => store.updateOrderStatus(
                                                  order.id,
                                                  SellerOrderStatus
                                                      .sellerConfirmed,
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

  IconData _statusIcon(SellerOrderStatus status) {
    switch (status) {
      case SellerOrderStatus.pending:
      case SellerOrderStatus.pendingSellerConfirmation:
        return Icons.schedule_rounded;
      case SellerOrderStatus.rejected:
        return Icons.cancel_outlined;
      case SellerOrderStatus.accepted:
      case SellerOrderStatus.sellerConfirmed:
      case SellerOrderStatus.completed:
      case SellerOrderStatus.delivered:
      case SellerOrderStatus.pickedUp:
      case SellerOrderStatus.readyForPickup:
      case SellerOrderStatus.dispatched:
        return Icons.verified_rounded;
    }
  }

  String _displayStatusLabel(SellerOrder order) {
    if (order.fulfillmentType == SellerOrderFulfillmentType.delivery &&
        order.deliveryStatus == SellerDeliveryStatus.pickedUp) {
      return 'Shipped';
    }
    if (order.fulfillmentType == SellerOrderFulfillmentType.delivery &&
        order.deliveryStatus == SellerDeliveryStatus.delivered &&
        order.status == SellerOrderStatus.delivered) {
      return 'Delivered';
    }
    if (order.status == SellerOrderStatus.completed) {
      return 'Completed';
    }
    return order.status.label;
  }

  Color _displayStatusColor(SellerOrder order) {
    if (order.fulfillmentType == SellerOrderFulfillmentType.delivery &&
        order.deliveryStatus == SellerDeliveryStatus.pickedUp) {
      return const Color(0xFF0EA5E9);
    }
    return _statusColor(order.status);
  }

  IconData _displayStatusIcon(SellerOrder order) {
    if (order.fulfillmentType == SellerOrderFulfillmentType.delivery &&
        order.deliveryStatus == SellerDeliveryStatus.pickedUp) {
      return Icons.local_shipping_outlined;
    }
    return _statusIcon(order.status);
  }

  List<Widget> _itemPills(int count) {
    if (count <= 0) return const [_ItemPill(label: 'No items')];
    final first = count > 2 ? 2 : count;
    final remain = count - first;
    final widgets = <Widget>[_ItemPill(label: '${first} item${first > 1 ? 's' : ''}')];
    if (remain > 0) {
      widgets.add(_ItemPill(label: '+$remain more'));
    }
    return widgets;
  }

  void _showOrderDetails(BuildContext context, SellerOrder order) {
    showDialog<void>(
      context: context,
      builder: (_) {
        final address = [
          order.deliveryStreet,
          order.deliveryCity,
          order.deliveryDistrict,
        ].where((e) => (e ?? '').trim().isNotEmpty).join(', ');

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  decoration: BoxDecoration(
                    color: _displayStatusColor(order).withValues(alpha: 0.1),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: _displayStatusColor(
                              order,
                            ).withValues(alpha: 0.3),
                          ),
                        ),
                        child: Icon(
                          _displayStatusIcon(order),
                          color: _displayStatusColor(order),
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Order ${_shortOrderCode(order.id)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              _displayStatusLabel(order),
                              style: const TextStyle(
                                color: Color(0xFF475569),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _DetailRow(
                          icon: Icons.person_outline,
                          label: 'Buyer',
                          value: order.buyerName.trim().isEmpty
                              ? 'Unknown buyer'
                              : order.buyerName,
                        ),
                        _DetailRow(
                          icon: Icons.phone_outlined,
                          label: 'Phone',
                          value:
                              (order.contactPhone == null ||
                                  order.contactPhone!.trim().isEmpty)
                              ? '-'
                              : order.contactPhone!,
                        ),
                        _DetailRow(
                          icon: Icons.store_mall_directory_outlined,
                          label: 'Fulfillment',
                          value: order.fulfillmentType.label,
                        ),
                        _DetailRow(
                          icon: Icons.local_shipping_outlined,
                          label: 'Delivery Status',
                          value: order.deliveryStatus.label,
                        ),
                        _DetailRow(
                          icon: Icons.location_on_outlined,
                          label: 'Address',
                          value: address.isEmpty ? '-' : address,
                        ),
                        _DetailRow(
                          icon: Icons.inventory_2_outlined,
                          label: 'Items',
                          value: order.itemCount <= 0
                              ? 'None'
                              : '${order.itemCount} item${order.itemCount > 1 ? 's' : ''}',
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Text(
                                'Order Total',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'LKR ${order.totalAmount.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonal(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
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
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Text(
        label,
        style: const TextStyle(
          fontWeight: FontWeight.w600,
          color: Color(0xFF0F172A),
        ),
      ),
    );
  }
}

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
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
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF64748B)),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
