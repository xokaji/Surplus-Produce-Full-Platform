import 'package:flutter/material.dart';

import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

enum _InventoryFilter { all, lowStock, expiring, highDemand, mediumDemand, lowDemand }

class SellerInventoryTab extends StatefulWidget {
  const SellerInventoryTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  State<SellerInventoryTab> createState() => _SellerInventoryTabState();
}

class _SellerInventoryTabState extends State<SellerInventoryTab> {
  _InventoryFilter _filter = _InventoryFilter.all;
  final Set<String> _updatingProductIds = <String>{};

  SellerDashboardStore get _store => widget.store;

  Future<void> _handleRefresh() async {
    await _store.refreshProducts();
    await _store.refreshDemandSuggestions();
  }

  Future<void> _stepStock(SellerProduct product, int delta) async {
    final nextStock = product.stock + delta;
    if (nextStock < 0 || _updatingProductIds.contains(product.id)) return;
    setState(() => _updatingProductIds.add(product.id));
    final ok = await _store.updateStock(product, nextStock);
    if (!mounted) return;
    setState(() => _updatingProductIds.remove(product.id));
    if (!ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(_store.errorMessage ?? 'Could not update stock.'),
        ),
      );
    }
  }

  Future<void> _openDirectStockDialog(SellerProduct product) async {
    final controller = TextEditingController(text: '${product.stock}');
    final parsed = await showDialog<int>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Update Stock'),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Available units (${product.name})',
            border: const OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFF1F7A4D),
            ),
            onPressed: () {
              final value = int.tryParse(controller.text.trim());
              if (value != null && value >= 0) {
                Navigator.of(dialogContext).pop(value);
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (parsed == null || parsed == product.stock || !mounted) return;
    setState(() => _updatingProductIds.add(product.id));
    final ok = await _store.updateStock(product, parsed);
    if (!mounted) return;
    setState(() => _updatingProductIds.remove(product.id));
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Updated ${product.name} stock to $parsed units.'
              : (_store.errorMessage ?? 'Could not update stock.'),
        ),
      ),
    );
  }

  Future<void> _openQuickPriceSheet(
    SellerProduct product,
    SellerDemandSuggestion? suggestion,
  ) async {
    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _QuickPriceSheet(
        store: _store,
        product: product,
        suggestion: suggestion,
      ),
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Updated price for ${product.name}.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: _store,
        builder: (context, _) {
          final active = _store.activeProducts;
          final suggestionById = <String, SellerDemandSuggestion>{
            for (final s in _store.demandSuggestions) s.productId: s,
          };

          final totalUnits = active.fold<int>(0, (sum, p) => sum + p.stock);
          final lowStockCount = active.where((p) => p.stock <= 5).length;
          final expiringCount = active.where((p) {
            final days = _store.daysUntilExpiry(p);
            return days != null && days <= 2;
          }).length;

          final highDemandCount = active.where((p) {
            final s = suggestionById[p.id];
            return s != null && s.demandOutlook.toLowerCase() == 'high';
          }).length;
          final mediumDemandCount = active.where((p) {
            final s = suggestionById[p.id];
            return s != null && s.demandOutlook.toLowerCase() == 'medium';
          }).length;
          final lowDemandCount = active.where((p) {
            final s = suggestionById[p.id];
            return s != null && s.demandOutlook.toLowerCase() == 'low';
          }).length;

          final hasAiData = suggestionById.isNotEmpty;

          // Auto-reset AI filter if AI data is not currently loaded.
          var effectiveFilter = _filter;
          if (!hasAiData &&
              (effectiveFilter == _InventoryFilter.highDemand ||
                  effectiveFilter == _InventoryFilter.mediumDemand ||
                  effectiveFilter == _InventoryFilter.lowDemand)) {
            effectiveFilter = _InventoryFilter.all;
          }

          final filtered = active.where((p) {
            final days = _store.daysUntilExpiry(p);
            final outlook =
                suggestionById[p.id]?.demandOutlook.toLowerCase() ?? '';
            switch (effectiveFilter) {
              case _InventoryFilter.all:
                return true;
              case _InventoryFilter.lowStock:
                return p.stock <= 5;
              case _InventoryFilter.expiring:
                return days != null && days <= 2;
              case _InventoryFilter.highDemand:
                return outlook == 'high';
              case _InventoryFilter.mediumDemand:
                return outlook == 'medium';
              case _InventoryFilter.lowDemand:
                return outlook == 'low';
            }
          }).toList()
            ..sort((a, b) {
              // Prioritize urgent items first: Expiring <=2d, then Low Stock <=5, then High Demand.
              final aDays = _store.daysUntilExpiry(a) ?? 999;
              final bDays = _store.daysUntilExpiry(b) ?? 999;
              final aUrgency = _urgencyScore(a, aDays, suggestionById[a.id]);
              final bUrgency = _urgencyScore(b, bDays, suggestionById[b.id]);
              if (aUrgency != bUrgency) return bUrgency.compareTo(aUrgency);
              return a.stock.compareTo(b.stock);
            });

          return RefreshIndicator(
            onRefresh: _handleRefresh,
            child: ListView(
              padding: pagePadding(context),
              children: [
                // 1. SUBTITLE WITH INLINE REFRESH AI ACTION
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Expanded(
                      child: Text(
                        'Live stock levels + AI pricing guidance',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Material(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: _store.demandLoading
                            ? null
                            : _store.refreshDemandSuggestions,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (_store.demandLoading)
                                const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF0F766E),
                                  ),
                                )
                              else
                                const Icon(
                                  Icons.autorenew_rounded,
                                  size: 16,
                                  color: Color(0xFF0F766E),
                                ),
                              const SizedBox(width: 5),
                              const Text(
                                'Refresh AI',
                                style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F766E),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. 3-KPI LIVE INVENTORY HEALTH STRIP
                Row(
                  children: [
                    Expanded(
                      child: _InventoryKpiCard(
                        label: 'IN STOCK',
                        value: '$totalUnits',
                        subtitle: '${active.length} active SKUs',
                        bgColor: Colors.white,
                        borderColor: const Color(0xFFE2E8F0),
                        labelColor: const Color(0xFF64748B),
                        valueColor: const Color(0xFF0F172A),
                        subtitleColor: const Color(0xFF15803D),
                        selected: effectiveFilter == _InventoryFilter.all,
                        onTap: () =>
                            setState(() => _filter = _InventoryFilter.all),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _InventoryKpiCard(
                        label: 'LOW STOCK',
                        value: '$lowStockCount',
                        subtitle: '<= 5 units',
                        bgColor: const Color(0xFFFFFBEB),
                        borderColor: const Color(0xFFFDE68A),
                        labelColor: const Color(0xFF92400E),
                        valueColor: const Color(0xFF78350F),
                        subtitleColor: const Color(0xFFB45309),
                        selected: effectiveFilter == _InventoryFilter.lowStock,
                        onTap: () => setState(
                          () => _filter = effectiveFilter == _InventoryFilter.lowStock
                              ? _InventoryFilter.all
                              : _InventoryFilter.lowStock,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: _InventoryKpiCard(
                        label: 'EXPIRING',
                        value: '$expiringCount',
                        subtitle: 'Within 48h',
                        bgColor: const Color(0xFFFFF1F2),
                        borderColor: const Color(0xFFFECDD3),
                        labelColor: const Color(0xFF9F1239),
                        valueColor: const Color(0xFF881337),
                        subtitleColor: const Color(0xFFBE123C),
                        selected: effectiveFilter == _InventoryFilter.expiring,
                        onTap: () => setState(
                          () => _filter = effectiveFilter == _InventoryFilter.expiring
                              ? _InventoryFilter.all
                              : _InventoryFilter.expiring,
                        ),
                      ),
                    ),
                  ],
                ),

                // 3. GRACEFUL AI OFFLINE / LOADING STATUS STRIP (NEVER BLOCKS LIVE STOCK)
                if (_store.demandErrorMessage != null && !hasAiData) ...[
                  const SizedBox(height: AppSpacing.sm),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      children: [
                        Icon(
                          Icons.info_outline_rounded,
                          size: 16,
                          color: Color(0xFFB45309),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'AI outlook offline — live stock & price controls remain active.',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const SizedBox(height: AppSpacing.sm + 2),

                // 4. INTERACTIVE FILTER CHIPS
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _FilterPill(
                        label: 'All',
                        count: active.length,
                        selected: effectiveFilter == _InventoryFilter.all,
                        activeColor: const Color(0xFF1F7A4D),
                        onTap: () =>
                            setState(() => _filter = _InventoryFilter.all),
                      ),
                      const SizedBox(width: 6),
                      _FilterPill(
                        label: 'Low Stock',
                        count: lowStockCount,
                        selected: effectiveFilter == _InventoryFilter.lowStock,
                        activeColor: const Color(0xFFD97706),
                        onTap: () =>
                            setState(() => _filter = _InventoryFilter.lowStock),
                      ),
                      const SizedBox(width: 6),
                      _FilterPill(
                        label: 'Expiring',
                        count: expiringCount,
                        selected: effectiveFilter == _InventoryFilter.expiring,
                        activeColor: const Color(0xFFE11D48),
                        onTap: () =>
                            setState(() => _filter = _InventoryFilter.expiring),
                      ),
                      if (hasAiData) ...[
                        const SizedBox(width: 6),
                        _FilterPill(
                          label: 'High Demand',
                          count: highDemandCount,
                          selected:
                              effectiveFilter == _InventoryFilter.highDemand,
                          activeColor: const Color(0xFF15803D),
                          onTap: () => setState(
                            () => _filter = _InventoryFilter.highDemand,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _FilterPill(
                          label: 'Medium',
                          count: mediumDemandCount,
                          selected:
                              effectiveFilter == _InventoryFilter.mediumDemand,
                          activeColor: const Color(0xFF1D4ED8),
                          onTap: () => setState(
                            () => _filter = _InventoryFilter.mediumDemand,
                          ),
                        ),
                        const SizedBox(width: 6),
                        _FilterPill(
                          label: 'Low Demand',
                          count: lowDemandCount,
                          selected:
                              effectiveFilter == _InventoryFilter.lowDemand,
                          activeColor: const Color(0xFFB45309),
                          onTap: () => setState(
                            () => _filter = _InventoryFilter.lowDemand,
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // 5. FUSED SMART INVENTORY CARDS
                if (_store.loading && active.isEmpty)
                  const PremiumSurfaceCard(
                    child: LinearProgressIndicator(minHeight: 2),
                  )
                else if (active.isEmpty)
                  const _InventoryEmptyCard(
                    icon: Icons.warehouse_outlined,
                    title: 'No Active Inventory Yet',
                    message:
                        'Add surplus produce in the Products tab to track stock health, expiry dates, and AI demand signals here.',
                  )
                else if (filtered.isEmpty)
                  _InventoryEmptyCard(
                    icon: Icons.filter_list_off_rounded,
                    title: 'No Matching Products',
                    message:
                        'None of your active listings match this filter right now.',
                    actionLabel: 'Show All Products',
                    onAction: () =>
                        setState(() => _filter = _InventoryFilter.all),
                  )
                else
                  ...filtered.map(
                    (product) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                      child: _SmartInventoryCard(
                        product: product,
                        suggestion: suggestionById[product.id],
                        daysUntilExpiry: _store.daysUntilExpiry(product),
                        busy: _updatingProductIds.contains(product.id),
                        onDecrement: () => _stepStock(product, -1),
                        onIncrement: () => _stepStock(product, 1),
                        onTapStockNumber: () => _openDirectStockDialog(product),
                        onAdjustPrice: () => _openQuickPriceSheet(
                          product,
                          suggestionById[product.id],
                        ),
                      ),
                    ),
                  ),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  int _urgencyScore(
    SellerProduct product,
    int daysLeft,
    SellerDemandSuggestion? suggestion,
  ) {
    var score = 0;
    if (daysLeft <= 1) {
      score += 50;
    } else if (daysLeft <= 2) {
      score += 30;
    }
    if (product.stock == 0) {
      score += 40;
    } else if (product.stock <= 5) {
      score += 25;
    }
    if (suggestion?.demandOutlook.toLowerCase() == 'high') {
      score += 15;
    }
    return score;
  }
}

class _InventoryKpiCard extends StatelessWidget {
  const _InventoryKpiCard({
    required this.label,
    required this.value,
    required this.subtitle,
    required this.bgColor,
    required this.borderColor,
    required this.labelColor,
    required this.valueColor,
    required this.subtitleColor,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final String value;
  final String subtitle;
  final Color bgColor;
  final Color borderColor;
  final Color labelColor;
  final Color valueColor;
  final Color subtitleColor;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: bgColor,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: selected ? valueColor.withValues(alpha: 0.45) : borderColor,
              width: selected ? 1.5 : 1.0,
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  color: labelColor,
                  letterSpacing: 0.3,
                ),
              ),
              const SizedBox(height: 3),
              Text(
                value,
                style: TextStyle(
                  fontSize: 19,
                  fontWeight: FontWeight.w800,
                  color: valueColor,
                ),
              ),
              const SizedBox(height: 1),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 10.5,
                  fontWeight: FontWeight.w600,
                  color: subtitleColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _FilterPill extends StatelessWidget {
  const _FilterPill({
    required this.label,
    required this.count,
    required this.selected,
    required this.activeColor,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final Color activeColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? activeColor : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 6),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected ? activeColor : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            '$label ($count)',
            style: TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}

class _SmartInventoryCard extends StatelessWidget {
  const _SmartInventoryCard({
    required this.product,
    required this.suggestion,
    required this.daysUntilExpiry,
    required this.busy,
    required this.onDecrement,
    required this.onIncrement,
    required this.onTapStockNumber,
    required this.onAdjustPrice,
  });

  final SellerProduct product;
  final SellerDemandSuggestion? suggestion;
  final int? daysUntilExpiry;
  final bool busy;
  final VoidCallback onDecrement;
  final VoidCallback onIncrement;
  final VoidCallback onTapStockNumber;
  final VoidCallback onAdjustPrice;

  int? _parsedTargetUnits(String? rawTarget) {
    if (rawTarget == null) return null;
    final match = RegExp(r'\d+').firstMatch(rawTarget);
    if (match == null) return null;
    return int.tryParse(match.group(0)!);
  }

  @override
  Widget build(BuildContext context) {
    final isLowStock = product.stock <= 5;
    final isExpiringSoon = daysUntilExpiry != null && daysUntilExpiry! <= 2;
    final outlook = suggestion?.demandOutlook.toLowerCase();
    final targetUnits = _parsedTargetUnits(suggestion?.stockTarget) ?? 12;
    final stockProgress =
        (product.stock / (targetUnits <= 0 ? 1 : targetUnits)).clamp(0.0, 1.0);

    final Color barColor = product.stock == 0
        ? const Color(0xFFDC2626)
        : isLowStock
        ? const Color(0xFFD97706)
        : const Color(0xFF16A34A);

    final Color demandBg;
    final Color demandText;
    final Color demandBorder;
    if (outlook == 'high') {
      demandBg = const Color(0xFFECFDF5);
      demandText = const Color(0xFF15803D);
      demandBorder = const Color(0xFFA7F3D0);
    } else if (outlook == 'low') {
      demandBg = const Color(0xFFFFFBEB);
      demandText = const Color(0xFFB45309);
      demandBorder = const Color(0xFFFDE68A);
    } else {
      demandBg = const Color(0xFFEEF2FF);
      demandText = const Color(0xFF1D4ED8);
      demandBorder = const Color(0xFFC7D2FE);
    }

    final String expiryLabel;
    if (daysUntilExpiry == null) {
      expiryLabel = 'No expiry';
    } else if (daysUntilExpiry! <= 0) {
      expiryLabel = 'Expires today';
    } else if (daysUntilExpiry == 1) {
      expiryLabel = '1d left';
    } else if (daysUntilExpiry! <= 2) {
      expiryLabel = '${daysUntilExpiry}d left';
    } else {
      expiryLabel = '${daysUntilExpiry}d fresh';
    }

    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: isExpiringSoon
              ? const Color(0xFFFDA4AF)
              : isLowStock
              ? const Color(0xFFFCD34D)
              : const Color(0xFFE2E8F0),
        ),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A0F172A),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Top row: Thumbnail, Name, Category, Demand & Expiry pills
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _ProductThumb(url: product.imageUrl),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            product.name,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 14.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: isExpiringSoon
                                ? const Color(0xFFFFF1F2)
                                : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(999),
                            border: isExpiringSoon
                                ? Border.all(color: const Color(0xFFFECDD3))
                                : null,
                          ),
                          child: Text(
                            expiryLabel,
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: isExpiringSoon
                                  ? const Color(0xFFBE123C)
                                  : const Color(0xFF475569),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          product.category,
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w500,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        if (suggestion != null)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: demandBg,
                              borderRadius: BorderRadius.circular(999),
                              border: Border.all(color: demandBorder),
                            ),
                            child: Text(
                              '${suggestion!.demandOutlook} Demand',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w800,
                                color: demandText,
                              ),
                            ),
                          )
                        else if (!product.isActive)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: const Text(
                              'Paused',
                              style: TextStyle(
                                fontSize: 10.5,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF64748B),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),

          // Structured 2-column Stock & Price Metrics Grid
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'STOCK',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF64748B),
                              letterSpacing: 0.3,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            suggestion != null
                                ? 'Target $targetUnits'
                                : (isLowStock ? 'Low' : 'Healthy'),
                            style: TextStyle(
                              fontSize: 10.5,
                              fontWeight: FontWeight.w700,
                              color: barColor,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${product.stock} units',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 6),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(999),
                        child: LinearProgressIndicator(
                          value: stockProgress,
                          minHeight: 5,
                          backgroundColor: const Color(0xFFE2E8F0),
                          valueColor: AlwaysStoppedAnimation<Color>(barColor),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8FAFC),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'UNIT PRICE',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.3,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'LKR ${product.price.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontSize: 14.5,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        suggestion != null
                            ? 'AI: ${suggestion!.priceBand}'
                            : 'Manual pricing',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w700,
                          color: suggestion != null
                              ? const Color(0xFF15803D)
                              : const Color(0xFF94A3B8),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),

          // AI Recommendation Strip (only when ML outlook is available)
          if (suggestion != null) ...[
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
              decoration: BoxDecoration(
                color: outlook == 'low'
                    ? const Color(0xFFFFFBEB)
                    : const Color(0xFFF0FDF4),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(
                  color: outlook == 'low'
                      ? const Color(0xFFFDE68A)
                      : const Color(0xFFBBF7D0),
                ),
              ),
              child: Row(
                children: [
                  Icon(
                    outlook == 'low'
                        ? Icons.local_offer_outlined
                        : Icons.trending_up_rounded,
                    size: 15,
                    color: outlook == 'low'
                        ? const Color(0xFFB45309)
                        : const Color(0xFF15803D),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      suggestion!.action,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w700,
                        color: outlook == 'low'
                            ? const Color(0xFF92400E)
                            : const Color(0xFF14532D),
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Text(
                    suggestion!.listingTiming,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: outlook == 'low'
                          ? const Color(0xFFB45309)
                          : const Color(0xFF15803D),
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 10),

          // Inline Quick Actions Row: (- [stock] +) Stepper + Adjust Price / Discount
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(3),
                decoration: BoxDecoration(
                  color: const Color(0xFFF1F5F9),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _StepperButton(
                      key: ValueKey<String>('inv-dec-${product.id}'),
                      icon: Icons.remove_rounded,
                      onTap: (busy || product.stock <= 0) ? null : onDecrement,
                      primary: false,
                    ),
                    InkWell(
                      borderRadius: BorderRadius.circular(8),
                      onTap: busy ? null : onTapStockNumber,
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 4,
                        ),
                        child: busy
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : Text(
                                '${product.stock}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 13.5,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                      ),
                    ),
                    _StepperButton(
                      key: ValueKey<String>('inv-inc-${product.id}'),
                      icon: Icons.add_rounded,
                      onTap: busy ? null : onIncrement,
                      primary: true,
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: busy ? null : onAdjustPrice,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFF1F7A4D),
                    backgroundColor: const Color(0xFFF0FDF4),
                    side: const BorderSide(color: Color(0xFFBBF7D0)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  icon: const Icon(Icons.sell_outlined, size: 16),
                  label: Text(
                    outlook == 'low' || isExpiringSoon
                        ? 'Apply Discount'
                        : 'Adjust Price',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _StepperButton extends StatelessWidget {
  const _StepperButton({
    super.key,
    required this.icon,
    required this.onTap,
    required this.primary,
  });

  final IconData icon;
  final VoidCallback? onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null;
    return Material(
      color: primary
          ? (enabled ? const Color(0xFF1F7A4D) : const Color(0xFF94A3B8))
          : Colors.white,
      borderRadius: BorderRadius.circular(9),
      child: InkWell(
        borderRadius: BorderRadius.circular(9),
        onTap: onTap,
        child: SizedBox(
          width: 32,
          height: 32,
          child: Icon(
            icon,
            size: 17,
            color: primary
                ? Colors.white
                : (enabled
                      ? const Color(0xFF0F172A)
                      : const Color(0xFFCBD5E1)),
          ),
        ),
      ),
    );
  }
}

class _QuickPriceSheet extends StatefulWidget {
  const _QuickPriceSheet({
    required this.store,
    required this.product,
    this.suggestion,
  });

  final SellerDashboardStore store;
  final SellerProduct product;
  final SellerDemandSuggestion? suggestion;

  @override
  State<_QuickPriceSheet> createState() => _QuickPriceSheetState();
}

class _QuickPriceSheetState extends State<_QuickPriceSheet> {
  late final TextEditingController _priceController;
  bool _saving = false;
  String? _validationError;

  @override
  void initState() {
    super.initState();
    _priceController = TextEditingController(
      text: widget.product.price.toStringAsFixed(0),
    );
  }

  @override
  void dispose() {
    _priceController.dispose();
    super.dispose();
  }

  double? _extractSuggestedPrice() {
    final band = widget.suggestion?.priceBand;
    if (band == null) return null;
    final matches = RegExp(r'\d+').allMatches(band).toList();
    if (matches.isEmpty) return null;
    final first = double.tryParse(matches.first.group(0)!);
    if (matches.length == 1) return first;
    final second = double.tryParse(matches[1].group(0)!);
    if (first == null || second == null) return first;
    final outlook = widget.suggestion!.demandOutlook.toLowerCase();
    if (outlook == 'low') return first;
    return ((first + second) / 2).roundToDouble();
  }

  void _setPricePreset(double value) {
    final rounded = value < 1 ? 1.0 : value.roundToDouble();
    setState(() {
      _priceController.text = rounded.toStringAsFixed(0);
      _validationError = null;
    });
  }

  Future<void> _save() async {
    final parsed = double.tryParse(_priceController.text.trim());
    if (parsed == null || parsed <= 0) {
      setState(() => _validationError = 'Enter a valid price greater than 0.');
      return;
    }

    setState(() {
      _saving = true;
      _validationError = null;
    });
    final ok = await widget.store.saveProduct(
      widget.product.copyWith(price: parsed),
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _validationError =
            widget.store.errorMessage ?? 'Could not update price.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final suggestedPrice = _extractSuggestedPrice();
    final current = widget.product.price;

    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(
          20,
          4,
          20,
          MediaQuery.of(context).viewInsets.bottom + 20,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Quick Price Adjustment',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${widget.product.name} • Current: LKR ${current.toStringAsFixed(0)}',
              style: const TextStyle(
                fontSize: 13,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
            if (widget.suggestion != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFF0FDF4),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFBBF7D0)),
                ),
                child: Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'AI Recommended Band',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF14532D),
                        ),
                      ),
                    ),
                    Text(
                      widget.suggestion!.priceBand,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                if (suggestedPrice != null)
                  ActionChip(
                    backgroundColor: const Color(0xFFF0FDF4),
                    side: const BorderSide(color: Color(0xFF86EFAC)),
                    label: Text(
                      'AI LKR ${suggestedPrice.toStringAsFixed(0)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        color: Color(0xFF14532D),
                      ),
                    ),
                    onPressed: () => _setPricePreset(suggestedPrice),
                  ),
                ActionChip(
                  label: Text('-10% (LKR ${(current * 0.90).round()})'),
                  onPressed: () => _setPricePreset(current * 0.90),
                ),
                ActionChip(
                  label: Text('-20% (LKR ${(current * 0.80).round()})'),
                  onPressed: () => _setPricePreset(current * 0.80),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _priceController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'New Unit Price (LKR)',
                prefixText: 'LKR ',
                errorText: _validationError,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1F7A4D),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _saving ? null : _save,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Save Price',
                            style: TextStyle(fontWeight: FontWeight.w700),
                          ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 13,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _saving ? null : () => Navigator.of(context).pop(),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _InventoryEmptyCard extends StatelessWidget {
  const _InventoryEmptyCard({
    required this.icon,
    required this.title,
    required this.message,
    this.actionLabel,
    this.onAction,
  });

  final IconData icon;
  final String title;
  final String message;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        children: [
          Container(
            width: 52,
            height: 52,
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: Icon(icon, size: 26, color: const Color(0xFF1F7A4D)),
          ),
          const SizedBox(height: 12),
          Text(
            title,
            style: const TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 15.5,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 13,
              color: Color(0xFF64748B),
              height: 1.4,
            ),
          ),
          if (actionLabel != null && onAction != null) ...[
            const SizedBox(height: 14),
            OutlinedButton(
              onPressed: onAction,
              child: Text(actionLabel!),
            ),
          ],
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
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE2E8F0)),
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
              Icons.inventory_2_outlined,
              size: 20,
              color: Color(0xFF64748B),
            ),
    );
  }
}
