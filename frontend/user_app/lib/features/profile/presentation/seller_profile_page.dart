import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_back_button.dart';
import '../../seller/data/seller_repository.dart';
import '../../seller/src/data/seller_dashboard_repository.dart';
import '../../seller/src/domain/seller_models.dart';

class SellerProfilePage extends StatefulWidget {
  const SellerProfilePage({super.key});

  @override
  State<SellerProfilePage> createState() => _SellerProfilePageState();
}

class _SellerProfilePageState extends State<SellerProfilePage> {
  final _sellerRepository = SellerRepository();
  final _sellerDashboardRepository = SellerDashboardRepository();

  bool _loading = true;
  String? _error;
  Map<String, dynamic> _store = const {};
  int _fallbackOrdersCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final storeFuture = _sellerRepository.getMyStore();
      final ordersFuture = _sellerDashboardRepository
          .getMyStoreOrders()
          .catchError((_) => <SellerOrder>[]);
      final results = await Future.wait([storeFuture, ordersFuture]);
      final store = results[0] as Map<String, dynamic>;
      final orders = results[1] as List<SellerOrder>;

      if (!mounted) return;
      setState(() {
        _store = store;
        _fallbackOrdersCount = orders
            .where((o) => o.status != SellerOrderStatus.rejected)
            .length;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Failed to load seller profile.';
      });
    }
  }

  String _value(List<String> keys) {
    for (final key in keys) {
      final exact = _store[key];
      if (exact != null && exact.toString().trim().isNotEmpty) {
        return exact.toString().trim();
      }
      final found = _store.keys.firstWhere(
        (k) => k.toLowerCase() == key.toLowerCase(),
        orElse: () => '',
      );
      if (found.isNotEmpty) {
        final v = _store[found];
        if (v != null && v.toString().trim().isNotEmpty) {
          return v.toString().trim();
        }
      }
    }
    return '';
  }

  String _formatMemberDate(String rawDate) {
    if (rawDate.isEmpty) return '';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return '';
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
    return 'Member since ${months[parsed.month - 1]} ${parsed.year}';
  }

  String _formatAddress() {
    final parts = [
      _value(const ['streetAddress']),
      _value(const ['city']),
      _value(const ['district']),
      _value(const ['country']),
    ].where((s) => s.isNotEmpty).toList();

    if (parts.isEmpty) return 'Address not provided';

    final seen = <String>{};
    final deduped = <String>[];
    for (final part in parts) {
      final tokens =
          part.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty);
      for (final t in tokens) {
        if (!seen.contains(t.toLowerCase())) {
          seen.add(t.toLowerCase());
          deduped.add(t);
        }
      }
    }
    return deduped.join(', ');
  }

  @override
  Widget build(BuildContext context) {
    final storeName = _value(const ['storeName']);
    final verified = SellerRepository.extractIsApproved(_store);
    final logoUrl = _value(const ['storeLogoUrl', 'logoUrl', 'imageUrl']);
    final businessType = _value(const ['businessType']);
    final createdAt = _value(const ['createdAt']);
    final phone = _value(const ['phoneNumber', 'phone']);
    final regNo = _value(const ['businessRegistration']);
    final description = _value(const ['storeDescription', 'description']);
    final memberSince = _formatMemberDate(createdAt);

    final rawRating = _value(const ['averageRating', 'rating']);
    final parsedRating = double.tryParse(rawRating) ?? 0.0;
    final ratingVal =
        parsedRating > 0 ? parsedRating.toStringAsFixed(1) : '0.0';

    final rawReviews =
        _value(const ['reviewCount', 'totalReviews', 'reviews']);
    final parsedReviews = int.tryParse(rawReviews) ?? 0;
    final reviewVal = '$parsedReviews';

    final rawSales = _value(const ['totalSales', 'ordersCount', 'sales']);
    final parsedSales = int.tryParse(rawSales) ?? 0;
    final finalSales = parsedSales > 0 ? parsedSales : _fallbackOrdersCount;
    final salesVal = '$finalSales';

    return Scaffold(
      backgroundColor: const Color(0xFFF8FAFC),
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/seller'),
        ),
        title: const Text(
          'Seller Profile',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        elevation: 0,
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  children: [
                    // Hero Card
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFE8F5E9), Color(0xFFC8E6C9)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x140F172A),
                            blurRadius: 16,
                            offset: Offset(0, 6),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: Colors.white,
                            backgroundImage:
                                logoUrl.isNotEmpty && logoUrl != '-'
                                    ? NetworkImage(logoUrl)
                                    : null,
                            child: logoUrl.isEmpty || logoUrl == '-'
                                ? const Icon(
                                    Icons.storefront_rounded,
                                    size: 34,
                                    color: Color(0xFF1B5E20),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 16),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  storeName.isNotEmpty
                                      ? storeName
                                      : 'My Store',
                                  style: const TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 20,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _ProfileBadge(
                                      icon: verified
                                          ? Icons.verified_rounded
                                          : Icons.schedule_rounded,
                                      label: verified
                                          ? 'Verified Seller'
                                          : 'Pending Verification',
                                      color: verified
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFD97706),
                                    ),
                                    if (businessType.isNotEmpty &&
                                        businessType != '-')
                                      _ProfileBadge(
                                        icon: Icons.business_outlined,
                                        label: businessType,
                                        color: const Color(0xFF0284C7),
                                      ),
                                  ],
                                ),
                                if (memberSince.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(
                                    memberSince,
                                    style: const TextStyle(
                                      color: Color(0xFF475569),
                                      fontSize: 12,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Quick Stats Row
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            icon: Icons.star_rounded,
                            iconColor: const Color(0xFFF59E0B),
                            label: 'Rating',
                            value: ratingVal.isNotEmpty && ratingVal != '-'
                                ? ratingVal
                                : '0.0',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            icon: Icons.rate_review_outlined,
                            iconColor: const Color(0xFF0284C7),
                            label: 'Reviews',
                            value: reviewVal.isNotEmpty && reviewVal != '-'
                                ? reviewVal
                                : '0',
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            icon: Icons.local_shipping_outlined,
                            iconColor: const Color(0xFF16A34A),
                            label: 'Sales',
                            value: salesVal.isNotEmpty && salesVal != '-'
                                ? salesVal
                                : '0',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Store Details & Contact Card
                    _SectionCard(
                      title: 'Business & Contact Information',
                      icon: Icons.info_outline_rounded,
                      child: Column(
                        children: [
                          if (phone.isNotEmpty && phone != '-')
                            _DetailRow(
                              icon: Icons.phone_outlined,
                              label: 'Phone Number',
                              value: phone,
                            ),
                          if (regNo.isNotEmpty && regNo != '-')
                            _DetailRow(
                              icon: Icons.badge_outlined,
                              label: 'Registration No.',
                              value: regNo,
                            ),
                          if (businessType.isNotEmpty && businessType != '-')
                            _DetailRow(
                              icon: Icons.category_outlined,
                              label: 'Business Type',
                              value: businessType,
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Location Card
                    _SectionCard(
                      title: 'Store Location',
                      icon: Icons.location_on_outlined,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(8),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF1F5F9),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(
                              Icons.pin_drop_rounded,
                              size: 20,
                              color: Color(0xFF16A34A),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _formatAddress(),
                              style: const TextStyle(
                                fontSize: 14,
                                color: Color(0xFF1E293B),
                                height: 1.4,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),

                    // Description Card (if provided)
                    if (description.isNotEmpty && description != '-') ...[
                      const SizedBox(height: 14),
                      _SectionCard(
                        title: 'About Store',
                        icon: Icons.notes_rounded,
                        child: Text(
                          description,
                          style: const TextStyle(
                            fontSize: 14,
                            color: Color(0xFF334155),
                            height: 1.5,
                          ),
                        ),
                      ),
                    ],

                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFECDD3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Color(0xFFDC2626),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: Color(0xFFB91C1C),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 18, color: const Color(0xFF16A34A)),
              const SizedBox(width: 8),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w800,
                  color: Color(0xFF0F172A),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          child,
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF64748B)),
          const SizedBox(width: 8),
          Expanded(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '$label: ',
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                Expanded(
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Color(0xFF0F172A),
                      fontWeight: FontWeight.w700,
                      fontSize: 13,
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
