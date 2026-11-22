import 'package:flutter/material.dart';

import '../../../../../core/ui/app_spacing.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

enum _GarbageSort { highestLoss, oldest }

class SellerGarbageTab extends StatefulWidget {
  const SellerGarbageTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  State<SellerGarbageTab> createState() => _SellerGarbageTabState();
}

class _SellerGarbageTabState extends State<SellerGarbageTab> {
  _GarbageSort _sort = _GarbageSort.highestLoss;
  bool _selectMode = false;
  final Set<String> _selectedIds = <String>{};

  SellerDashboardStore get _store => widget.store;

  void _toggleSelectMode() {
    setState(() {
      _selectMode = !_selectMode;
      _selectedIds.clear();
    });
  }

  void _toggleSelection(String productId) {
    setState(() {
      if (_selectedIds.contains(productId)) {
        _selectedIds.remove(productId);
      } else {
        _selectedIds.add(productId);
      }
    });
  }

  Future<void> _confirmAndDeleteBatch(List<SellerProduct> targets) async {
    if (targets.isEmpty) return;
    final totalLoss = targets.fold<double>(
      0,
      (sum, p) => sum + (p.price * p.stock),
    );
    final isSingle = targets.length == 1;

    final confirmed = await showModalBottomSheet<bool>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (sheetContext) => Padding(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFF1F2),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Icon(
                    Icons.delete_sweep_rounded,
                    color: Color(0xFFBE123C),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    isSingle
                        ? 'Remove Expired Listing?'
                        : 'Confirm Cleanup (${targets.length} Items)',
                    style: const TextStyle(
                      fontSize: 16.5,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              isSingle
                  ? 'Permanently remove "${targets.first.name}" (${targets.first.stock} units • LKR ${totalLoss.toStringAsFixed(0)} est. loss)? This cannot be undone.'
                  : 'Permanently remove ${targets.length} expired products totaling LKR ${totalLoss.toStringAsFixed(0)} in unsold value? This cannot be undone.',
              style: const TextStyle(
                fontSize: 13.5,
                color: Color(0xFF475569),
                height: 1.4,
              ),
            ),
            const SizedBox(height: 18),
            Row(
              children: [
                Expanded(
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFDC2626),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: () => Navigator.of(sheetContext).pop(true),
                    child: Text(
                      isSingle ? 'Remove Permanently' : 'Confirm Cleanup',
                      style: const TextStyle(fontWeight: FontWeight.w700),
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
                  onPressed: () => Navigator.of(sheetContext).pop(false),
                  child: const Text('Cancel'),
                ),
              ],
            ),
          ],
        ),
      ),
    );

    if (confirmed != true || !mounted) return;

    final ok = await _store.deleteProductsBatch(targets);
    if (!mounted) return;
    if (ok) {
      setState(() {
        for (final t in targets) {
          _selectedIds.remove(t.id);
        }
        if (_store.garbageProducts.isEmpty) {
          _selectMode = false;
        }
      });
    }
    final message = ok
        ? (isSingle
              ? 'Removed ${targets.first.name}.'
              : 'Cleaned ${targets.length} expired products.')
        : (_store.errorMessage ?? 'Could not remove expired products.');
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _openRelistSheet(SellerProduct product) async {
    final relisted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (_) => _RelistFreshBatchSheet(store: _store, product: product),
    );

    if (relisted == true && mounted) {
      setState(() => _selectedIds.remove(product.id));
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Relisted "${product.name}" with fresh expiry — moved back to active listings.',
          ),
        ),
      );
    }
  }

  int _daysExpired(DateTime? date) {
    if (date == null) return 0;
    final today = DateTime.now();
    final nowDay = DateTime(today.year, today.month, today.day);
    final expiredDay = DateTime(date.year, date.month, date.day);
    final diff = nowDay.difference(expiredDay).inDays;
    return diff < 0 ? 0 : diff;
  }

  String _daysExpiredLabel(DateTime? date) {
    if (date == null) return 'Expired';
    final days = _daysExpired(date);
    if (days <= 0) return 'Expired today';
    if (days == 1) return 'Expired 1 day ago';
    return 'Expired $days days ago';
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: AnimatedBuilder(
        animation: _store,
        builder: (context, _) {
          final rawGarbage = _store.garbageProducts;
          final validIds = rawGarbage.map((p) => p.id).toSet();
          _selectedIds.removeWhere((id) => !validIds.contains(id));

          final sortedGarbage = [...rawGarbage]
            ..sort((a, b) {
              if (_sort == _GarbageSort.highestLoss) {
                final aLoss = a.price * a.stock;
                final bLoss = b.price * b.stock;
                return bLoss.compareTo(aLoss);
              }
              return _daysExpired(b.expiryDate).compareTo(
                _daysExpired(a.expiryDate),
              );
            });

          final totalUnits = sortedGarbage.fold<int>(
            0,
            (sum, p) => sum + p.stock,
          );
          final totalPotentialLoss = sortedGarbage.fold<double>(
            0,
            (sum, p) => sum + (p.price * p.stock),
          );

          final selectedTargets = (_selectMode && _selectedIds.isNotEmpty)
              ? sortedGarbage.where((p) => _selectedIds.contains(p.id)).toList()
              : sortedGarbage;

          return RefreshIndicator(
            onRefresh: _store.refreshProducts,
            child: ListView(
              padding: pagePadding(context),
              children: [
                // 1. HEADER SUBTITLE + MULTI-SELECT TOGGLE
                Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    const Expanded(
                      child: Text(
                        'Relist fresh batches or clear permanently',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w500,
                          color: Color(0xFF64748B),
                        ),
                      ),
                    ),
                    if (sortedGarbage.isNotEmpty)
                      Material(
                        color: _selectMode
                            ? const Color(0xFF0F172A)
                            : Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(10),
                          onTap: _toggleSelectMode,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 7,
                            ),
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: _selectMode
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFFE2E8F0),
                              ),
                            ),
                            child: Text(
                              _selectMode ? 'Done' : 'Select',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _selectMode
                                    ? Colors.white
                                    : const Color(0xFF334155),
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),

                // 2. ZERO-WASTE EMPTY STATE OR WASTE IMPACT HERO CARD
                if (sortedGarbage.isEmpty)
                  const _ZeroWasteEmptyCard()
                else ...[
                  Container(
                    padding: const EdgeInsets.all(13),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [Color(0xFFFFF5F5), Color(0xFFFFF7ED)],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFFECDD3)),
                    ),
                    child: Column(
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: _WasteMetricTile(
                                label: 'EXPIRED',
                                value: '${sortedGarbage.length}',
                                unit: 'SKUs',
                                valueColor: const Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _WasteMetricTile(
                                label: 'UNSOLD',
                                value: '$totalUnits',
                                unit: 'units',
                                valueColor: const Color(0xFFB45309),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: _WasteMetricTile(
                                label: 'EST. LOSS',
                                value:
                                    'LKR ${totalPotentialLoss.toStringAsFixed(0)}',
                                unit: '',
                                valueColor: const Color(0xFFBE123C),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 10),
                        SizedBox(
                          width: double.infinity,
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFFDC2626),
                              foregroundColor: Colors.white,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: _store.loading
                                ? null
                                : () => _confirmAndDeleteBatch(selectedTargets),
                            icon: const Icon(
                              Icons.delete_sweep_outlined,
                              size: 18,
                            ),
                            label: Text(
                              _selectMode && _selectedIds.isNotEmpty
                                  ? 'Remove Selected (${_selectedIds.length})'
                                  : 'Clear All Expired (${sortedGarbage.length})',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpacing.md),

                  // 3. SORT BAR
                  Row(
                    children: [
                      const Text(
                        'EXPIRED LISTINGS',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF64748B),
                          letterSpacing: 0.4,
                        ),
                      ),
                      const Spacer(),
                      _SortPill(
                        label: 'Highest Loss',
                        selected: _sort == _GarbageSort.highestLoss,
                        onTap: () =>
                            setState(() => _sort = _GarbageSort.highestLoss),
                      ),
                      const SizedBox(width: 6),
                      _SortPill(
                        label: 'Oldest',
                        selected: _sort == _GarbageSort.oldest,
                        onTap: () => setState(() => _sort = _GarbageSort.oldest),
                      ),
                    ],
                  ),
                  const SizedBox(height: AppSpacing.sm),

                  // 4. COMPACT EXPIRED LISTING CARDS WITH RELIST & SAFE REMOVE
                  ...sortedGarbage.map(
                    (product) => Padding(
                      padding: const EdgeInsets.only(bottom: AppSpacing.sm + 2),
                      child: _ExpiredProductCard(
                        product: product,
                        expiredLabel: _daysExpiredLabel(product.expiryDate),
                        selectMode: _selectMode,
                        selected: _selectedIds.contains(product.id),
                        onToggleSelect: () => _toggleSelection(product.id),
                        onRelist: () => _openRelistSheet(product),
                        onRemove: () => _confirmAndDeleteBatch([product]),
                      ),
                    ),
                  ),
                ],
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _WasteMetricTile extends StatelessWidget {
  const _WasteMetricTile({
    required this.label,
    required this.value,
    required this.unit,
    required this.valueColor,
  });

  final String label;
  final String value;
  final String unit;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFFFE4E6)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF64748B),
              letterSpacing: 0.3,
            ),
          ),
          const SizedBox(height: 3),
          RichText(
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            text: TextSpan(
              children: [
                TextSpan(
                  text: value,
                  style: TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: valueColor,
                  ),
                ),
                if (unit.isNotEmpty)
                  TextSpan(
                    text: ' $unit',
                    style: const TextStyle(
                      fontSize: 10.5,
                      fontWeight: FontWeight.w600,
                      color: Color(0xFF64748B),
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

class _SortPill extends StatelessWidget {
  const _SortPill({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? const Color(0xFF0F172A) : Colors.white,
      borderRadius: BorderRadius.circular(999),
      child: InkWell(
        borderRadius: BorderRadius.circular(999),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(999),
            border: Border.all(
              color: selected
                  ? const Color(0xFF0F172A)
                  : const Color(0xFFE2E8F0),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: selected ? Colors.white : const Color(0xFF475569),
            ),
          ),
        ),
      ),
    );
  }
}

class _ExpiredProductCard extends StatelessWidget {
  const _ExpiredProductCard({
    required this.product,
    required this.expiredLabel,
    required this.selectMode,
    required this.selected,
    required this.onToggleSelect,
    required this.onRelist,
    required this.onRemove,
  });

  final SellerProduct product;
  final String expiredLabel;
  final bool selectMode;
  final bool selected;
  final VoidCallback onToggleSelect;
  final VoidCallback onRelist;
  final VoidCallback onRemove;

  @override
  Widget build(BuildContext context) {
    final loss = product.price * product.stock;

    return GestureDetector(
      onTap: selectMode ? onToggleSelect : null,
      child: Container(
        padding: const EdgeInsets.all(13),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFFFF1F2) : Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected
                ? const Color(0xFFF43F5E)
                : const Color(0xFFE2E8F0),
            width: selected ? 1.5 : 1.0,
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
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (selectMode) ...[
                  Padding(
                    padding: const EdgeInsets.only(top: 12, right: 8),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(6),
                      onTap: onToggleSelect,
                      child: Container(
                        width: 22,
                        height: 22,
                        decoration: BoxDecoration(
                          color: selected
                              ? const Color(0xFFDC2626)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(6),
                          border: Border.all(
                            color: selected
                                ? const Color(0xFFDC2626)
                                : const Color(0xFFCBD5E1),
                            width: 1.5,
                          ),
                        ),
                        child: selected
                            ? const Icon(
                                Icons.check_rounded,
                                size: 15,
                                color: Colors.white,
                              )
                            : null,
                      ),
                    ),
                  ),
                ],
                _ExpiredThumb(imageUrl: product.imageUrl),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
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
                          const SizedBox(width: 8),
                          Text(
                            '-LKR ${loss.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 13,
                              color: Color(0xFFBE123C),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        '${product.category} • ${product.stock} units @ LKR ${product.price.toStringAsFixed(0)}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF64748B),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            const Icon(
                              Icons.schedule_rounded,
                              size: 12.5,
                              color: Color(0xFFBE123C),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              expiredLabel,
                              style: const TextStyle(
                                color: Color(0xFFBE123C),
                                fontWeight: FontWeight.w700,
                                fontSize: 11,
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
            const SizedBox(height: 11),
            // Compact Horizontal Action Row: Relist Fresh Batch + Remove
            Row(
              children: [
                Expanded(
                  child: FilledButton.tonalIcon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFFECFDF5),
                      foregroundColor: const Color(0xFF15803D),
                      side: const BorderSide(color: Color(0xFFA7F3D0)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: onRelist,
                    icon: const Icon(Icons.refresh_rounded, size: 17),
                    label: const Text(
                      'Relist Fresh Batch',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12.5,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: const Color(0xFFBE123C),
                    side: const BorderSide(color: Color(0xFFFECDD3)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 13,
                      vertical: 10,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: onRemove,
                  icon: const Icon(Icons.delete_outline_rounded, size: 17),
                  label: const Text(
                    'Remove',
                    style: TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 12.5,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _RelistFreshBatchSheet extends StatefulWidget {
  const _RelistFreshBatchSheet({required this.store, required this.product});

  final SellerDashboardStore store;
  final SellerProduct product;

  @override
  State<_RelistFreshBatchSheet> createState() => _RelistFreshBatchSheetState();
}

class _RelistFreshBatchSheetState extends State<_RelistFreshBatchSheet> {
  late final TextEditingController _stockController;
  late final TextEditingController _priceController;
  late DateTime _selectedExpiry;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    final initialStock = widget.product.stock > 0 ? widget.product.stock : 10;
    _stockController = TextEditingController(text: '$initialStock');
    _priceController = TextEditingController(
      text: widget.product.price.toStringAsFixed(0),
    );
    _selectedExpiry = DateTime.now().add(const Duration(days: 4));
  }

  @override
  void dispose() {
    _stockController.dispose();
    _priceController.dispose();
    super.dispose();
  }

  String _formatDate(DateTime date) {
    final mm = date.month.toString().padLeft(2, '0');
    final dd = date.day.toString().padLeft(2, '0');
    return '${date.year}-$mm-$dd';
  }

  Future<void> _pickCustomDate() async {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final maxDate = today.add(const Duration(days: 30));
    final initial = _selectedExpiry.isBefore(today)
        ? today.add(const Duration(days: 3))
        : (_selectedExpiry.isAfter(maxDate) ? maxDate : _selectedExpiry);

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: today,
      lastDate: maxDate,
    );
    if (picked != null && mounted) {
      setState(() => _selectedExpiry = picked);
    }
  }

  Future<void> _submit() async {
    final stock = int.tryParse(_stockController.text.trim());
    final price = double.tryParse(_priceController.text.trim());
    if (stock == null || stock < 1) {
      setState(() => _error = 'Fresh stock must be at least 1 unit.');
      return;
    }
    if (price == null || price <= 0) {
      setState(() => _error = 'Enter a valid price greater than 0.');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    final ok = await widget.store.relistProduct(
      widget.product,
      stock: stock,
      expiryDate: _selectedExpiry,
      price: price,
    );
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() {
        _saving = false;
        _error = widget.store.errorMessage ?? 'Could not relist product.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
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
              'Relist Fresh Batch',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Color(0xFF0F172A),
              ),
            ),
            const SizedBox(height: 3),
            Text(
              '${widget.product.name} • Keeps your existing photo & description',
              style: const TextStyle(
                fontSize: 12.5,
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _stockController,
                    keyboardType: TextInputType.number,
                    decoration: InputDecoration(
                      labelText: 'Fresh Stock (units)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _priceController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: 'Unit Price (LKR)',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            const Text(
              'New Expiry Date',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Color(0xFF334155),
              ),
            ),
            const SizedBox(height: 6),
            Material(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(12),
              child: InkWell(
                key: const Key('relist-expiry-date-selector'),
                borderRadius: BorderRadius.circular(12),
                onTap: _saving ? null : _pickCustomDate,
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 11,
                  ),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: const Color(0xFF1F7A4D).withValues(alpha: 0.35),
                      width: 1.4,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: const Color(0xFF1F7A4D),
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: const Icon(
                          Icons.calendar_today_outlined,
                          size: 18,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(width: 11),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              _formatDate(_selectedExpiry),
                              style: const TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 1),
                            const Text(
                              'Tap to choose date (up to 30 days)',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w500,
                                color: Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                      const Icon(
                        Icons.chevron_right_rounded,
                        size: 20,
                        color: Color(0xFF1F7A4D),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            if (_error != null) ...[
              const SizedBox(height: 10),
              Text(
                _error!,
                style: const TextStyle(
                  color: Color(0xFFDC2626),
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: 16),
            Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF1F7A4D),
                      padding: const EdgeInsets.symmetric(vertical: 13),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _saving ? null : _submit,
                    icon: _saving
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.publish_rounded, size: 18),
                    label: const Text(
                      'Publish Fresh Batch',
                      style: TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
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

class _ZeroWasteEmptyCard extends StatelessWidget {
  const _ZeroWasteEmptyCard();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 28),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFBBF7D0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x0A16A34A),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        children: [
          Container(
            width: 58,
            height: 58,
            decoration: BoxDecoration(
              color: const Color(0xFFECFDF5),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: const Color(0xFFA7F3D0)),
            ),
            child: const Icon(
              Icons.eco_rounded,
              size: 30,
              color: Color(0xFF15803D),
            ),
          ),
          const SizedBox(height: 14),
          const Text(
            'Zero Expired Stock',
            style: TextStyle(
              fontSize: 16.5,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'All your active listings are fresh and within shelf life. Zero food waste logged.',
            textAlign: TextAlign.center,
            style: TextStyle(
              fontSize: 13,
              color: Color(0xFF64748B),
              height: 1.4,
            ),
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(
              color: const Color(0xFFF0FDF4),
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: const Color(0xFFBBF7D0)),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.bolt_rounded,
                  size: 15,
                  color: Color(0xFF15803D),
                ),
                SizedBox(width: 5),
                Flexible(
                  child: Text(
                    'Tip: Discount near-expiry items in Inventory',
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF166534),
                    ),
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

class _ExpiredThumb extends StatelessWidget {
  const _ExpiredThumb({required this.imageUrl});

  final String? imageUrl;

  @override
  Widget build(BuildContext context) {
    final hasImage = imageUrl != null && imageUrl!.trim().isNotEmpty;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: 54,
        height: 54,
        child: Stack(
          fit: StackFit.expand,
          children: [
            Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF1F5F9),
                image: hasImage
                    ? DecorationImage(
                        image: NetworkImage(imageUrl!.trim()),
                        fit: BoxFit.cover,
                        colorFilter: ColorFilter.mode(
                          Colors.white.withValues(alpha: 0.25),
                          BlendMode.srcATop,
                        ),
                      )
                    : null,
              ),
              child: hasImage
                  ? null
                  : const Icon(
                      Icons.inventory_2_outlined,
                      color: Color(0xFF94A3B8),
                      size: 20,
                    ),
            ),
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                color: const Color(0xD9BE123C),
                padding: const EdgeInsets.symmetric(vertical: 2),
                alignment: Alignment.center,
                child: const Text(
                  'EXPIRED',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 8.5,
                    fontWeight: FontWeight.w800,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
