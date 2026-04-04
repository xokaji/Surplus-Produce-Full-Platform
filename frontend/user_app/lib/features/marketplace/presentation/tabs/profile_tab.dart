// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/auth_session_service.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/dashboard_mode_switcher.dart';
import '../../../../core/ui/premium_widgets.dart';
import '../../application/marketplace_store.dart';
import '../../data/marketplace_repository.dart';
import '../../domain/marketplace_order.dart';
import '../../../user/data/user_repository.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _userRepository = UserRepository();
  final _marketplaceRepository = MarketplaceRepository();

  bool _loading = true;
  String? _error;

  Map<String, dynamic> _user = const {};
  List<MarketplaceOrder> _orders = const [];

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
      final me = await _userRepository.getCurrentUser();
      final profile = await _userRepository.getProfile();
      final orders = await _marketplaceRepository.getMyOrders();
      if (!mounted) return;
      setState(() {
        _user = {...me, ...profile};
        _orders = orders;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Could not load profile data.';
      });
    }
  }

  Future<void> _logout() async {
    await AuthSessionService.logoutAndRedirect(context, mode: 'buyer');
  }

  String _userName() {
    final first = _value(['firstName', 'firstname']);
    final last = _value(['lastName', 'lastname']);
    final fullName = _value(['fullName', 'name', 'displayName']);
    if (first.isNotEmpty || last.isNotEmpty) {
      return '$first $last'.trim();
    }
    if (fullName.isNotEmpty) return fullName;
    final email = _email();
    if (email.contains('@')) return email.split('@').first;
    return 'Buyer';
  }

  String _email() => _value(['email']);

  String _phone() {
    final phone = _value(['phoneNumber', 'phone', 'contactPhone']);
    return phone.isEmpty ? '-' : phone;
  }

  String? _photoUrl() {
    final keys = [
      'profileImageUrl',
      'photoUrl',
      'avatarUrl',
      'profilePictureUrl',
      'imageUrl',
      'photo',
    ];
    for (final key in keys) {
      final value = _firstValue(_user, key);
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return null;
  }

  String? _resolvedPhotoUrl() {
    final raw = _photoUrl();
    if (raw == null || raw.trim().isEmpty) return null;

    final parsed = Uri.tryParse(raw);
    if (parsed != null && parsed.hasScheme) {
      return raw;
    }

    final origin = Uri.parse(DioClient.apiBaseUrl).origin;
    final path = raw.startsWith('/') ? raw : '/$raw';
    return '$origin$path';
  }

  DateTime? _memberSince() {
    final raw = _firstMany(['createdAt', 'joinedAt', 'memberSince']);
    if (raw is String) return DateTime.tryParse(raw);
    return null;
  }

  String _tierLabel() {
    final spent = _totalSpent();
    final orders = _orders.length;
    if (spent >= 100000 || orders >= 50) return 'Gold Buyer';
    if (spent >= 50000 || orders >= 20) return 'Silver Buyer';
    return 'Bronze Buyer';
  }

  double _totalSpent() {
    return _orders
        .where((o) => o.status != MarketplaceOrderStatus.rejected)
        .fold<double>(0, (sum, o) => sum + o.totalAmount);
  }

  int _pendingOrders() {
    return _orders.where((o) {
      return o.status == MarketplaceOrderStatus.pending ||
          o.status == MarketplaceOrderStatus.accepted ||
          o.status == MarketplaceOrderStatus.dispatched ||
          o.status == MarketplaceOrderStatus.pendingSellerConfirmation ||
          o.status == MarketplaceOrderStatus.sellerConfirmed ||
          o.status == MarketplaceOrderStatus.readyForPickup;
    }).length;
  }

  String _value(List<String> keys) {
    for (final key in keys) {
      final v = _firstValue(_user, key);
      if (v != null && v.toString().trim().isNotEmpty) {
        return v.toString().trim();
      }
    }
    return '';
  }

  dynamic _firstMany(List<String> keys) {
    for (final key in keys) {
      final v = _firstValue(_user, key);
      if (v != null) return v;
    }
    return null;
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

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const SafeArea(child: Center(child: CircularProgressIndicator()));
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: pagePadding(context).copyWith(top: 6, bottom: 8),
          children: [
            const DashboardModeSwitcher(currentMode: DashboardMode.buyer),
            const SizedBox(height: AppSpacing.sm),
            const PremiumSectionTitle(
              title: 'Buyer Profile',
              subtitle: 'Your account identity and marketplace activity',
            ),
            const SizedBox(height: AppSpacing.md),
            PremiumSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      CircleAvatar(
                        radius: 28,
                        backgroundColor: const Color(0xFFDDEEE2),
                        backgroundImage: _resolvedPhotoUrl() == null
                            ? null
                            : NetworkImage(_resolvedPhotoUrl()!),
                        child: _resolvedPhotoUrl() == null
                            ? Text(
                                _userName().isEmpty
                                    ? 'B'
                                    : _userName().substring(0, 1).toUpperCase(),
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
                              _userName(),
                              style: const TextStyle(
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              _email().isEmpty ? '-' : _email(),
                              style: TextStyle(color: Colors.grey.shade700),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  _profileLine(Icons.phone_outlined, _phone()),
                  const SizedBox(height: 8),
                  _profileLine(Icons.stars_rounded, _tierLabel()),
                  const SizedBox(height: 8),
                  _profileLine(
                    Icons.calendar_today_outlined,
                    _memberSince() == null
                        ? 'Member since -'
                        : 'Member since ${_memberSince()!.year}',
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            const PremiumSectionTitle(
              title: 'Quick Stats',
              subtitle: 'Your marketplace activity overview',
            ),
            const SizedBox(height: AppSpacing.sm),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              children: [
                _statCard(
                  'Total Orders',
                  '${_orders.length}',
                  Icons.receipt_long_outlined,
                ),
                _statCard(
                  'Total Spent',
                  'LKR ${_totalSpent().toStringAsFixed(0)}',
                  Icons.paid_outlined,
                ),
                _statCard(
                  'Pending Orders',
                  '${_pendingOrders()}',
                  Icons.pending_actions_outlined,
                ),
                _statCard(
                  'Wishlist Items',
                  '${MarketplaceStore.instance.wishlistCount}',
                  Icons.favorite_border,
                ),
              ],
            ),
            if (_error != null) ...[
              const SizedBox(height: AppSpacing.sm),
              Text(
                _error!,
                style: const TextStyle(
                  color: Colors.red,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
            const SizedBox(height: AppSpacing.md),
            _actionTile(
              icon: Icons.person_outline,
              title: 'Open Detailed Profile',
              subtitle: 'View and edit your complete account details',
              onTap: () => context.push('/profile/buyer'),
            ),
            const SizedBox(height: AppSpacing.xs),
            _actionTile(
              icon: Icons.support_agent_outlined,
              title: 'Report to Support Team',
              subtitle: 'Get help for account, order, or payment issues',
              onTap: () => context.push('/support/report'),
            ),
            const SizedBox(height: AppSpacing.xs),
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

  Widget _profileLine(IconData icon, String text) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Expanded(child: Text(text)),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon) {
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
