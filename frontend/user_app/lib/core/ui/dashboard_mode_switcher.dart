import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/data/admin_repository.dart';
import '../../features/seller/data/seller_repository.dart';
import '../../features/user/data/user_repository.dart';
import '../services/token_service.dart';

enum DashboardMode { buyer, seller, driver }

class DashboardModeSwitcher extends StatefulWidget {
  const DashboardModeSwitcher({super.key, required this.currentMode});

  final DashboardMode currentMode;

  @override
  State<DashboardModeSwitcher> createState() => _DashboardModeSwitcherState();
}

class _DashboardModeSwitcherState extends State<DashboardModeSwitcher> {
  final _adminRepository = AdminRepository();
  final _userRepository = UserRepository();
  final _sellerRepository = SellerRepository();

  bool _switching = false;
  DashboardMode? _pendingMode;

  Future<void> _switchMode(DashboardMode mode) async {
    if (_switching) return;
    if (mode == widget.currentMode) return;

    setState(() {
      _switching = true;
      _pendingMode = mode;
    });

    try {
      await _adminRepository.switchMode(_modeLabel(mode));
      if (!mounted) return;

      if (mode == DashboardMode.buyer) {
        context.go('/dashboard/buyer');
        return;
      }

      if (mode == DashboardMode.driver) {
        context.go('/driver');
        return;
      }

      final user = await _userRepository.getCurrentUser();
      final userKey =
          UserRepository.extractUserStorageKey(user) ??
          FirebaseAuth.instance.currentUser?.uid;
      final localHasSellerStore = await TokenService.getHasSellerStoreCreated(
        userKey: userKey,
      );

      if (!mounted) return;

      final hasSellerStoreFromApi = UserRepository.extractHasSellerStore(user);
      final hasSellerStore = hasSellerStoreFromApi || localHasSellerStore;
      final profileCompleted = UserRepository.extractProfileCompleted(user);

      if (hasSellerStoreFromApi && !localHasSellerStore) {
        await TokenService.saveHasSellerStoreCreated(true, userKey: userKey);
      }
      if (!mounted) return;

      if (!profileCompleted) {
        context.go('/profile/buyer');
      } else if (!hasSellerStore) {
        context.go('/seller/create-store');
      } else {
        try {
          final store = await _sellerRepository.getMyStore();
          final isApproved = SellerRepository.extractIsApproved(store);
          if (!mounted) return;
          context.go(
            isApproved ? '/dashboard/seller' : '/seller/pending-approval',
          );
        } catch (e) {
          if (!mounted) return;
          if (e is DioException && e.response?.statusCode == 404) {
            context.go('/seller/create-store');
          } else {
            context.go('/seller/pending-approval');
          }
        }
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Switch mode failed: $e')));
    } finally {
      if (mounted) {
        setState(() {
          _switching = false;
          _pendingMode = null;
        });
      }
    }
  }

  String _modeLabel(DashboardMode mode) {
    switch (mode) {
      case DashboardMode.buyer:
        return 'Buyer';
      case DashboardMode.seller:
        return 'Seller';
      case DashboardMode.driver:
        return 'Driver';
    }
  }

  @override
  Widget build(BuildContext context) {
    const options = <DashboardMode>[
      DashboardMode.buyer,
      DashboardMode.seller,
      DashboardMode.driver,
    ];

    var selected = _pendingMode ?? widget.currentMode;
    if (!options.contains(selected)) {
      selected = options.first;
    }
    final selectedIndex = options
        .indexOf(selected)
        .clamp(0, options.length - 1);

    return Opacity(
      opacity: _switching ? 0.7 : 1,
      child: IgnorePointer(
        ignoring: _switching,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final width = constraints.maxWidth;
            final segmentWidth = width / options.length;

            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                height: 44,
                decoration: BoxDecoration(
                  color: const Color(0xFFE2E8F0),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Stack(
                  children: [
                    AnimatedPositioned(
                      duration: const Duration(milliseconds: 260),
                      curve: Curves.easeOutCubic,
                      left: selectedIndex * segmentWidth,
                      top: 0,
                      bottom: 0,
                      width: segmentWidth,
                      child: Padding(
                        padding: const EdgeInsets.all(4),
                        child: Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            boxShadow: const [
                              BoxShadow(
                                color: Color(0x220F172A),
                                blurRadius: 8,
                                offset: Offset(0, 2),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    Row(
                      children: options
                          .map(
                            (mode) => Expanded(
                              child: InkWell(
                                borderRadius: BorderRadius.circular(14),
                                onTap: () => _switchMode(mode),
                                child: Center(
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Icon(
                                        _modeIcon(mode),
                                        size: 16,
                                        color: mode == selected
                                            ? const Color(0xFF0F172A)
                                            : const Color(0xFF64748B),
                                      ),
                                      const SizedBox(width: 6),
                                      AnimatedDefaultTextStyle(
                                        duration: const Duration(
                                          milliseconds: 180,
                                        ),
                                        style: TextStyle(
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: mode == selected
                                              ? const Color(0xFF0F172A)
                                              : const Color(0xFF64748B),
                                        ),
                                        child: Text(_modeLabel(mode)),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  IconData _modeIcon(DashboardMode mode) {
    switch (mode) {
      case DashboardMode.buyer:
        return Icons.shopping_bag_outlined;
      case DashboardMode.seller:
        return Icons.storefront_outlined;
      case DashboardMode.driver:
        return Icons.local_shipping_outlined;
    }
  }
}
