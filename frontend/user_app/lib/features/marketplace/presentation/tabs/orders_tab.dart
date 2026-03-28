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
      builder: (_) => AlertDialog(
        title: Text('Order ${_shortOrderCode(order.id)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Store: ${order.sellerStoreName}'),
            Text('Status: ${order.status.label}'),
            if (order.sellerStoreRating != null)
              Text(
                'Store rating: ${order.sellerStoreRating!.toStringAsFixed(1)}',
              ),
            Text('Phone: ${order.contactPhone ?? '-'}'),
            Text(
              'Address: ${[order.deliveryStreet, order.deliveryCity, order.deliveryDistrict].where((e) => (e ?? '').trim().isNotEmpty).join(', ')}',
            ),
            const SizedBox(height: 6),
            const Text('Items', style: TextStyle(fontWeight: FontWeight.w700)),
            const SizedBox(height: 4),
            ...order.items.map(
              (item) => Text('${item.title} x${item.quantity}'),
            ),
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
      return [const _ItemPill(label: 'Item x${0}')];
    }
    final shown = order.items.take(3).toList();
    final widgets = <Widget>[
      for (final item in shown)
        _ItemPill(label: '${item.title} x${item.quantity}'),
    ];
    final remain = order.items.length - shown.length;
    if (remain > 0) {
      widgets.add(_ItemPill(label: '+$remain'));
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

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: pagePadding(context),
          children: [
            const Text(
              'Track active and completed purchases',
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
                            const Spacer(),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Text(
                          order.sellerStoreRating == null
                              ? 'From: ${order.sellerStoreName}'
                              : 'From: ${order.sellerStoreName} ⭐${order.sellerStoreRating!.toStringAsFixed(1)}',
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 4),
                        if (order.status == MarketplaceOrderStatus.delivered ||
                            order.status == MarketplaceOrderStatus.completed)
                          Text(
                            _deliveredOn(order.createdAt),
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.shopping_cart_outlined, size: 16),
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
                        const SizedBox(height: 10),
                        Text(
                          'TOTAL: LKR ${order.totalAmount.toStringAsFixed(0)}',
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        Row(
                          children: [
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
