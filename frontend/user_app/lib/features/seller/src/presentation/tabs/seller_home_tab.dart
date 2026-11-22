import 'dart:math';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

import '../../../../../core/ui/app_spacing.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerHomeTab extends StatefulWidget {
  const SellerHomeTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  State<SellerHomeTab> createState() => _SellerHomeTabState();
}

class _SellerHomeTabState extends State<SellerHomeTab> {
  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail =
        clean.isEmpty ? '0000' : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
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
                  onPressed: () async {
                    final customText = textController.text.trim();
                    final reason = isOther
                        ? (customText.isNotEmpty
                            ? customText
                            : 'Order rejected by seller')
                        : (customText.isNotEmpty ? customText : selectedReason);
                    Navigator.of(dialogCtx).pop();
                    final ok = await widget.store.updateOrderStatus(
                      order.id,
                      SellerOrderStatus.rejected,
                      reason: reason,
                    );
                    if (ok && mounted) {
                      ScaffoldMessenger.of(this.context).showSnackBar(
                        SnackBar(
                          content: Text(
                            'Order ${_shortOrderCode(order.id)} declined',
                          ),
                          behavior: SnackBarBehavior.floating,
                        ),
                      );
                    }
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

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: widget.store,
        builder: (context, _) {
          final store = widget.store;
          final stats = store.stats;
          final allOrders = store.recentOrders;

          final pendingOrders = allOrders
              .where(
                (o) =>
                    o.status == SellerOrderStatus.pending ||
                    o.status == SellerOrderStatus.pendingSellerConfirmation,
              )
              .toList();

          final nonPendingOrders = allOrders
              .where(
                (o) =>
                    o.status != SellerOrderStatus.pending &&
                    o.status != SellerOrderStatus.pendingSellerConfirmation,
              )
              .take(2)
              .toList();

          final spoilageSuggestions = store.mlSuggestions
              .where((s) => s.kindSafe == SellerMlSuggestionKind.spoilage)
              .take(3)
              .toList();
          final surplusSuggestions = store.mlSuggestions
              .where((s) => s.kindSafe == SellerMlSuggestionKind.surplus)
              .take(3)
              .toList();
          final infoSuggestions = store.mlSuggestions
              .where((s) => s.kindSafe == SellerMlSuggestionKind.info)
              .take(1)
              .toList();

          // Dynamically compute total units/kg saved from waste from completed/confirmed orders
          final rescuedUnits = store.orders
              .where(
                (o) =>
                    o.status == SellerOrderStatus.pickedUp ||
                    o.status == SellerOrderStatus.completed ||
                    o.status == SellerOrderStatus.sellerConfirmed,
              )
              .fold<double>(
                0.0,
                (sum, o) =>
                    sum +
                    o.items.fold<double>(
                      0.0,
                      (iSum, i) => iSum + i.quantity,
                    ),
              );

          return RefreshIndicator(
            onRefresh: store.load,
            child: ListView(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              children: [
                if (store.errorMessage != null) ...[
                  Container(
                    margin: const EdgeInsets.only(bottom: AppSpacing.sm),
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFEF2F2),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFECACA)),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.error_outline,
                          size: 18,
                          color: Color(0xFFDC2626),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            store.errorMessage!,
                            style: const TextStyle(
                              color: Color(0xFF991B1B),
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        IconButton(
                          visualDensity: VisualDensity.compact,
                          padding: EdgeInsets.zero,
                          constraints: const BoxConstraints(),
                          icon: const Icon(
                            Icons.close,
                            size: 16,
                            color: Color(0xFF991B1B),
                          ),
                          onPressed: store.clearError,
                        ),
                      ],
                    ),
                  ),
                ],

                // 1. Date & Store Status Header
                _SellerHeader(
                  statusLabel: stats.storeStatusLabel,
                ),
                const SizedBox(height: 12),

                // 2. Hero Performance Card
                _HeroPerformanceCard(
                  stats: stats,
                  rescuedUnits: rescuedUnits,
                ),
                const SizedBox(height: 16),

                // 3. Urgent Action Tray (Pending Orders requiring seller confirmation)
                if (pendingOrders.isNotEmpty) ...[
                  _UrgentIncomingOrdersCard(
                    orders: pendingOrders,
                    store: store,
                    onReject: (order) => _showRejectOrderDialog(context, order),
                  ),
                  const SizedBox(height: 16),
                ],

                // 4. Produce Health & Action Items (Human-centered Smart Inventory Insights)
                _ProduceHealthSection(
                  spoilageList: spoilageSuggestions,
                  surplusList: surplusSuggestions,
                  infoList: infoSuggestions,
                  isLoading: store.mlLoading,
                  errorMessage: store.mlErrorMessage,
                  onRefresh: store.refreshMlSuggestions,
                ),
                const SizedBox(height: 20),

                // 5. Recent Customer Orders Activity Feed
                _RecentActivitySection(orders: nonPendingOrders),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Subcomponents & Design System Widgets
// ─────────────────────────────────────────────────────────────────────────────

class _SellerHeader extends StatelessWidget {
  const _SellerHeader({
    required this.statusLabel,
  });

  final String statusLabel;

  String _formattedDate() {
    final now = DateTime.now();
    const days = [
      'Monday',
      'Tuesday',
      'Wednesday',
      'Thursday',
      'Friday',
      'Saturday',
      'Sunday',
    ];
    const months = [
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
    return '${days[now.weekday - 1]}, ${now.day} ${months[now.month - 1]}';
  }

  @override
  Widget build(BuildContext context) {
    final isLive = statusLabel.toLowerCase() == 'active';
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Text(
            _formattedDate(),
            style: const TextStyle(
              fontSize: 13.5,
              color: Color(0xFF475569),
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            color: isLive ? const Color(0xFFEAF6EE) : const Color(0xFFFFFBEB),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: isLive ? const Color(0xFF86EFAC) : const Color(0xFFFCD34D),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: isLive
                      ? const Color(0xFF16A34A)
                      : const Color(0xFFD97706),
                ),
              ),
              const SizedBox(width: 6),
              Text(
                isLive ? 'Live • Active' : statusLabel,
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  color: isLive
                      ? const Color(0xFF166534)
                      : const Color(0xFF92400E),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

class _HeroPerformanceCard extends StatelessWidget {
  const _HeroPerformanceCard({
    required this.stats,
    required this.rescuedUnits,
  });

  final SellerDashboardStats stats;
  final double rescuedUnits;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFFEAF6EE), // Surplify soft botanical mint
            Color(0xFFDDF4E6), // AppTheme navigation indicator leaf tint
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: const Color(0xFFB7E4C7), width: 1.2),
        boxShadow: const [
          BoxShadow(
            color: Color(0x141F7A4D),
            blurRadius: 18,
            offset: Offset(0, 8),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F7A4D).withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.payments_outlined,
                      color: Color(0xFF1F7A4D),
                      size: 16,
                    ),
                  ),
                  const SizedBox(width: 8),
                  const Text(
                    'Total Store Revenue',
                    style: TextStyle(
                      color: Color(0xFF14532D),
                      fontSize: 13.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.2,
                    ),
                  ),
                ],
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFB7E4C7)),
                ),
                child: const Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.trending_up, color: Color(0xFF1F7A4D), size: 14),
                    SizedBox(width: 4),
                    Text(
                      'All-Time',
                      style: TextStyle(
                        color: Color(0xFF1F7A4D),
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'LKR ${stats.totalRevenue.toStringAsFixed(0)}',
            style: GoogleFonts.inter(
              fontSize: 30,
              fontWeight: FontWeight.w900,
              color: const Color(0xFF0F172A),
              letterSpacing: -0.6,
            ),
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              const Icon(
                Icons.eco_outlined,
                color: Color(0xFF1F7A4D),
                size: 15,
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  rescuedUnits > 0
                      ? '${rescuedUnits % 1 == 0 ? rescuedUnits.toInt() : rescuedUnits.toStringAsFixed(1)} units produce saved from waste'
                      : '${stats.activeProducts} active produce lots listed',
                  style: const TextStyle(
                    color: Color(0xFF166534),
                    fontSize: 12.5,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.94),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFDCE7DF)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _HeroKpiItem(
                  icon: Icons.receipt_long_outlined,
                  value: '${stats.totalOrders}',
                  label: 'Orders',
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: const Color(0xFFE2E8F0),
                ),
                _HeroKpiItem(
                  icon: Icons.inventory_2_outlined,
                  value: '${stats.activeProducts}',
                  label: 'Active Lots',
                ),
                Container(
                  width: 1,
                  height: 28,
                  color: const Color(0xFFE2E8F0),
                ),
                _HeroKpiItem(
                  icon: Icons.warning_amber_rounded,
                  value: '${stats.lowStockProducts}',
                  label: 'Low Stock',
                  isAlert: stats.lowStockProducts > 0,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _HeroKpiItem extends StatelessWidget {
  const _HeroKpiItem({
    required this.icon,
    required this.value,
    required this.label,
    this.isAlert = false,
  });

  final IconData icon;
  final String value;
  final String label;
  final bool isAlert;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 15,
              color:
                  isAlert ? const Color(0xFFDC2626) : const Color(0xFF1F7A4D),
            ),
            const SizedBox(width: 5),
            Text(
              value,
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w800,
                color: isAlert
                    ? const Color(0xFFDC2626)
                    : const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w600,
            color: isAlert ? const Color(0xFFB91C1C) : const Color(0xFF475569),
          ),
        ),
      ],
    );
  }
}

