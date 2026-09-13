import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/premium_widgets.dart';
import '../../application/marketplace_store.dart';
import '../../data/marketplace_repository.dart';
import '../../domain/marketplace_order.dart';

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  final _repository = MarketplaceRepository();
  final _store = MarketplaceStore.instance;

  List<MarketplaceOrder> _orders = const [];
  bool _loading = true;
  String? _error;
  Timer? _poll;
  String? _reorderingOrderId;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poll = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!mounted) return;
      _refresh(silent: true);
    });
  }

  @override
  void dispose() {
    _poll?.cancel();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent) setState(() => _loading = true);
    try {
      final orders = await _repository.getMyOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _error = null;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _error = 'Could not load orders.';
        _loading = false;
      });
    }
  }

  void _showOrderDetails(MarketplaceOrder order) {
    showDialog<void>(
      context: context,
      builder: (_) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 700),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                  decoration: BoxDecoration(
                    color: _statusColorForOrder(order).withValues(alpha: 0.1),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18),
                    ),
                  ),
                  child: Row(
                    children: [
                      _statusLeading(order),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                'Order ${_shortOrderCode(order.id)}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 13,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              _placedOn(order.createdAt),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Color(0xFF475569),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatusChip(
                        label: _statusLabel(order),
                        color: _statusColorForOrder(order),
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
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Summary',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  _StatusChip(
                                    label: order.fulfillmentType.label,
                                    color: const Color(0xFF0F766E),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              _DetailRow(
                                icon: Icons.storefront_outlined,
                                label: 'Store',
                                value: order.sellerStoreName.trim().isEmpty
                                    ? 'Unknown store'
                                    : order.sellerStoreName,
                              ),
                              _DetailRow(
                                icon: Icons.local_shipping_outlined,
                                label: 'Fulfillment',
                                value: order.fulfillmentType.label,
                              ),
                              _DetailRow(
                                icon: Icons.route_outlined,
                                label: 'Status',
                                value: _statusLabel(order),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Items',
                                style: TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 10),
                              if (order.items.isEmpty)
                                const Text(
                                  'No item details available',
                                  style: TextStyle(color: Color(0xFF64748B)),
                                )
                              else
                                ...order.items.map(
                                  (item) => _OrderItemRow(
                                    title: item.title,
                                    quantity: item.quantity,
                                  ),
                                ),
                            ],
                          ),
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
                                'Order total',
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

  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail = clean.isEmpty
        ? '0000'
        : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
  }

  String _deliveredOn(DateTime date) {
    const names = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final d = date.toLocal();
    return 'Delivered on ${names[d.month]} ${d.day}';
  }

  String _placedOn(DateTime date) {
    const names = [
      '',
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    final d = date.toLocal();
    return 'Placed on ${names[d.month]} ${d.day}, ${d.year}';
  }

  IconData _statusIcon(MarketplaceOrderStatus status) {
    switch (status) {
      case MarketplaceOrderStatus.delivered:
      case MarketplaceOrderStatus.completed:
      case MarketplaceOrderStatus.pickedUp:
        return Icons.verified_rounded;
      case MarketplaceOrderStatus.pending:
      case MarketplaceOrderStatus.pendingSellerConfirmation:
        return Icons.schedule_rounded;
      case MarketplaceOrderStatus.rejected:
        return Icons.cancel_outlined;
      case MarketplaceOrderStatus.accepted:
      case MarketplaceOrderStatus.sellerConfirmed:
        return Icons.thumb_up_alt_outlined;
      case MarketplaceOrderStatus.dispatched:
      case MarketplaceOrderStatus.readyForPickup:
        return Icons.local_shipping_outlined;
    }
  }

  bool _isCompleted(MarketplaceOrderStatus status) {
    return status == MarketplaceOrderStatus.completed ||
        status == MarketplaceOrderStatus.delivered ||
        status == MarketplaceOrderStatus.pickedUp;
  }

  Color _statusColor(MarketplaceOrderStatus status) {
    switch (status) {
      case MarketplaceOrderStatus.delivered:
      case MarketplaceOrderStatus.completed:
      case MarketplaceOrderStatus.pickedUp:
        return const Color(0xFF16A34A);
      case MarketplaceOrderStatus.pending:
      case MarketplaceOrderStatus.pendingSellerConfirmation:
        return const Color(0xFFF59E0B);
      case MarketplaceOrderStatus.rejected:
        return const Color(0xFFDC2626);
      case MarketplaceOrderStatus.accepted:
      case MarketplaceOrderStatus.sellerConfirmed:
        return const Color(0xFF0EA5E9);
      case MarketplaceOrderStatus.dispatched:
      case MarketplaceOrderStatus.readyForPickup:
        return const Color(0xFF64748B);
    }
  }

  List<Widget> _itemPills(MarketplaceOrder order) {
    if (order.items.isEmpty) {
      return [const _ItemPill(label: 'No items')];
    }
    final shown = order.items.take(3).toList();
    final widgets = <Widget>[
      for (final item in shown)
        _ItemPill(label: '${item.title} x${item.quantity}'),
    ];
    final remain = order.items.length - shown.length;
    if (remain > 0) {
      widgets.add(_ItemPill(label: '+$remain more'));
    }
    return widgets;
  }

  Future<void> _reorder(MarketplaceOrder order) async {
    if (order.items.isEmpty) return;
    setState(() => _reorderingOrderId = order.id);
    try {
      for (final item in order.items) {
        if (item.produceId.trim().isEmpty || item.quantity <= 0) continue;
        final product = await _repository.getProductById(id: item.produceId);
        _store.upsertProduct(product);
        _store.setCartQuantity(item.produceId, item.quantity);
      }
      if (!mounted) return;
      context.push('/marketplace/cart');
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Failed to reorder items.')));
    } finally {
      if (mounted) setState(() => _reorderingOrderId = null);
    }
  }

  Future<void> _retryDriverSearch(MarketplaceOrder order) async {
    try {
      await _repository.retryDriverSearch(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Driver search retried. We will notify when accepted.'),
        ),
      );
      await _refresh();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not retry driver search.')),
      );
    }
  }

  Future<void> _confirmPickedUp(MarketplaceOrder order) async {
    try {
      await _repository.confirmDeliveryReceived(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order marked as picked up.')),
      );
      await _refresh();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Could not confirm pickup.')),
      );
    }
  }

  bool _isDelivering(MarketplaceOrder order) {
    return order.fulfillmentType == MarketplaceOrderFulfillmentType.delivery &&
        order.deliveryStatus == MarketplaceDeliveryStatus.pickedUp &&
        order.status != MarketplaceOrderStatus.completed;
  }

  String _statusLabel(MarketplaceOrder order) {
    if (_isDelivering(order)) return 'Delivering';
    if (order.fulfillmentType == MarketplaceOrderFulfillmentType.delivery &&
        order.deliveryStatus == MarketplaceDeliveryStatus.searchingDriver) {
      return 'Searching driver';
    }
    if (order.fulfillmentType == MarketplaceOrderFulfillmentType.delivery &&
        order.deliveryStatus == MarketplaceDeliveryStatus.driverNotAvailable) {
      return 'Driver not available';
    }
    return order.status.label;
  }

  Color _statusColorForOrder(MarketplaceOrder order) {
    if (_isDelivering(order)) return const Color(0xFFEA580C);
    if (order.deliveryStatus == MarketplaceDeliveryStatus.searchingDriver) {
      return const Color(0xFF2563EB);
    }
    if (order.deliveryStatus == MarketplaceDeliveryStatus.driverNotAvailable) {
      return const Color(0xFFB45309);
    }
    return _statusColor(order.status);
  }

  IconData _statusIconForOrder(MarketplaceOrder order) {
    if (_isDelivering(order)) return Icons.local_shipping_outlined;
    if (order.deliveryStatus == MarketplaceDeliveryStatus.searchingDriver) {
      return Icons.radar_outlined;
    }
    if (order.deliveryStatus == MarketplaceDeliveryStatus.driverNotAvailable) {
      return Icons.person_off_outlined;
    }
    return _statusIcon(order.status);
  }

  Widget _statusLeading(MarketplaceOrder order) {
    if (_isDelivering(order)) {
      return const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2.2),
      );
    }
    return Icon(
      _statusIconForOrder(order),
      color: _statusColorForOrder(order),
      size: 18,
    );
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: pagePadding(context),
          children: [
            const Text(
              'Track active and completed purchases with live updates.',
              style: TextStyle(color: Color(0xFF64748B)),
            ),
            const SizedBox(height: AppSpacing.md),
            if (_loading)
              const PremiumSurfaceCard(
                child: SizedBox(
                  width: double.infinity,
                  height: 120,
                  child: Center(child: CircularProgressIndicator()),
                ),
              )
            else if (_orders.isEmpty)
              const PremiumSurfaceCard(
                child: SizedBox(
                  width: double.infinity,
                  height: 180,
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
              ..._orders.map((order) {
                final completed = _isCompleted(order.status);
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
                          decoration: BoxDecoration(
                            color: _statusColorForOrder(
                              order,
                            ).withValues(alpha: 0.08),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16),
                            ),
                          ),
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          child: Row(
                            children: [
                              _statusLeading(order),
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
                                label: _statusLabel(order),
                                color: _statusColorForOrder(order),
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
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                order.sellerStoreRating == null
                                    ? 'From ${order.sellerStoreName}'
                                    : 'From ${order.sellerStoreName}  •  ${order.sellerStoreRating!.toStringAsFixed(1)}★',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                completed
                                    ? _deliveredOn(order.createdAt)
                                    : _placedOn(order.createdAt),
                                style: const TextStyle(
                                  color: Color(0xFF64748B),
                                ),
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
                                      children: _itemPills(order),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              Row(
                                children: [
                                  if (order.deliveryStatus ==
                                      MarketplaceDeliveryStatus
                                          .driverNotAvailable) ...[
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: () =>
                                            _retryDriverSearch(order),
                                        child: const Text(
                                          'Retry Driver Search',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  if (order.deliveryStatus ==
                                          MarketplaceDeliveryStatus.delivered &&
                                      order.status ==
                                          MarketplaceOrderStatus.delivered) ...[
                                    Expanded(
                                      child: FilledButton(
                                        onPressed: () =>
                                            _confirmPickedUp(order),
                                        child: const Text('Confirm Picked Up'),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                  ],
                                  Expanded(
                                    child: FilledButton.tonal(
                                      onPressed: _reorderingOrderId == order.id
                                          ? null
                                          : () => _reorder(order),
                                      child: Text(
                                        _reorderingOrderId == order.id
                                            ? 'Reordering...'
                                            : 'Reorder',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () => _showOrderDetails(order),
                                      child: const Text('View Details'),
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
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ],
        ),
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
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w600,
          fontSize: 11,
        ),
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
        color: const Color(0xFFEAF7FC),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: const Color(0xFFD2ECF5)),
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

class _OrderItemRow extends StatelessWidget {
  const _OrderItemRow({required this.title, required this.quantity});

  final String title;
  final int quantity;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.inventory_2_outlined,
            size: 16,
            color: Color(0xFF64748B),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
          Text(
            'x$quantity',
            style: const TextStyle(
              fontWeight: FontWeight.w700,
              color: Color(0xFF334155),
            ),
          ),
        ],
      ),
    );
  }
}
