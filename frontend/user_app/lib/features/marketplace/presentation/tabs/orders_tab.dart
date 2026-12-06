import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/api_error_formatter.dart';
import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/order_qr_widgets.dart';
import '../../../../core/ui/premium_widgets.dart';
import '../../../../core/utils/app_lifecycle_poller.dart';
import '../../../../core/utils/currency_formatter.dart';
import '../../../payments/presentation/wallet_payouts_page.dart';
import '../../../payments/presentation/widgets/payment_badge.dart';
import '../../application/marketplace_store.dart';
import '../../data/marketplace_repository.dart';
import '../../domain/marketplace_order.dart';
import '../widgets/store_conflict_dialog.dart';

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
  late final AppLifecyclePoller _poller;
  String? _busyOrderId;

  @override
  void initState() {
    super.initState();
    _refresh();
    _poller = AppLifecyclePoller(
      interval: const Duration(seconds: 12),
      onPoll: () => _refresh(silent: true),
    )..start();
  }

  @override
  void dispose() {
    _poller.dispose();
    super.dispose();
  }

  Future<void> _refresh({bool silent = false}) async {
    if (!silent && mounted) setState(() => _loading = true);
    try {
      final orders = await _repository.getMyOrders();
      if (!mounted) return;
      setState(() {
        _orders = orders;
        _error = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiErrorFormatter.format(
          e,
          fallback: 'Could not load orders.',
        );
        _loading = false;
      });
    }
  }

  Future<void> _copyText(String value, String label) async {
    await Clipboard.setData(ClipboardData(text: value));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('$label copied to clipboard'),
        duration: const Duration(milliseconds: 1100),
      ),
    );
  }

  Future<void> _cancelOrder(MarketplaceOrder order) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Cancel Order?'),
        content: Text(
          'Cancel order ${_shortOrderCode(order.id)} from ${order.sellerStoreName}? Reserved produce stock will be restored.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Keep Order'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFDC2626),
            ),
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Cancel Order'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyOrderId = order.id);
    try {
      await _repository.cancelOrder(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Order cancelled successfully.')),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorFormatter.format(e, fallback: 'Could not cancel order.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  Future<void> _switchToPickup(MarketplaceOrder order) async {
    final storeAddress = [
      if (order.sellerStreetAddress != null) order.sellerStreetAddress!,
      if (order.sellerCity != null) order.sellerCity!,
    ].join(', ');

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Switch to Store Pickup?'),
        content: Text(
          storeAddress.isEmpty
              ? 'Switch this order to self-pickup at ${order.sellerStoreName}? Delivery fees will be removed.'
              : 'Switch this order to self-pickup at ${order.sellerStoreName} ($storeAddress)? Delivery fees will be removed.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('Not Now'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Switch to Pickup'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    setState(() => _busyOrderId = order.id);
    try {
      await _repository.switchOrderToPickup(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Switched to Store Pickup. Check order details for pickup address.',
          ),
        ),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorFormatter.format(
              e,
              fallback: 'Could not switch order to pickup.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  Future<void> _retryDriverSearch(MarketplaceOrder order) async {
    setState(() => _busyOrderId = order.id);
    try {
      await _repository.retryDriverSearch(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Driver search restarted for nearby couriers.'),
        ),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorFormatter.format(
              e,
              fallback: 'Could not retry driver search.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  Future<void> _confirmDeliveryReceived(MarketplaceOrder order) async {
    setState(() => _busyOrderId = order.id);
    try {
      await _repository.confirmDeliveryReceived(order.id);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Delivery confirmed! Thank you for supporting Surplify.'),
        ),
      );
      await _refresh();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorFormatter.format(
              e,
              fallback: 'Could not confirm delivery receipt.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  Future<void> _openWriteReviewSheet(MarketplaceOrder order) async {
    final reviewableItems = order.items
        .where((i) => i.produceId.trim().isNotEmpty)
        .toList();
    if (reviewableItems.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Item details are unavailable for review.'),
        ),
      );
      return;
    }

    var selectedItem = reviewableItems.first;
    var rating = 5;
    final commentController = TextEditingController();
    var submitting = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
        return StatefulBuilder(
          builder: (sheetContext, setModalState) {
            return SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(
                  18,
                  4,
                  18,
                  MediaQuery.viewInsetsOf(sheetContext).bottom + 18,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Write a Product Review',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Share your experience with produce from ${order.sellerStoreName}.',
                      style: const TextStyle(
                        fontSize: 13,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (reviewableItems.length > 1) ...[
                      DropdownButtonFormField<String>(
                        initialValue: selectedItem.produceId,
                        decoration: const InputDecoration(
                          labelText: 'Select Item',
                          prefixIcon: Icon(Icons.eco_outlined),
                        ),
                        items: reviewableItems
                            .map(
                              (item) => DropdownMenuItem<String>(
                                value: item.produceId,
                                child: Text(
                                  item.title,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: submitting
                            ? null
                            : (val) {
                                final match = reviewableItems
                                    .where((i) => i.produceId == val)
                                    .firstOrNull;
                                if (match != null) {
                                  setModalState(() => selectedItem = match);
                                }
                              },
                      ),
                      const SizedBox(height: 12),
                    ] else ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF8FAFC),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                        ),
                        child: Text(
                          selectedItem.title,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                      ),
                      const SizedBox(height: 12),
                    ],
                    const Text(
                      'Your Rating',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: List.generate(5, (idx) {
                        final starValue = idx + 1;
                        return IconButton(
                          onPressed: submitting
                              ? null
                              : () => setModalState(() => rating = starValue),
                          icon: Icon(
                            starValue <= rating
                                ? Icons.star_rounded
                                : Icons.star_border_rounded,
                            color: Colors.amber,
                            size: 34,
                          ),
                        );
                      }),
                    ),
                    const SizedBox(height: 8),
                    TextField(
                      controller: commentController,
                      maxLines: 3,
                      maxLength: 400,
                      enabled: !submitting,
                      decoration: const InputDecoration(
                        labelText: 'Comment (optional)',
                        hintText: 'How was the freshness, quality, and value?',
                        alignLabelWithHint: true,
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: submitting
                            ? null
                            : () async {
                                setModalState(() => submitting = true);
                                try {
                                  await _repository.submitProductReview(
                                    produceId: selectedItem.produceId,
                                    rating: rating,
                                    comment: commentController.text.trim(),
                                  );
                                  if (!sheetContext.mounted) return;
                                  Navigator.of(sheetContext).pop(true);
                                } catch (e) {
                                  if (!sheetContext.mounted) return;
                                  setModalState(() => submitting = false);
                                  ScaffoldMessenger.of(sheetContext)
                                      .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            ApiErrorFormatter.format(
                                              e,
                                              fallback:
                                                  'Failed to submit review.',
                                            ),
                                          ),
                                        ),
                                      );
                                }
                              },
                        icon: submitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.rate_review_outlined),
                        label: Text(
                          submitting ? 'Submitting...' : 'Submit Review',
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    commentController.dispose();
    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Review submitted! Thank you for your feedback.'),
        ),
      );
    }
  }

  Future<void> _reorder(MarketplaceOrder order) async {
    if (order.items.isEmpty) return;
    final currentStore = _store.currentCartStoreName;
    if (_store.cartItems.isNotEmpty &&
        currentStore != null &&
        currentStore.toLowerCase() != order.sellerStoreName.toLowerCase()) {
      final confirmed = await showStoreConflictDialog(
        context,
        currentStoreName: currentStore,
        newStoreName: order.sellerStoreName,
      );
      if (!confirmed || !mounted) return;
      await _store.clearCart(syncToBackend: true);
    }

    setState(() => _busyOrderId = order.id);
    try {
      for (final item in order.items) {
        if (item.produceId.trim().isEmpty || item.quantity <= 0) continue;
        final product = await _repository.getProductById(id: item.produceId);
        _store.upsertProduct(product);
        _store.setCartQuantity(item.produceId, item.quantity);
      }
      if (!mounted) return;
      context.push('/marketplace/cart');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorFormatter.format(e, fallback: 'Failed to reorder items.'),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busyOrderId = null);
    }
  }

  void _showOrderDetails(MarketplaceOrder order) {
    final sellerAddr = [
      if (order.sellerStreetAddress != null) order.sellerStreetAddress!,
      if (order.sellerCity != null) order.sellerCity!,
    ].join(', ');

    final buyerAddr = [
      if (order.deliveryStreet != null) order.deliveryStreet!,
      if (order.deliveryCity != null) order.deliveryCity!,
      if (order.deliveryDistrict != null &&
          order.deliveryDistrict != order.deliveryCity)
        order.deliveryDistrict!,
    ].join(', ');

    showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 720),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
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
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Order ${_shortOrderCode(order.id)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 15,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Text(
                              _placedOn(order.createdAt),
                              style: const TextStyle(
                                color: Color(0xFF475569),
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                      _StatusChip(
                        label: _statusLabel(order),
                        color: _statusColorForOrder(order),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(dialogContext).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        if (order.status == MarketplaceOrderStatus.rejected) ...[
                          Container(
                            width: double.infinity,
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFEF2F2),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFFECACA)),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Icon(
                                  Icons.cancel_outlined,
                                  color: Color(0xFFDC2626),
                                  size: 20,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Order Rejected by Seller',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          fontSize: 14,
                                          color: Color(0xFF991B1B),
                                        ),
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        order.rejectionReason != null &&
                                                order.rejectionReason!.trim().isNotEmpty
                                            ? order.rejectionReason!.trim()
                                            : 'The seller was unable to fulfill this order. Any reserved items have been released.',
                                        style: const TextStyle(
                                          fontSize: 13,
                                          color: Color(0xFF7F1D1D),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                        ],
                        _OrderProgressStepper(order: order),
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
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Fulfillment & Store Info',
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
                                value: order.sellerStoreName,
                              ),
                              if (sellerAddr.isNotEmpty)
                                _DetailRow(
                                  icon: Icons.pin_drop_outlined,
                                  label: 'Store Address',
                                  value: sellerAddr,
                                ),
                              if (order.sellerPhone != null)
                                _DetailRow(
                                  icon: Icons.phone_outlined,
                                  label: 'Store Phone',
                                  value: order.sellerPhone!,
                                  onCopy: () => _copyText(
                                    order.sellerPhone!,
                                    'Store phone',
                                  ),
                                ),
                              if (buyerAddr.isNotEmpty)
                                _DetailRow(
                                  icon: Icons.home_outlined,
                                  label: 'Delivery Address',
                                  value: buyerAddr,
                                ),
                              if (order.assignedDriverName != null)
                                _DetailRow(
                                  icon: Icons.delivery_dining_outlined,
                                  label: 'Courier',
                                  value: order.driverRating != null
                                      ? '${order.assignedDriverName!} (${order.driverRating!.toStringAsFixed(1)}★)'
                                      : order.assignedDriverName!,
                                ),
                              if (order.assignedDriverPhone != null)
                                _DetailRow(
                                  icon: Icons.call_outlined,
                                  label: 'Courier Phone',
                                  value: order.assignedDriverPhone!,
                                  onCopy: () => _copyText(
                                    order.assignedDriverPhone!,
                                    'Driver phone',
                                  ),
                                ),
                              _DetailRow(
                                icon: Icons.payments_outlined,
                                label: 'Payment',
                                value: order.formattedPaymentMethod,
                              ),
                              if (order.completedAt != null)
                                _DetailRow(
                                  icon: Icons.check_circle_outline,
                                  label: 'Completed At',
                                  value: _formatTimestamp(order.completedAt!),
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
                                    unitPrice: item.unitPrice,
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
                          child: Column(
                            children: [
                              if (order.deliveryFee != null &&
                                  order.deliveryFee! > 0) ...[
                                Row(
                                  children: [
                                    const Text(
                                      'Delivery fee',
                                      style: TextStyle(
                                        color: Color(0xFF64748B),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                    const Spacer(),
                                    Text(
                                      CurrencyFormatter.lkr(
                                        order.deliveryFee!,
                                        decimals: 0,
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                              ],
                              Row(
                                children: [
                                  Text(
                                    order.isOnlinePayment
                                        ? (order.isPrepaidOnline
                                            ? 'Total Paid (PayHere)'
                                            : 'Total Payable (PayHere)')
                                        : 'Total Payable (COD)',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const Spacer(),
                                  Text(
                                    CurrencyFormatter.lkr(
                                      order.totalAmount,
                                      decimals: 0,
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                      color: Color(0xFF1F7A4D),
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
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: Row(
                    children: [
                      if (order.items.isNotEmpty) ...[
                        Expanded(
                          child: OutlinedButton(
                            onPressed: _busyOrderId == order.id
                                ? null
                                : () {
                                    Navigator.of(dialogContext).pop();
                                    _reorder(order);
                                  },
                            child: const Text('Reorder'),
                          ),
                        ),
                        const SizedBox(width: 8),
                      ],
                      Expanded(
                        child: FilledButton.tonal(
                          onPressed: () => Navigator.of(dialogContext).pop(),
                          child: const Text('Close'),
                        ),
                      ),
                    ],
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

  String _completedOn(MarketplaceOrder order) {
    final target = order.completedAt ?? order.updatedAt ?? order.createdAt;
    return 'Completed on ${_formatShortDate(target)}';
  }

  String _placedOn(DateTime date) {
    return 'Placed on ${_formatShortDate(date)}';
  }

  String _formatShortDate(DateTime date) {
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
    return '${names[d.month]} ${d.day}, ${d.year}';
  }

  String _formatTimestamp(DateTime date) {
    final d = date.toLocal();
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${_formatShortDate(d)} at $hh:$mm';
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
      case MarketplaceOrderStatus.cancelled:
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
      case MarketplaceOrderStatus.cancelled:
        return const Color(0xFFDC2626);
      case MarketplaceOrderStatus.accepted:
      case MarketplaceOrderStatus.sellerConfirmed:
        return const Color(0xFF0EA5E9);
      case MarketplaceOrderStatus.dispatched:
      case MarketplaceOrderStatus.readyForPickup:
        return const Color(0xFF0F766E);
    }
  }

  List<Widget> _itemPills(MarketplaceOrder order) {
    if (order.items.isEmpty) {
      return [const _ItemPill(label: 'No items')];
    }
    final shown = order.items.take(3).toList();
    final widgets = <Widget>[
      for (final item in shown)
        _ItemPill(label: '${item.title} ×${item.quantity}'),
    ];
    final remain = order.items.length - shown.length;
    if (remain > 0) {
      widgets.add(_ItemPill(label: '+$remain more'));
    }
    return widgets;
  }

  bool _isDelivering(MarketplaceOrder order) {
    return order.fulfillmentType == MarketplaceOrderFulfillmentType.delivery &&
        order.deliveryStatus == MarketplaceDeliveryStatus.pickedUp &&
        order.status != MarketplaceOrderStatus.completed &&
        order.status != MarketplaceOrderStatus.cancelled;
  }

  String _statusLabel(MarketplaceOrder order) {
    if (order.status == MarketplaceOrderStatus.cancelled) return 'Cancelled';
    if (order.status == MarketplaceOrderStatus.rejected) return 'Rejected';
    if (_isDelivering(order)) return 'On the Way';
    if (order.fulfillmentType == MarketplaceOrderFulfillmentType.delivery &&
        order.deliveryStatus == MarketplaceDeliveryStatus.searchingDriver) {
      return 'Searching Driver';
    }
    if (order.fulfillmentType == MarketplaceOrderFulfillmentType.delivery &&
        order.deliveryStatus == MarketplaceDeliveryStatus.driverNotAvailable) {
      return 'No Driver Nearby';
    }
    return order.status.label;
  }

  Color _statusColorForOrder(MarketplaceOrder order) {
    if (order.status == MarketplaceOrderStatus.cancelled ||
        order.status == MarketplaceOrderStatus.rejected) {
      return const Color(0xFFDC2626);
    }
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

  Widget _buildCompactActionRow({
    required MarketplaceOrder order,
    required bool completed,
    required bool isBusy,
    required bool driverUnavailable,
    required bool canConfirmDelivered,
    required bool canShowPickupQr,
    required bool canShowDeliveryQr,
  }) {
    final compactShape = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(11),
    );
    const compactPadding = EdgeInsets.symmetric(horizontal: 10, vertical: 8);
    const compactLabelStyle = TextStyle(
      fontSize: 12.5,
      fontWeight: FontWeight.w700,
    );

    Widget buildDetailsButton({String label = 'Order Details'}) {
      return OutlinedButton(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: compactPadding,
          shape: compactShape,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: () => _showOrderDetails(order),
        child: Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: compactLabelStyle,
        ),
      );
    }

    Widget buildReorderButton() {
      return FilledButton.tonal(
        style: FilledButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: compactPadding,
          shape: compactShape,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        ),
        onPressed: isBusy ? null : () => _reorder(order),
        child: Text(
          isBusy ? 'Working...' : 'Reorder',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: compactLabelStyle,
        ),
      );
    }

    Widget buildCancelButton() {
      return OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          minimumSize: const Size(0, 40),
          padding: compactPadding,
          shape: compactShape,
          tapTargetSize: MaterialTapTargetSize.shrinkWrap,
          foregroundColor: const Color(0xFFB91C1C),
          side: const BorderSide(color: Color(0xFFFCA5A5)),
        ),
        onPressed: isBusy ? null : () => _cancelOrder(order),
        icon: const Icon(Icons.cancel_outlined, size: 15),
        label: const Text(
          'Cancel Order',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: compactLabelStyle,
        ),
      );
    }

    final rows = <Widget>[];

    // 1. Driver-unavailable recovery actions on one aligned horizontal line
    if (driverUnavailable) {
      rows.add(
        Row(
          children: [
            Expanded(
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: compactPadding,
                  shape: compactShape,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: isBusy ? null : () => _retryDriverSearch(order),
                icon: const Icon(Icons.radar_outlined, size: 15),
                label: const Text(
                  'Retry Driver',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: compactLabelStyle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: OutlinedButton.icon(
                style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: compactPadding,
                  shape: compactShape,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: isBusy ? null : () => _switchToPickup(order),
                icon: const Icon(Icons.storefront_outlined, size: 15),
                label: const Text(
                  'Switch Pickup',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: compactLabelStyle,
                ),
              ),
            ),
          ],
        ),
      );
    }

    // 2. Primary action row aligned horizontally with Order Details
    if (canShowPickupQr || canShowDeliveryQr) {
      rows.add(
        Row(
          children: [
            Expanded(
              flex: 11,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: compactPadding,
                  shape: compactShape,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                  backgroundColor: const Color(0xFF1F7A4D),
                ),
                onPressed: () async {
                  await OrderQrPassSheet.show(
                    context,
                    orderId: order.id,
                    stage: canShowPickupQr
                        ? OrderQrStage.pickupHandoff
                        : OrderQrStage.buyerDelivery,
                    orderCodeHint: _shortOrderCode(order.id),
                  );
                  if (mounted) {
                    await _refresh(silent: true);
                  }
                },
                icon: const Icon(Icons.qr_code_2_rounded, size: 16),
                label: Text(
                  canShowPickupQr ? 'Pickup QR Pass' : 'Delivery QR Pass',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: compactLabelStyle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 9,
              child: buildDetailsButton(),
            ),
          ],
        ),
      );
    } else if (canConfirmDelivered) {
      rows.add(
        Row(
          children: [
            Expanded(
              flex: 11,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: compactPadding,
                  shape: compactShape,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: isBusy ? null : () => _confirmDeliveryReceived(order),
                icon: const Icon(Icons.check_circle_outline, size: 16),
                label: const Text(
                  'Confirm Received',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: compactLabelStyle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 9,
              child: buildDetailsButton(),
            ),
          ],
        ),
      );
    } else if (order.isAwaitingOnlinePayment) {
      rows.add(
        Row(
          children: [
            Expanded(
              flex: 12,
              child: FilledButton.icon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: compactPadding,
                  shape: compactShape,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: isBusy
                    ? null
                    : () async {
                        final paid = await showPayHerePaymentModal(
                          context,
                          orderId: order.id,
                        );
                        if (paid && mounted) {
                          await _refresh();
                        }
                      },
                icon: const Icon(Icons.credit_card_outlined, size: 16),
                label: const Text(
                  'Complete Payment',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: compactLabelStyle,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(flex: 9, child: buildDetailsButton()),
          ],
        ),
      );
    } else if (order.canCancel) {
      rows.add(
        Row(
          children: [
            Expanded(child: buildCancelButton()),
            const SizedBox(width: 8),
            Expanded(child: buildDetailsButton()),
          ],
        ),
      );
    } else if (completed && order.items.isNotEmpty) {
      // Post-order compact 3-column horizontal row: Reorder | Details | Reviews
      rows.add(
        Row(
          children: [
            Expanded(child: buildReorderButton()),
            const SizedBox(width: 6),
            Expanded(child: buildDetailsButton(label: 'Details')),
            const SizedBox(width: 6),
            Expanded(
              child: FilledButton.tonalIcon(
                style: FilledButton.styleFrom(
                  minimumSize: const Size(0, 40),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 8,
                  ),
                  shape: compactShape,
                  tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                ),
                onPressed: isBusy ? null : () => _openWriteReviewSheet(order),
                icon: const Icon(Icons.star_outline_rounded, size: 15),
                label: const Text(
                  'Reviews',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: compactLabelStyle,
                ),
              ),
            ),
          ],
        ),
      );
    } else {
      // Cancelled / rejected / other post-order compact horizontal row
      rows.add(
        Row(
          children: [
            Expanded(child: buildReorderButton()),
            const SizedBox(width: 8),
            Expanded(child: buildDetailsButton()),
          ],
        ),
      );
    }

    if (rows.length == 1) return rows.first;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < rows.length; i++) ...[
          if (i > 0) const SizedBox(height: 8),
          rows[i],
        ],
      ],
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
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
              )
            else
              ..._orders.map((order) {
                final completed = _isCompleted(order.status);
                final isBusy = _busyOrderId == order.id;
                final driverUnavailable =
                    order.fulfillmentType ==
                        MarketplaceOrderFulfillmentType.delivery &&
                    order.deliveryStatus ==
                        MarketplaceDeliveryStatus.driverNotAvailable &&
                    order.status != MarketplaceOrderStatus.cancelled &&
                    order.status != MarketplaceOrderStatus.rejected;
                final canConfirmDelivered =
                    order.deliveryStatus ==
                        MarketplaceDeliveryStatus.delivered &&
                    order.status == MarketplaceOrderStatus.delivered;
                final canShowPickupQr =
                    order.fulfillmentType ==
                        MarketplaceOrderFulfillmentType.pickup &&
                    (order.status == MarketplaceOrderStatus.sellerConfirmed ||
                        order.status == MarketplaceOrderStatus.readyForPickup ||
                        order.status == MarketplaceOrderStatus.accepted);
                final canShowDeliveryQr =
                    order.fulfillmentType ==
                        MarketplaceOrderFulfillmentType.delivery &&
                    order.status == MarketplaceOrderStatus.sellerConfirmed &&
                    (order.deliveryStatus ==
                            MarketplaceDeliveryStatus.pickedUp ||
                        order.deliveryStatus ==
                            MarketplaceDeliveryStatus.assigned);
                final storeAddress = [
                  if (order.sellerStreetAddress != null)
                    order.sellerStreetAddress!,
                  if (order.sellerCity != null) order.sellerCity!,
                ].join(', ');

                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.md),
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
                                CurrencyFormatter.lkr(
                                  order.totalAmount,
                                  decimals: 0,
                                ),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w900,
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
                                  Expanded(
                                    child: Text(
                                      order.sellerStoreRating == null
                                          ? 'From ${order.sellerStoreName}'
                                          : 'From ${order.sellerStoreName}  •  ${order.sellerStoreRating!.toStringAsFixed(1)}★',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  PaymentBadge(
                                    paymentMethod: order.paymentMethod,
                                    paymentStatus: order.paymentStatus,
                                    compact: true,
                                  ),
                                ],
                              ),
                              const SizedBox(height: 4),
                              Text(
                                completed
                                    ? _completedOn(order)
                                    : _placedOn(order.createdAt),
                                style: const TextStyle(
                                  color: Color(0xFF64748B),
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 10),
                              _OrderProgressStepper(order: order),
                              const SizedBox(height: 10),

                              // Store pickup info or driver-unavailable recovery card
                              if (order.fulfillmentType ==
                                      MarketplaceOrderFulfillmentType.pickup &&
                                  (storeAddress.isNotEmpty ||
                                      order.sellerPhone != null)) ...[
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFECFDF5),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFA7F3D0),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'Pickup Location',
                                        style: TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w800,
                                          color: Color(0xFF065F46),
                                        ),
                                      ),
                                      if (storeAddress.isNotEmpty)
                                        Text(
                                          storeAddress,
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                      if (order.sellerPhone != null)
                                        InkWell(
                                          onTap: () => _copyText(
                                            order.sellerPhone!,
                                            'Store phone',
                                          ),
                                          child: Padding(
                                            padding: const EdgeInsets.only(
                                              top: 2,
                                            ),
                                            child: Text(
                                              'Phone: ${order.sellerPhone!} (tap to copy)',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: Color(0xFF1F7A4D),
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                ),
                              ],

                              if (driverUnavailable) ...[
                                Container(
                                  width: double.infinity,
                                  margin: const EdgeInsets.only(bottom: 10),
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFBEB),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFFDE68A),
                                    ),
                                  ),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      const Text(
                                        'No nearby driver accepted yet',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 12,
                                          color: Color(0xFF92400E),
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        storeAddress.isEmpty
                                            ? 'You can retry searching for a courier, switch to self-pickup at ${order.sellerStoreName}, or cancel.'
                                            : 'Retry courier search or switch to pickup at $storeAddress${order.sellerPhone != null ? ' (${order.sellerPhone})' : ''}.',
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF78350F),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],

                              Row(
                                children: [
                                  const Icon(
                                    Icons.shopping_bag_outlined,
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
                              const SizedBox(height: 10),

                              // Compact horizontally aligned action row(s)
                              _buildCompactActionRow(
                                order: order,
                                completed: completed,
                                isBusy: isBusy,
                                driverUnavailable: driverUnavailable,
                                canConfirmDelivered: canConfirmDelivered,
                                canShowPickupQr: canShowPickupQr,
                                canShowDeliveryQr: canShowDeliveryQr,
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
                  color: Color(0xFFDC2626),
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

class _OrderProgressStepper extends StatelessWidget {
  const _OrderProgressStepper({required this.order});

  final MarketplaceOrder order;

  int _activeStepIndex() {
    if (order.status == MarketplaceOrderStatus.completed ||
        order.status == MarketplaceOrderStatus.pickedUp) {
      return 3;
    }
    if (order.status == MarketplaceOrderStatus.delivered) {
      return 3;
    }
    if (order.status == MarketplaceOrderStatus.readyForPickup ||
        order.status == MarketplaceOrderStatus.dispatched ||
        order.deliveryStatus == MarketplaceDeliveryStatus.pickedUp) {
      return 2;
    }
    if (order.status == MarketplaceOrderStatus.accepted ||
        order.status == MarketplaceOrderStatus.sellerConfirmed ||
        order.deliveryStatus == MarketplaceDeliveryStatus.searchingDriver ||
        order.deliveryStatus == MarketplaceDeliveryStatus.assigned ||
        order.deliveryStatus == MarketplaceDeliveryStatus.driverNotAvailable) {
      return 1;
    }
    return 0;
  }

  @override
  Widget build(BuildContext context) {
    if (order.status == MarketplaceOrderStatus.cancelled ||
        order.status == MarketplaceOrderStatus.rejected) {
      final isCancelled = order.status == MarketplaceOrderStatus.cancelled;
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        decoration: BoxDecoration(
          color: const Color(0xFFFEF2F2),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: const Color(0xFFFECACA)),
        ),
        child: Row(
          children: [
            const Icon(
              Icons.cancel_outlined,
              size: 16,
              color: Color(0xFFDC2626),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                isCancelled
                    ? 'Order cancelled - reserved stock has been released.'
                    : (order.rejectionReason != null &&
                            order.rejectionReason!.trim().isNotEmpty
                        ? 'Order rejected: ${order.rejectionReason!.trim()}'
                        : 'Order rejected by seller.'),
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: Color(0xFF991B1B),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final isPickup =
        order.fulfillmentType == MarketplaceOrderFulfillmentType.pickup;
    final steps = <String>[
      'Confirmed',
      isPickup ? 'Preparing' : 'Driver Search',
      isPickup ? 'Ready' : 'On the Way',
      'Completed',
    ];
    final current = _activeStepIndex();

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Row(
            children: List.generate(steps.length * 2 - 1, (index) {
              if (index.isOdd) {
                final leftStep = index ~/ 2;
                final done = leftStep < current;
                return Expanded(
                  child: Container(
                    height: 3,
                    color: done
                        ? const Color(0xFF1F7A4D)
                        : const Color(0xFFCBD5E1),
                  ),
                );
              }
              final stepIdx = index ~/ 2;
              final active = stepIdx <= current;
              return Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: active
                      ? const Color(0xFF1F7A4D)
                      : const Color(0xFFE2E8F0),
                ),
                child: Icon(
                  stepIdx < current || current == 3
                      ? Icons.check_rounded
                      : Icons.circle,
                  size: stepIdx < current || current == 3 ? 14 : 7,
                  color: active ? Colors.white : const Color(0xFF94A3B8),
                ),
              );
            }),
          ),
          const SizedBox(height: 6),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(steps.length, (idx) {
              final active = idx <= current;
              return Expanded(
                child: Text(
                  steps[idx],
                  textAlign: idx == 0
                      ? TextAlign.left
                      : idx == steps.length - 1
                      ? TextAlign.right
                      : TextAlign.center,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: active ? FontWeight.w800 : FontWeight.w600,
                    color: active
                        ? const Color(0xFF0F172A)
                        : const Color(0xFF94A3B8),
                  ),
                ),
              );
            }),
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
          fontWeight: FontWeight.w700,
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
          fontSize: 12,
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
    this.onCopy,
  });

  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onCopy;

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
          if (onCopy != null)
            InkWell(
              onTap: onCopy,
              child: const Padding(
                padding: EdgeInsets.symmetric(horizontal: 4),
                child: Icon(
                  Icons.copy_rounded,
                  size: 15,
                  color: Color(0xFF1F7A4D),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _OrderItemRow extends StatelessWidget {
  const _OrderItemRow({
    required this.title,
    required this.quantity,
    this.unitPrice,
  });

  final String title;
  final int quantity;
  final double? unitPrice;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: const BoxDecoration(
              color: Color(0xFF0F766E),
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                fontWeight: FontWeight.w600,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
          const SizedBox(width: 8),
          if (unitPrice != null && unitPrice! > 0) ...[
            Text(
              CurrencyFormatter.lkr(unitPrice! * quantity, decimals: 0),
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: Color(0xFF475569),
              ),
            ),
            const SizedBox(width: 8),
          ],
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFF1F5F9),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Text(
              '×$quantity',
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 12,
                color: Color(0xFF334155),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
