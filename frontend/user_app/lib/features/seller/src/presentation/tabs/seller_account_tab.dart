// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/services/token_service.dart';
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
    await TokenService.saveLastLogoutMode('seller');
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    context.go('/login');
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
    if (value is num) return value.toDouble();
    if (value is String) return double.tryParse(value);
    return null;
  }

  int? _reviewCount() {
    final value = _firstValue(_storeProfile, 'reviewCount');
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
  }

  int? _totalSales() {
    final value = _firstValue(_storeProfile, 'totalSales');
    if (value is int) return value;
    if (value is num) return value.toInt();
    if (value is String) return int.tryParse(value);
    return null;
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
              (o.status == SellerOrderStatus.delivered ||
                  o.status == SellerOrderStatus.pickedUp ||
                  o.status == SellerOrderStatus.completed),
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
          padding: pagePadding(context),
          children: [
            const DashboardModeSwitcher(currentMode: DashboardMode.seller),
            const SizedBox(height: AppSpacing.md),
            const PremiumSectionTitle(
              title: 'Seller Profile',
              subtitle: 'Business identity and live performance',
            ),
            const SizedBox(height: AppSpacing.md),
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
                                    _rating() == null
                                        ? 'Rating: -'
                                        : 'Rating: ${_rating()!.toStringAsFixed(1)} (${_reviewCount() ?? 0} reviews)',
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
                        _line(
                          Icons.sell_outlined,
                          _totalSales() == null
                              ? 'Total Sales: -'
                              : 'Total Sales: ${_totalSales()}',
                        ),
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
            OutlinedButton.icon(
              onPressed: () => context.push('/profile/seller'),
              icon: const Icon(Icons.storefront_outlined),
              label: const Text('Open Seller Profile'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: () => context.push('/driver'),
              icon: const Icon(Icons.delivery_dining_outlined),
              label: const Text('Open Driver Hub'),
            ),
            const SizedBox(height: AppSpacing.sm),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
            ),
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
  final parts = trimmed.split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return fallback;
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0][0] + parts[1][0]).toUpperCase();
}
