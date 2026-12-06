import 'dart:math';

import 'package:flutter/material.dart';

import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/order_qr_widgets.dart';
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
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Manage incoming orders with faster action controls',
                        style: TextStyle(color: Color(0xFF64748B)),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonalIcon(
                      onPressed: () async {
                        final ok = await OrderQrScannerSheet.show(
                          context,
                          stage: OrderQrStage.pickupHandoff,
                        );
                        if (ok) {
                          await store.refreshOrders();
                        }
                      },
                      icon: const Icon(
                        Icons.qr_code_scanner_rounded,
                        size: 17,
                      ),
                      label: const Text('Scan Pickup QR'),
                    ),
                  ],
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
                  ...orders.map(
                    (order) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                      child: _OrderCard(
                        order: order,
                        isUpdating: store.isUpdatingOrder(order.id),
                        canAccept:
                            !store.isUpdatingOrder(order.id) &&
                            (order.status == SellerOrderStatus.pending ||
                                order.status ==
                                    SellerOrderStatus
                                        .pendingSellerConfirmation),
                        onAccept: () => store.updateOrderStatus(
                          order.id,
                          SellerOrderStatus.sellerConfirmed,
                        ),
                        onReject: () => _showRejectOrderDialog(context, order),
                        onReadyForPickup: () => store.updateOrderStatus(
                          order.id,
                          SellerOrderStatus.readyForPickup,
                        ),
                        onPickedUp: () => store.updateOrderStatus(
                          order.id,
                          SellerOrderStatus.pickedUp,
                        ),
                        onQrVerified: store.refreshOrders,
                        onView: () => _showOrderDetails(context, order),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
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

  void _showOrderDetails(BuildContext context, SellerOrder order) {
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
                    color: const Color(0xFF1F7A4D).withValues(alpha: 0.1),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        _displayStatusIcon(order),
                        size: 18,
                        color: _displayStatusColor(order),
                      ),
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
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      _StatusChip(
                        label: _displayStatusLabel(order),
                        color: _displayStatusColor(order),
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
                        _OrderSectionCard(
                          title: 'Order summary',
                          child: Column(
                            children: [
                              _DetailRow(
                                icon: Icons.person_outline,
                                label: 'Buyer',
                                value: order.buyerName.trim().isEmpty
                                    ? 'Unknown buyer'
                                    : order.buyerName,
                              ),
                              _DetailRow(
                                icon: Icons.local_shipping_outlined,
                                label: 'Fulfillment',
                                value: order.fulfillmentType.label,
                              ),
                              _DetailRow(
                                icon: Icons.schedule_outlined,
                                label: 'Placed',
                                value: _timeAgo(order.createdAt),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 12),
                        _OrderSectionCard(
                          title: 'Purchased items',
                          child: order.items.isEmpty
                              ? const _MutedText('No item details available')
                              : Column(
                                  children: [
                                    for (final item in order.items)
                                      _ItemRow(
                                        title: item.title,
                                        quantity: item.quantity,
                                      ),
                                  ],
                                ),
                        ),
                        const SizedBox(height: 12),
                        _OrderSectionCard(
                          title: 'Buyer details',
                          child: Column(
                            children: [
                              _DetailRow(
                                icon: Icons.phone_outlined,
                                label: 'Phone',
                                value:
                                    (order.buyerPhone == null ||
                                        order.buyerPhone!.trim().isEmpty)
                                    ? '-'
                                    : order.buyerPhone!,
                              ),
                              _DetailRow(
                                icon: Icons.location_on_outlined,
                                label: 'Address',
                                value: _formatOrderAddress(order),
                              ),
                              _DetailRow(
                                icon: Icons.route_outlined,
                                label: 'Delivery status',
                                value: _resolvedDeliveryStatusText(order),
                              ),
                              if (order.status == SellerOrderStatus.rejected &&
                                  order.rejectionReason != null &&
                                  order.rejectionReason!.trim().isNotEmpty)
                                _DetailRow(
                                  icon: Icons.error_outline,
                                  label: 'Rejection reason',
                                  value: order.rejectionReason!.trim(),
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
      case SellerOrderStatus.cancelled:
        return const Color(0xFF64748B);
    }
  }

  IconData _statusIcon(SellerOrderStatus status) {
    switch (status) {
      case SellerOrderStatus.pending:
      case SellerOrderStatus.pendingSellerConfirmation:
        return Icons.schedule_rounded;
      case SellerOrderStatus.rejected:
      case SellerOrderStatus.cancelled:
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
}

class _OrderCard extends StatelessWidget {
  const _OrderCard({
    required this.order,
    required this.isUpdating,
    required this.canAccept,
    required this.onAccept,
    required this.onReject,
    this.onReadyForPickup,
    this.onPickedUp,
    this.onQrVerified,
    required this.onView,
  });

  final SellerOrder order;
  final bool isUpdating;
  final bool canAccept;
  final VoidCallback onAccept;
  final VoidCallback onReject;
  final VoidCallback? onReadyForPickup;
  final VoidCallback? onPickedUp;
  final Future<void> Function()? onQrVerified;
  final VoidCallback onView;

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
      case SellerOrderStatus.cancelled:
        return const Color(0xFF64748B);
    }
  }

  IconData _statusIcon(SellerOrderStatus status) {
    switch (status) {
      case SellerOrderStatus.pending:
      case SellerOrderStatus.pendingSellerConfirmation:
        return Icons.schedule_rounded;
      case SellerOrderStatus.rejected:
      case SellerOrderStatus.cancelled:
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

  List<Widget> _itemPills(List<SellerOrderItem> items) {
    if (items.isEmpty) return const [_ItemPill(label: 'No items')];
    final shown = items.take(2).toList();
    final widgets = <Widget>[
      for (final item in shown)
        _ItemPill(label: '${item.title} x${item.quantity}'),
    ];
    final remain = items.length - shown.length;
    if (remain > 0) {
      widgets.add(_ItemPill(label: '+$remain more'));
    }
    return widgets;
  }

  @override
  Widget build(BuildContext context) {
    final buyerAddress = _formatOrderAddress(order);

    final displayPhone = (order.contactPhone?.trim().isNotEmpty == true)
        ? order.contactPhone!
        : ((order.buyerPhone?.trim().isNotEmpty == true)
            ? order.buyerPhone!
            : 'Buyer phone unavailable');

    final canReadyForPickup = !isUpdating &&
        (order.status == SellerOrderStatus.accepted ||
            order.status == SellerOrderStatus.sellerConfirmed) &&
        order.fulfillmentType == SellerOrderFulfillmentType.pickup;

    final canMarkPickedUp = !isUpdating &&
        order.status == SellerOrderStatus.readyForPickup &&
        order.fulfillmentType == SellerOrderFulfillmentType.pickup;

    final canShowDriverHandoverQr = !isUpdating &&
        order.fulfillmentType == SellerOrderFulfillmentType.delivery &&
        order.status == SellerOrderStatus.sellerConfirmed &&
        order.deliveryStatus == SellerDeliveryStatus.assigned;

    return Container(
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
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: _statusColor(order.status).withValues(alpha: 0.08),
              borderRadius: const BorderRadius.vertical(
                top: Radius.circular(16),
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _statusIcon(order.status),
                  size: 18,
                  color: _statusColor(order.status),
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
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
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
                    const Icon(
                      Icons.phone_outlined,
                      size: 16,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        displayPhone,
                        style: const TextStyle(color: Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.location_on_outlined,
                      size: 16,
                      color: Color(0xFF64748B),
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        buyerAddress.trim().isEmpty
                            ? 'Buyer address unavailable'
                            : buyerAddress,
                        style: const TextStyle(color: Color(0xFF334155)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    _MetaChip(
                      icon: order.isOnlinePayment
                          ? Icons.verified_rounded
                          : Icons.payments_outlined,
                      label: order.isOnlinePayment
                          ? 'Paid Online · To Wallet'
                          : order.fulfillmentType ==
                                SellerOrderFulfillmentType.pickup
                            ? 'COD: Collect LKR ${order.totalAmount.toStringAsFixed(0)}'
                            : 'COD: Driver Pays LKR ${order.effectiveProduceSubtotal.toStringAsFixed(0)}',
                      color: order.isOnlinePayment
                          ? const Color(0xFF1D4ED8)
                          : const Color(0xFF16A34A),
                    ),
                    const SizedBox(width: 6),
                    _MetaChip(
                      icon:
                          order.fulfillmentType ==
                              SellerOrderFulfillmentType.pickup
                          ? Icons.store_mall_directory_outlined
                          : Icons.local_shipping_outlined,
                      label: order.fulfillmentType.label,
                      color: const Color(0xFF0EA5E9),
                    ),
                  ],
                ),
                if (order.status == SellerOrderStatus.rejected &&
                    order.rejectionReason != null &&
                    order.rejectionReason!.trim().isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(
                          Icons.info_outline,
                          size: 15,
                          color: Color(0xFFDC2626),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            'Rejection Reason: ${order.rejectionReason!}',
                            style: const TextStyle(
                              color: Color(0xFF991B1B),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: 8),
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
                        children: _itemPills(order.items),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    if (canAccept) ...[
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: canAccept ? onAccept : null,
                          child: Text(isUpdating ? 'Updating...' : 'Accept'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton(
                          onPressed: canAccept ? onReject : null,
                          child: const Text('Reject'),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ] else if (canReadyForPickup) ...[
                      Expanded(
                        flex: 2,
                        child: FilledButton(
                          onPressed: isUpdating ? null : onReadyForPickup,
                          child: Text(isUpdating ? 'Updating...' : 'Ready for Pickup'),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ] else if (canMarkPickedUp) ...[
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1F7A4D),
                          ),
                          onPressed: isUpdating
                              ? null
                              : () async {
                                  final ok = await OrderQrScannerSheet.show(
                                    context,
                                    stage: OrderQrStage.pickupHandoff,
                                    orderId: order.id,
                                    orderCodeHint: _shortOrderCode(order.id),
                                  );
                                  if (ok && onQrVerified != null) {
                                    await onQrVerified!();
                                  }
                                },
                          icon: const Icon(
                            Icons.qr_code_scanner_rounded,
                            size: 16,
                          ),
                          label: const Text('Scan QR'),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: isUpdating ? null : onPickedUp,
                          child: Text(isUpdating ? 'Updating...' : 'Picked Up'),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ] else if (canShowDriverHandoverQr) ...[
                      Expanded(
                        flex: 2,
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1F7A4D),
                          ),
                          onPressed: () async {
                            await OrderQrPassSheet.show(
                              context,
                              orderId: order.id,
                              stage: OrderQrStage.driverPickup,
                              orderCodeHint: _shortOrderCode(order.id),
                            );
                            if (onQrVerified != null) {
                              await onQrVerified!();
                            }
                          },
                          icon: const Icon(
                            Icons.qr_code_2_rounded,
                            size: 18,
                          ),
                          label: const Text('Show Handover QR'),
                        ),
                      ),
                      const SizedBox(width: 8),
                    ],
                    Expanded(
                      child: OutlinedButton(
                        onPressed: onView,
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

class _OrderSectionCard extends StatelessWidget {
  const _OrderSectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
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
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 10),
          child,
        ],
      ),
    );
  }
}

class _MutedText extends StatelessWidget {
  const _MutedText(this.text);

  final String text;

  @override
  Widget build(BuildContext context) {
    return Text(text, style: const TextStyle(color: Color(0xFF64748B)));
  }
}

class _ItemRow extends StatelessWidget {
  const _ItemRow({required this.title, required this.quantity});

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
            Icons.shopping_bag_outlined,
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


String _formatOrderAddress(SellerOrder order) {
  final parts = <String>[];
  if (order.deliveryStreet != null && order.deliveryStreet!.trim().isNotEmpty) {
    parts.add(order.deliveryStreet!.trim());
  } else if (order.buyerAddressLine1 != null &&
      order.buyerAddressLine1!.trim().isNotEmpty) {
    parts.add(order.buyerAddressLine1!.trim());
  }

  if (order.deliveryCity != null && order.deliveryCity!.trim().isNotEmpty) {
    parts.add(order.deliveryCity!.trim());
  } else if (order.buyerCity != null && order.buyerCity!.trim().isNotEmpty) {
    parts.add(order.buyerCity!.trim());
  }

  if (order.deliveryDistrict != null &&
      order.deliveryDistrict!.trim().isNotEmpty) {
    parts.add(order.deliveryDistrict!.trim());
  } else if (order.buyerCountry != null &&
      order.buyerCountry!.trim().isNotEmpty) {
    parts.add(order.buyerCountry!.trim());
  }

  final postal = order.buyerPostalCode?.trim();

  final seen = <String>{};
  final deduped = <String>[];
  for (final part in parts) {
    final tokens =
        part.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty);
    for (final token in tokens) {
      final lower = token.toLowerCase();
      if (!seen.contains(lower)) {
        seen.add(lower);
        deduped.add(token);
      }
    }
  }

  if (postal != null && postal.isNotEmpty) {
    final postalLower = postal.toLowerCase();
    if (!seen.contains(postalLower)) {
      deduped.add(postal);
    }
  }

  if (deduped.isEmpty) return 'Buyer address unavailable';
  return deduped.join(', ');
}

String _resolvedDeliveryStatusText(SellerOrder order) {
  if (order.fulfillmentType == SellerOrderFulfillmentType.pickup) {
    if (order.status == SellerOrderStatus.readyForPickup) {
      return 'Ready for Store Pickup';
    }
    if (order.status == SellerOrderStatus.pickedUp ||
        order.status == SellerOrderStatus.completed) {
      return 'Picked Up by Customer';
    }
    return 'Store Pickup (No Delivery Required)';
  }

  if (order.deliveryStatus == SellerDeliveryStatus.none) {
    if (order.status == SellerOrderStatus.pending ||
        order.status == SellerOrderStatus.pendingSellerConfirmation) {
      return 'Delivery Requested (Awaiting Confirmation)';
    }
    if (order.status == SellerOrderStatus.accepted ||
        order.status == SellerOrderStatus.sellerConfirmed) {
      return 'Confirmed - Awaiting Driver Assignment';
    }
    return 'Awaiting Driver Assignment';
  }

  return order.deliveryStatus.label;
}
