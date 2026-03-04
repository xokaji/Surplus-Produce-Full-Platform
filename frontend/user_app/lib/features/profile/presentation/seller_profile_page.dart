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
    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/seller'),
        ),
        title: const Text('Seller Detailed Profile'),
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 30,
                          backgroundColor: const Color(0xFFDDEEE2),
                          backgroundImage:
                              _value(const [
                                    'storeLogoUrl',
                                    'logoUrl',
                                    'imageUrl',
                                  ]) ==
                                  '-'
                              ? null
                              : NetworkImage(
                                  _value(const [
                                    'storeLogoUrl',
                                    'logoUrl',
                                    'imageUrl',
                                  ]),
                                ),
                          child:
                              _value(const [
                                    'storeLogoUrl',
                                    'logoUrl',
                                    'imageUrl',
                                  ]) ==
                                  '-'
                              ? const Icon(Icons.storefront_outlined)
                              : null,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _value(const ['storeName']),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 18,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                SellerRepository.extractIsApproved(_store)
                                    ? 'Verified Seller'
                                    : 'Verification Pending',
                                style: TextStyle(color: Colors.grey.shade700),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),
                    _line('Store name', _value(const ['storeName'])),
                    _line('Store logo', _value(const ['storeLogoUrl'])),
                    _line('Description', _value(const ['storeDescription'])),
                    _line('Phone', _value(const ['phoneNumber'])),
                    _line('Street', _value(const ['streetAddress'])),
                    _line('City', _value(const ['city'])),
                    _line('District', _value(const ['district'])),
                    _line('Country', _value(const ['country'])),
                    _line('Business type', _value(const ['businessType'])),
                    _line(
                      'Business registration',
                      _value(const ['businessRegistration']),
                    ),
                    _line('NIC', _value(const ['nicNumber'])),
                    _line('Rating', _value(const ['averageRating', 'rating'])),
                    _line(
                      'Review count',
                      _value(const ['reviewCount', 'totalReviews']),
                    ),
                    _line('Total sales', _value(const ['totalSales'])),
                    _line('Created date', _value(const ['createdAt'])),
                    if (_error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        _error!,
                        style: const TextStyle(
                          color: Colors.red,
                          fontWeight: FontWeight.w600,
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
}
