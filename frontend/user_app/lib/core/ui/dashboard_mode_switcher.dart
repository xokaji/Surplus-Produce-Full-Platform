import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/admin/data/admin_repository.dart';
import '../../features/seller/data/seller_repository.dart';
import '../../features/user/data/user_repository.dart';
import '../network/api_error_formatter.dart';
import '../services/auth_session_service.dart';
import '../services/token_service.dart';

enum DashboardMode { buyer, seller, driver }

class DashboardModeSwitcher extends StatefulWidget {
  const DashboardModeSwitcher({
    super.key,
    required this.currentMode,
    this.compact = false,
  });

  /// Compact pill variant designed for AppBar `actions:` in Buyer, Seller, and
  /// Driver shells so multi-role users can switch roles in 1 tap.
  const DashboardModeSwitcher.compact({
    super.key,
    required this.currentMode,
  }) : compact = true;

  final DashboardMode currentMode;
  final bool compact;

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
      final uid = AuthSessionService.currentUser?.uid;
      await TokenService.saveLastLogoutMode(_modeLabel(mode), userKey: uid);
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
          AuthSessionService.currentUser?.uid;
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
      final msg = ApiErrorFormatter.format(
        e,
        fallback: 'Unable to switch role right now.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) {
        setState(() {
          _switching = false;
          _pendingMode = null;
        });
      }
    }
  }

  Future<void> _openRoleSheet() async {
    if (_switching) return;
    final picked = await showModalBottomSheet<DashboardMode>(
      context: context,
      showDragHandle: true,
      backgroundColor: Colors.white,
      builder: (sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 18),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Switch Active Role',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Move seamlessly between Buyer, Seller, and Driver workspaces.',
                  style: TextStyle(fontSize: 13, color: Color(0xFF64748B)),
                ),
                const SizedBox(height: 12),
                for (final mode in DashboardMode.values)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: ListTile(
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                        side: BorderSide(
                          color: mode == widget.currentMode
                              ? const Color(0xFF1F7A4D)
                              : const Color(0xFFE2E8F0),
                          width: mode == widget.currentMode ? 1.5 : 1,
                        ),
                      ),
                      tileColor: mode == widget.currentMode
                          ? const Color(0xFFECFDF5)
                          : const Color(0xFFF8FAFC),
                      leading: Icon(
                        _modeIcon(mode),
                        color: mode == widget.currentMode
                            ? const Color(0xFF1F7A4D)
                            : const Color(0xFF475569),
                      ),
                      title: Text(
                        _modeLabel(mode),
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: mode == widget.currentMode
                              ? const Color(0xFF065F46)
                              : const Color(0xFF0F172A),
                        ),
                      ),
                      subtitle: Text(
                        _modeSubtitle(mode),
                        style: const TextStyle(fontSize: 12),
                      ),
                      trailing: mode == widget.currentMode
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: Color(0xFF1F7A4D),
                            )
                          : const Icon(Icons.chevron_right_rounded),
                      onTap: () => Navigator.of(sheetContext).pop(mode),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );

    if (picked != null && mounted) {
      await _switchMode(picked);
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

  String _modeSubtitle(DashboardMode mode) {
    switch (mode) {
      case DashboardMode.buyer:
        return 'Browse surplus produce, rescue deals & track orders';
      case DashboardMode.seller:
        return 'Manage store listings, AI pricing & pickup/delivery orders';
      case DashboardMode.driver:
        return 'Accept nearby deliveries, navigate routes & track earnings';
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      final active = _pendingMode ?? widget.currentMode;
      return Semantics(
        button: true,
        label: 'Switch active role, currently ${_modeLabel(active)}',
        child: Material(
          color: Colors.transparent,
          child: InkWell(
            onTap: _switching ? null : _openRoleSheet,
            borderRadius: BorderRadius.circular(999),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 40),
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFECFDF5),
                  borderRadius: BorderRadius.circular(999),
                  border: Border.all(color: const Color(0xFFA7F3D0)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_switching)
                      const SizedBox(
                        width: 14,
                        height: 14,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Color(0xFF1F7A4D),
                        ),
                      )
                    else
                      Icon(
                        _modeIcon(active),
                        size: 15,
                        color: const Color(0xFF1F7A4D),
                      ),
                    const SizedBox(width: 5),
                    Text(
                      _modeLabel(active),
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF065F46),
                      ),
                    ),
                    const SizedBox(width: 2),
                    const Icon(
                      Icons.unfold_more_rounded,
                      size: 15,
                      color: Color(0xFF1F7A4D),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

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
              padding: const EdgeInsets.symmetric(vertical: 6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 260),
                curve: Curves.easeOutCubic,
                height: 48,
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
