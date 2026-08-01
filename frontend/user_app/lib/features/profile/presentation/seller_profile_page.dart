import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_back_button.dart';
import '../../seller/data/seller_repository.dart';

class SellerProfilePage extends StatefulWidget {
  const SellerProfilePage({super.key});

  @override
  State<SellerProfilePage> createState() => _SellerProfilePageState();
}

class _SellerProfilePageState extends State<SellerProfilePage> {
  final _sellerRepository = SellerRepository();

  bool _loading = true;
  String? _error;
  Map<String, dynamic> _store = const {};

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
      final store = await _sellerRepository.getMyStore();
      if (!mounted) return;
      setState(() {
        _store = store;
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
    return '-';
  }

  @override
  Widget build(BuildContext context) {
    final storeName = _value(const ['storeName']);
    final verified = SellerRepository.extractIsApproved(_store);
    final logoUrl = _value(const ['storeLogoUrl', 'logoUrl', 'imageUrl']);
    final stats = [
      _ProfileStat(
        label: 'Rating',
        value: _value(const ['averageRating', 'rating']),
      ),
      _ProfileStat(
        label: 'Reviews',
        value: _value(const ['reviewCount', 'totalReviews']),
      ),
      _ProfileStat(label: 'Sales', value: _value(const ['totalSales'])),
    ];

    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/seller'),
        ),
        title: const Text('Seller Profile'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFDDF4E6), Color(0xFFBFE8CF)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(20),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x1F0F172A),
                            blurRadius: 18,
                            offset: Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          CircleAvatar(
                            radius: 30,
                            backgroundColor: const Color(0xFFDDEEE2),
                            backgroundImage: logoUrl == '-'
                                ? null
                                : NetworkImage(logoUrl),
                            child: logoUrl == '-'
                                ? const Icon(
                                    Icons.storefront_outlined,
                                    color: Color(0xFF0F172A),
                                  )
                                : null,
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  storeName,
                                  style: const TextStyle(
                                    color: Color(0xFF0F172A),
                                    fontWeight: FontWeight.w800,
                                    fontSize: 20,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    _ProfileBadge(
                                      label: verified
                                          ? 'Verified Seller'
                                          : 'Verification Pending',
                                      color: verified
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFF59E0B),
                                    ),
                                    _ProfileBadge(
                                      label: _value(const ['businessType']),
                                      color: const Color(0xFF38BDF8),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        for (var i = 0; i < stats.length; i++) ...[
                          Expanded(child: _StatCard(stat: stats[i])),
                          if (i != stats.length - 1) const SizedBox(width: 10),
                        ],
                      ],
                    ),
                    const SizedBox(height: 14),
                    _SectionCard(
                      title: 'Store details',
                      child: Column(
                        children: [
                          _infoGrid(context, [
                            ('Phone', _value(const ['phoneNumber'])),
                            ('Created', _value(const ['createdAt'])),
                            (
                              'Business registration',
                              _value(const ['businessRegistration']),
                            ),
                            ('NIC', _value(const ['nicNumber'])),
                          ]),
                          const SizedBox(height: 12),
                          _line(
                            'Description',
                            _value(const ['storeDescription']),
                          ),
                          _line('Street', _value(const ['streetAddress'])),
                          _line('City', _value(const ['city'])),
                          _line('District', _value(const ['district'])),
                          _line('Country', _value(const ['country'])),
                        ],
                      ),
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: 10),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFECDD3)),
                        ),
                        child: Text(
                          _error!,
                          style: const TextStyle(
                            color: Color(0xFFB91C1C),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
      ),
    );
  }

  Widget _line(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 160,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF475569),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoGrid(BuildContext context, List<(String, String)> items) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final isWide = constraints.maxWidth > 420;
        final rows = <Widget>[];
        for (var i = 0; i < items.length; i += isWide ? 2 : 1) {
          final first = items[i];
          final second = i + 1 < items.length ? items[i + 1] : null;
          rows.add(
            Row(
              children: [
                Expanded(
                  child: _InfoTile(label: first.$1, value: first.$2),
                ),
                if (second != null) ...[
                  const SizedBox(width: 10),
                  Expanded(
                    child: _InfoTile(label: second.$1, value: second.$2),
                  ),
                ] else
                  const Expanded(child: SizedBox.shrink()),
              ],
            ),
          );
          if (i + (isWide ? 2 : 1) < items.length) {
            rows.add(const SizedBox(height: 10));
          }
        }
        return Column(children: rows);
      },
    );
  }
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.25)),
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

class _StatCard extends StatelessWidget {
  const _StatCard({required this.stat});

  final _ProfileStat stat;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            stat.label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            stat.value,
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
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}

class _InfoTile extends StatelessWidget {
  const _InfoTile({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Color(0xFF64748B),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            value,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Color(0xFF0F172A),
              fontWeight: FontWeight.w700,
            ),
          ),
        ],
      ),
    );
  }
}

class _ProfileStat {
  const _ProfileStat({required this.label, required this.value});

  final String label;
  final String value;
}