class _UrgentIncomingOrdersCard extends StatelessWidget {
  const _UrgentIncomingOrdersCard({
    required this.orders,
    required this.store,
    required this.onReject,
  });

  final List<SellerOrder> orders;
  final SellerDashboardStore store;
  final void Function(SellerOrder order) onReject;

  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail =
        clean.isEmpty ? '0000' : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFFFFBEB),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFFCD34D)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x12D97706),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFD97706),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.notifications_active_outlined,
                  color: Colors.white,
                  size: 16,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  '${orders.length} Order${orders.length > 1 ? 's' : ''} Require Confirmation',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: Color(0xFF92400E),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'Awaiting Action',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 10,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...orders.take(2).map((order) {
            final isUpdating = store.isUpdatingOrder(order.id);
            final itemsDesc = order.items.isEmpty
                ? '${order.itemCount} item(s)'
                : order.items
                    .map((i) => '${i.title} x${i.quantity}')
                    .join(', ');
            final buyer =
                order.buyerName.isEmpty ? 'Customer' : order.buyerName;

            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: const Color(0xFFFDE68A)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        _shortOrderCode(order.id),
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '• $buyer',
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                          fontSize: 13,
                        ),
                      ),
                      const Spacer(),
                      Text(
                        'LKR ${order.totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    itemsDesc,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Color(0xFF64748B),
                      fontSize: 12,
                    ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FilledButton.icon(
                          style: FilledButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            backgroundColor: const Color(0xFF16A34A),
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: isUpdating
                              ? null
                              : () async {
                                  final messenger =
                                      ScaffoldMessenger.of(context);
                                  final ok = await store.updateOrderStatus(
                                    order.id,
                                    SellerOrderStatus.sellerConfirmed,
                                  );
                                  if (ok) {
                                    messenger.showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          'Order ${_shortOrderCode(order.id)} confirmed',
                                        ),
                                        behavior: SnackBarBehavior.floating,
                                      ),
                                    );
                                  }
                                },
                          icon: isUpdating
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.check_circle_outline,
                                  size: 16,
                                ),
                          label: Text(
                            isUpdating ? 'Confirming...' : 'Accept Order',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 9),
                            side: const BorderSide(color: Color(0xFFFCA5A5)),
                            foregroundColor: const Color(0xFFDC2626),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10),
                            ),
                          ),
                          onPressed: isUpdating ? null : () => onReject(order),
                          icon: const Icon(Icons.cancel_outlined, size: 16),
                          label: const Text(
                            'Decline',
                            style: TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            );
          }),
          if (orders.length > 2)
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                '+${orders.length - 2} more pending in Orders tab',
                style: const TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                  color: Color(0xFF92400E),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ProduceHealthSection extends StatelessWidget {
  const _ProduceHealthSection({
    required this.spoilageList,
    required this.surplusList,
    required this.infoList,
    required this.isLoading,
    required this.errorMessage,
    required this.onRefresh,
  });

  final List<SellerMlSuggestion> spoilageList;
  final List<SellerMlSuggestion> surplusList;
  final List<SellerMlSuggestion> infoList;
  final bool isLoading;
  final String? errorMessage;
  final VoidCallback onRefresh;

  @override
  Widget build(BuildContext context) {
    final hasSuggestions =
        spoilageList.isNotEmpty || surplusList.isNotEmpty || infoList.isNotEmpty;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            const Icon(
              Icons.health_and_safety_outlined,
              size: 20,
              color: Color(0xFF0F766E),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Produce Health & Actions',
                    style: GoogleFonts.inter(
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF0F172A),
                    ),
                  ),
                  const Text(
                    'Smart recommendations to clear stock before expiry',
                    style: TextStyle(fontSize: 12, color: Color(0xFF64748B)),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: isLoading ? null : onRefresh,
              tooltip: 'Refresh Produce Insights',
              icon: isLoading
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Color(0xFF0F766E),
                      ),
                    )
                  : const Icon(
                      Icons.refresh_rounded,
                      size: 20,
                      color: Color(0xFF0F766E),
                    ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        if (errorMessage != null)
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFFDE68A)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.info_outline,
                  size: 18,
                  color: Color(0xFFB45309),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    errorMessage!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          )
        else if (!hasSuggestions)
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.check_circle_outline_rounded,
                  color: Color(0xFF16A34A),
                  size: 26,
                ),
                SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'All Produce Lots Healthy',
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF15803D),
                        ),
                      ),
                      SizedBox(height: 2),
                      Text(
                        'No spoilage risks or surplus backlogs detected for your store.',
                        style: TextStyle(
                          fontSize: 12,
                          color: Color(0xFF166534),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          )
        else ...[
          if (spoilageList.isNotEmpty) ...[
            ...spoilageList.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ProduceHealthCard(
                  suggestion: s,
                  accentColor: const Color(0xFFDC2626),
                  bgColor: const Color(0xFFFEF2F2),
                  borderColor: const Color(0xFFFECACA),
                  badgeLabel: 'Freshness Risk',
                  badgeIcon: Icons.warning_amber_rounded,
                ),
              ),
            ),
          ],
          if (surplusList.isNotEmpty) ...[
            ...surplusList.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ProduceHealthCard(
                  suggestion: s,
                  accentColor: const Color(0xFF2563EB),
                  bgColor: const Color(0xFFEFF6FF),
                  borderColor: const Color(0xFFBFDBFE),
                  badgeLabel: 'Surplus Stock',
                  badgeIcon: Icons.inventory_2_outlined,
                ),
              ),
            ),
          ],
          if (infoList.isNotEmpty &&
              spoilageList.isEmpty &&
              surplusList.isEmpty) ...[
            ...infoList.map(
              (s) => Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: _ProduceHealthCard(
                  suggestion: s,
                  accentColor: const Color(0xFF0F766E),
                  bgColor: const Color(0xFFF0FDFA),
                  borderColor: const Color(0xFF99F6E4),
                  badgeLabel: 'Monitoring Update',
                  badgeIcon: Icons.insights_outlined,
                ),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _ProduceHealthCard extends StatelessWidget {
  const _ProduceHealthCard({
    required this.suggestion,
    required this.accentColor,
    required this.bgColor,
    required this.borderColor,
    required this.badgeLabel,
    required this.badgeIcon,
  });

  final SellerMlSuggestion suggestion;
  final Color accentColor;
  final Color bgColor;
  final Color borderColor;
  final String badgeLabel;
  final IconData badgeIcon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: borderColor),
        boxShadow: const [
          BoxShadow(
            color: Color(0x060F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _ProductThumb(url: suggestion.productImageUrl),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        suggestion.includeProductName
                            ? suggestion.productName
                            : suggestion.title,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: bgColor,
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(badgeIcon, size: 12, color: accentColor),
                          const SizedBox(width: 4),
                          Text(
                            badgeLabel,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: accentColor,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  suggestion.includeProductName
                      ? suggestion.title
                      : suggestion.message,
                  style: const TextStyle(
                    fontSize: 12,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.bolt,
                        size: 14,
                        color: Color(0xFFD97706),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        'Action: ${suggestion.action}',
                        style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF1E293B),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _ProductThumb extends StatelessWidget {
  const _ProductThumb({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final hasImage = url != null && url!.trim().isNotEmpty;
    return Container(
      width: 48,
      height: 48,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(10),
        color: const Color(0xFFE2E8F0),
        image: hasImage
            ? DecorationImage(
                image: NetworkImage(url!.trim()),
                fit: BoxFit.cover,
              )
            : null,
      ),
      child: hasImage
          ? null
          : const Icon(
              Icons.image_outlined,
              size: 18,
              color: Color(0xFF64748B),
            ),
    );
  }
}

class _RecentActivitySection extends StatelessWidget {
  const _RecentActivitySection({
    required this.orders,
  });

  final List<SellerOrder> orders;

  String _initials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts[0].isEmpty) return 'CU';
    if (parts.length == 1) {
      return parts[0].substring(0, min(2, parts[0].length)).toUpperCase();
    }
    return (parts[0][0] + parts[1][0]).toUpperCase();
  }

  String _shortCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail =
        clean.isEmpty ? '0000' : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
  }

  Widget _buildStatusPill(SellerOrderStatus status) {
    Color bg;
    Color fg;
    switch (status) {
      case SellerOrderStatus.completed:
      case SellerOrderStatus.pickedUp:
      case SellerOrderStatus.delivered:
        bg = const Color(0xFFDCFCE7);
        fg = const Color(0xFF15803D);
        break;
      case SellerOrderStatus.accepted:
      case SellerOrderStatus.sellerConfirmed:
      case SellerOrderStatus.dispatched:
        bg = const Color(0xFFE0E7FF);
        fg = const Color(0xFF3730A3);
        break;
      case SellerOrderStatus.readyForPickup:
        bg = const Color(0xFFFEF3C7);
        fg = const Color(0xFFB45309);
        break;
      case SellerOrderStatus.rejected:
        bg = const Color(0xFFFEE2E2);
        fg = const Color(0xFFB91C1C);
        break;
      case SellerOrderStatus.cancelled:
        bg = const Color(0xFFF1F5F9);
        fg = const Color(0xFF475569);
        break;
      case SellerOrderStatus.pending:
      case SellerOrderStatus.pendingSellerConfirmation:
        bg = const Color(0xFFFFFBEB);
        fg = const Color(0xFFD97706);
        break;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Text(
        status.label,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w700,
          color: fg,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final topOrders = orders.take(2).toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'Recent Customer Activity',
              style: GoogleFonts.inter(
                fontSize: 17,
                fontWeight: FontWeight.w700,
                color: const Color(0xFF0F172A),
              ),
            ),
            if (topOrders.isNotEmpty)
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6EE),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  'Top ${topOrders.length}',
                  style: const TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1F7A4D),
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 12),
        if (topOrders.isEmpty)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE2E8F0)),
            ),
            child: const Center(
              child: Column(
                children: [
                  Icon(
                    Icons.receipt_long_outlined,
                    size: 32,
                    color: Color(0xFF94A3B8),
                  ),
                  SizedBox(height: 8),
                  Text(
                    'No customer orders placed yet',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF475569),
                    ),
                  ),
                  SizedBox(height: 2),
                  Text(
                    'Customer purchases will appear here in real time.',
                    style: TextStyle(fontSize: 12, color: Color(0xFF94A3B8)),
                  ),
                ],
              ),
            ),
          )
        else
          ...topOrders.map(
            (order) {
              final buyer =
                  order.buyerName.isEmpty ? 'Customer' : order.buyerName;
              final itemsSummary = order.items.isEmpty
                  ? '${order.itemCount} items'
                  : order.items.map((i) => i.title).take(2).join(', ');

              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.symmetric(
                  horizontal: 14,
                  vertical: 12,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x040F172A),
                      blurRadius: 6,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 19,
                      backgroundColor: const Color(0xFFF1F5F9),
                      child: Text(
                        _initials(buyer),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Text(
                                buyer,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _shortCode(order.id),
                                style: const TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF94A3B8),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            itemsSummary,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 12,
                              color: Color(0xFF64748B),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(
                          'LKR ${order.totalAmount.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 3),
                        _buildStatusPill(order.status),
                      ],
                    ),
                  ],
                ),
              );
            },
          ),
      ],
    );
  }
}
