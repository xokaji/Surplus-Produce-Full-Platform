// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/services/auth_session_service.dart';
import '../../../../../core/ui/app_spacing.dart';
import '../../../../../core/ui/dashboard_mode_switcher.dart';
import '../../../../../core/ui/premium_widgets.dart';
import '../../../../seller/data/seller_repository.dart';
import '../../application/seller_dashboard_store.dart';
import '../../domain/seller_models.dart';

class SellerAccountTab extends StatefulWidget {
  const SellerAccountTab({super.key, required this.store});

  final SellerDashboardStore store;

  @override
  State<SellerAccountTab> createState() => _SellerAccountTabState();
}

class _SellerAccountTabState extends State<SellerAccountTab> {
  final _sellerRepository = SellerRepository();

  bool _loadingProfile = true;
  Map<String, dynamic> _storeProfile = const {};

  @override
  void initState() {
    super.initState();
    _loadStoreProfile();
  }

  Future<void> _loadStoreProfile() async {
    setState(() => _loadingProfile = true);
    try {
      final store = await _sellerRepository.getMyStore();
      if (!mounted) return;
      setState(() {
        _storeProfile = store;
        _loadingProfile = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _storeProfile = const {};
        _loadingProfile = false;
      });
    }
  }

  Future<void> _logout() async {
    await AuthSessionService.logoutAndRedirect(context, mode: 'seller');
  }

  String _storeName() {
    return _string(['storeName', 'name']);
  }

  String? _storeLogoUrl() {
    final url = _string([
      'sellerProfileImageUrl',
      'storeLogoUrl',
      'logoUrl',
      'imageUrl',
      'profileImageUrl',
    ]);
    return url.isEmpty ? null : url;
  }

