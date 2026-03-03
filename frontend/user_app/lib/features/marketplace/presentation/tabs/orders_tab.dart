import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/premium_widgets.dart';
import '../../data/marketplace_repository.dart';
import '../../domain/marketplace_order.dart';

class OrdersTab extends StatefulWidget {
  const OrdersTab({super.key});

  @override
  State<OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<OrdersTab> {
  final _repository = MarketplaceRepository();
  List<MarketplaceOrder> _orders = const [];
  bool _loading = true;
  String? _error;
  Timer? _poll;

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

  Color _statusColor(MarketplaceOrderStatus status) {
    switch (status) {
      case MarketplaceOrderStatus.pending:
      case MarketplaceOrderStatus.pendingSellerConfirmation:
        return const Color(0xFFF59E0B);
      case MarketplaceOrderStatus.accepted:
      case MarketplaceOrderStatus.sellerConfirmed:
      case MarketplaceOrderStatus.completed:
      case MarketplaceOrderStatus.delivered:
      case MarketplaceOrderStatus.pickedUp:
      case MarketplaceOrderStatus.readyForPickup:
      case MarketplaceOrderStatus.dispatched:
        return const Color(0xFF16A34A);
      case MarketplaceOrderStatus.rejected:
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

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: pagePadding(context),
          children: [
            const PremiumSectionTitle(
              title: 'Orders',
              subtitle: 'Track active and completed purchases',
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
                            const Icon(Icons.storefront_outlined, size: 16),
                            const SizedBox(width: 6),
                            Expanded(child: Text(order.sellerStoreName)),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.phone_outlined, size: 16),
                            const SizedBox(width: 6),
                            Expanded(child: Text(order.contactPhone ?? '-')),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            const Icon(Icons.location_on_outlined, size: 16),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(address.isEmpty ? '-' : address),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        Row(
                          children: [
                            const Icon(Icons.shopping_cart_outlined, size: 16),
                            const SizedBox(width: 6),
                            const Text('Items: '),
                            ..._itemPills(order.itemCount),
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
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Buyer cannot accept seller orders.',
                                      ),
                                    ),
                                  );
                                },
                                child: const Text('Accept'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    const SnackBar(
                                      content: Text(
                                        'Buyer cannot reject seller orders.',
                                      ),
                                    ),
                                  );
                                },
                                child: const Text('Reject'),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _showOrderDetails(order),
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
