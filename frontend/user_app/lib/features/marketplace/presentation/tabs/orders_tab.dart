import 'dart:async';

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
                      style: TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                    ),
                  ),
                ),
              )
            else
              ..._orders.map(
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
                                order.sellerStoreName,
                                style: const TextStyle(fontWeight: FontWeight.w800),
                              ),
                            ),
                            _BuyerStatusBadge(status: order.status),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text('${order.itemCount} items • ${order.fulfillmentType.label}'),
                        if (order.fulfillmentType == MarketplaceOrderFulfillmentType.delivery)
                          Text('Delivery: ${order.deliveryStatus.label}'),
                        const SizedBox(height: 4),
                        Text('LKR ${order.totalAmount.toStringAsFixed(0)}'),
                        const SizedBox(height: 4),
                        Text(
                          'Order ID: ${order.id}',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                        if (order.fulfillmentType == MarketplaceOrderFulfillmentType.delivery &&
                            order.deliveryStatus == MarketplaceDeliveryStatus.driverNotAvailable) ...[
                          const SizedBox(height: 8),
                          OutlinedButton(
                            onPressed: () async {
                              try {
                                await _repository.switchOrderToPickup(order.id);
                                await _refresh();
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Order switched to pickup.')),
                                );
                              } catch (_) {
                                if (!context.mounted) return;
                                ScaffoldMessenger.of(context).showSnackBar(
                                  const SnackBar(content: Text('Failed to switch to pickup.')),
                                );
                              }
                            },
                            child: const Text('Switch to Pickup'),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: const TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _BuyerStatusBadge extends StatelessWidget {
  const _BuyerStatusBadge({required this.status});

  final MarketplaceOrderStatus status;

  @override
  Widget build(BuildContext context) {
    final color = switch (status) {
      MarketplaceOrderStatus.pending => const Color(0xFFF59E0B),
      MarketplaceOrderStatus.accepted => const Color(0xFF0EA5E9),
      MarketplaceOrderStatus.dispatched => const Color(0xFF1F7A4D),
      MarketplaceOrderStatus.delivered => const Color(0xFF16A34A),
      MarketplaceOrderStatus.readyForPickup => const Color(0xFF7C3AED),
      MarketplaceOrderStatus.pickedUp => const Color(0xFF16A34A),
      MarketplaceOrderStatus.rejected => const Color(0xFFDC2626),
      MarketplaceOrderStatus.completed => const Color(0xFF16A34A),
      MarketplaceOrderStatus.pendingSellerConfirmation => const Color(0xFFF59E0B),
      MarketplaceOrderStatus.sellerConfirmed => const Color(0xFF0EA5E9),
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