  String _string(List<String> keys) {
    for (final key in keys) {
      final value = _firstValue(_storeProfile, key);
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  dynamic _firstValue(Map<String, dynamic> map, String key) {
    final exact = map[key];
    if (exact != null) return exact;
    final found = map.keys.firstWhere(
      (k) => k.toLowerCase() == key.toLowerCase(),
      orElse: () => '',
    );
    if (found.isEmpty) return null;
    return map[found];
  }

  double? _rating() {
    final value =
        _firstValue(_storeProfile, 'averageRating') ??
        _firstValue(_storeProfile, 'rating');
    double? r;
    if (value is num) r = value.toDouble();
    if (value is String) r = double.tryParse(value);
    if (r != null && r > 0) return r;

    final ratedProducts = widget.store.products.where((p) {
      final pr = (p.raw['averageRating'] as num?)?.toDouble() ?? 0.0;
      return pr > 0;
    }).toList();
    if (ratedProducts.isNotEmpty) {
      final sum = ratedProducts.fold<double>(
        0.0,
        (s, p) => s + ((p.raw['averageRating'] as num?)?.toDouble() ?? 0.0),
      );
      return sum / ratedProducts.length;
    }
    return r ?? 0.0;
  }

  int? _reviewCount() {
    final value =
        _firstValue(_storeProfile, 'reviewCount') ??
        _firstValue(_storeProfile, 'totalReviews');
    int? c;
    if (value is int) c = value;
    if (value is num) c = value.toInt();
    if (value is String) c = int.tryParse(value);
    if (c != null && c > 0) return c;

    final sum = widget.store.products.fold<int>(
      0,
      (s, p) => s + ((p.raw['reviewCount'] as num?)?.toInt() ?? 0),
    );
    if (sum > 0) return sum;
    return c ?? 0;
  }

  int? _totalSales() {
    final value =
        _firstValue(_storeProfile, 'totalSales') ??
        _firstValue(_storeProfile, 'ordersCount') ??
        _firstValue(_storeProfile, 'sales');
    int? s;
    if (value is int) s = value;
    if (value is num) s = value.toInt();
    if (value is String) s = int.tryParse(value);
    if (s != null && s > 0) return s;

    final activeCount = widget.store.orders
        .where((o) => o.status != SellerOrderStatus.rejected)
        .length;
    if (activeCount > 0) return activeCount;
    return s ?? 0;
  }

  String _ratingSummary() {
    final rating = _rating();
    final reviews = _reviewCount() ?? 0;
    if (rating == null || rating <= 0 || reviews <= 0) {
      return 'Rating: 0.0 (0 reviews)';
    }
    return 'Rating: ${rating.toStringAsFixed(1)} ($reviews reviews)';
  }

  String _salesSummary() {
    final sales = _totalSales() ?? 0;
    return 'Total Sales: $sales';
  }

  bool _isVerified() {
    return SellerRepository.extractIsApproved(_storeProfile);
  }

  int _activeOrders() {
    return widget.store.orders.where((o) {
      return o.status == SellerOrderStatus.pending ||
          o.status == SellerOrderStatus.pendingSellerConfirmation ||
          o.status == SellerOrderStatus.accepted ||
          o.status == SellerOrderStatus.sellerConfirmed;
    }).length;
  }

  double _monthlyRevenue() {
    final now = DateTime.now();
    return widget.store.orders
        .where(
          (o) =>
              o.createdAt.year == now.year &&
              o.createdAt.month == now.month &&
              o.status == SellerOrderStatus.completed,
        )
        .fold<double>(0, (sum, o) => sum + o.totalAmount);
  }

  int _pendingDeliveries() {
    return widget.store.orders
        .where(
          (o) =>
              o.fulfillmentType == SellerOrderFulfillmentType.delivery &&
              o.deliveryStatus != SellerDeliveryStatus.delivered &&
              o.deliveryStatus != SellerDeliveryStatus.cancelled,
        )
        .length;
  }

  double _conversionRate() {
    if (widget.store.products.isEmpty) return 0;
    final rate =
        (widget.store.orders.length / widget.store.products.length) * 100;
    return rate;
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          await _loadStoreProfile();
          await widget.store.load();
        },
        child: ListView(
          padding: pagePadding(context).copyWith(top: 0, bottom: 8),
          children: [
            const DashboardModeSwitcher(currentMode: DashboardMode.seller),
            PremiumSurfaceCard(
              child: _loadingProfile
                  ? const SizedBox(
                      height: 120,
                      child: Center(child: CircularProgressIndicator()),
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            CircleAvatar(
                              radius: 28,
                              backgroundColor: const Color(0xFFDDEEE2),
                              backgroundImage: _storeLogoUrl() == null
                                  ? null
                                  : NetworkImage(_storeLogoUrl()!),
                              child: _storeLogoUrl() == null
                                  ? Text(
                                      _initials(_storeName(), fallback: 'S'),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: Color(0xFF1F7A4D),
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _storeName().isEmpty
                                        ? 'Seller Store'
                                        : _storeName(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 18,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Text(
                                    _ratingSummary(),
                                    style: TextStyle(
                                      color: Colors.grey.shade700,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _line(Icons.sell_outlined, _salesSummary()),
                        const SizedBox(height: 8),
                        _line(
                          _isVerified()
                              ? Icons.verified
                              : Icons.pending_outlined,
                          _isVerified()
                              ? 'Verified Seller'
                              : 'Verification Pending',
                        ),
                      ],
                    ),
            ),
            const SizedBox(height: AppSpacing.md),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _metricCard(
                  'Active Orders',
                  '${_activeOrders()}',
                  Icons.inventory_2_outlined,
                ),
                _metricCard(
                  'Products Listed',
                  '${widget.store.products.length}',
                  Icons.shopping_bag_outlined,
                ),
                _metricCard(
                  'Revenue (Month)',
                  'LKR ${_monthlyRevenue().toStringAsFixed(0)}',
                  Icons.paid_outlined,
                ),
                _metricCard(
                  'Conversion Rate',
                  '${_conversionRate().toStringAsFixed(1)}%',
                  Icons.auto_graph_outlined,
                ),
                _metricCard(
                  'Pending Deliveries',
                  '${_pendingDeliveries()}',
                  Icons.local_shipping_outlined,
                ),
              ],
            ),
            const SizedBox(height: AppSpacing.md),
            _actionTile(
              icon: Icons.account_balance_wallet_outlined,
              title: 'Wallet & Bank Payouts',
              subtitle: 'View online revenue, COD stats & request transfers',
              onTap: () => context.push('/seller/wallet'),
            ),
            const SizedBox(height: AppSpacing.sm),
            _actionTile(
              icon: Icons.storefront_outlined,
              title: 'Open Seller Profile',
              subtitle: 'Manage business details, contacts, and identity',
              onTap: () => context.push('/profile/seller'),
            ),
            const SizedBox(height: AppSpacing.sm),
            _actionTile(
              icon: Icons.support_agent_outlined,
              title: 'Help & Support',
              subtitle: 'Submit a support ticket or view My Tickets',
              onTap: () => context.push('/support/report?role=seller'),
            ),
            const SizedBox(height: AppSpacing.md),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout, color: Color(0xFFB91C1C)),
              label: const Text('Logout'),
              style: OutlinedButton.styleFrom(
                foregroundColor: const Color(0xFFB91C1C),
                side: const BorderSide(color: Color(0xFFFCA5A5)),
                minimumSize: const Size.fromHeight(44),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF1F7A4D)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  Widget _line(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    );
  }

  Widget _metricCard(String label, String value, IconData icon) {
    return SizedBox(
      width:
          (MediaQuery.of(context).size.width -
              pagePadding(context).horizontal -
              10) /
          2,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: const Color(0xFF1F7A4D)),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}

String _initials(String name, {required String fallback}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return fallback;
  final parts = trimmed
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return fallback;
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0][0] + parts[1][0]).toUpperCase();
}
