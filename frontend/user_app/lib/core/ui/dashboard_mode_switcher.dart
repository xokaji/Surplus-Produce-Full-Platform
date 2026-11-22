// ignore_for_file: use_build_context_synchronously

import 'package:dio/dio.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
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

  const DashboardModeSwitcher.compact({
    super.key,
    required this.currentMode,
  }) : compact = true;

  final DashboardMode currentMode;
  final bool compact;

  static bool _isRoleSheetOpen = false;

  /// Bottom navigation Profile destination that opens the Profile tab on a
  /// normal tap and opens the Role Switcher bottom sheet on a long-press.
  static Widget profileDestination(
    BuildContext context, {
    required DashboardMode currentMode,
  }) {
    return _ProfileLongPressDestination(currentMode: currentMode);
  }

  /// Displays the Botanical Mint Role & Workspace Switcher bottom sheet.
  static Future<void> showRoleSwitcherSheet(
    BuildContext context, {
    required DashboardMode currentMode,
  }) async {
    if (_isRoleSheetOpen) return;
    _isRoleSheetOpen = true;
    DashboardMode? picked;
    try {
      picked = await showModalBottomSheet<DashboardMode>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (sheetContext) {
        final bottomPadding = MediaQuery.paddingOf(sheetContext).bottom;
        return Container(
          padding: EdgeInsets.fromLTRB(16, 10, 16, 18 + bottomPadding),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(26)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 5,
                  decoration: BoxDecoration(
                    color: const Color(0xFFCBD5E1),
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.fromLTRB(14, 12, 12, 12),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFEAF6EE), Color(0xFFDDF4E6)],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: const Color(0xFFB7E4C7)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                        color: const Color(0xFF1F7A4D),
                        borderRadius: BorderRadius.circular(11),
                      ),
                      child: const Icon(
                        Icons.swap_horiz_rounded,
                        color: Colors.white,
                        size: 21,
                      ),
                    ),
                    const SizedBox(width: 11),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Switch Workspace Role',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          SizedBox(height: 2),
                          Text(
                            'Jump directly to Buyer, Seller, or Driver',
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF166534),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              for (final mode in DashboardMode.values)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(14),
                    onTap: () => Navigator.of(sheetContext).pop(mode),
                    child: Ink(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: mode == currentMode
                            ? const Color(0xFFEAF6EE)
                            : const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: mode == currentMode
                              ? const Color(0xFF1F7A4D)
                              : const Color(0xFFE2E8F0),
                          width: mode == currentMode ? 1.5 : 1,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 38,
                            height: 38,
                            decoration: BoxDecoration(
                              color: mode == currentMode
                                  ? const Color(0xFF1F7A4D)
                                  : const Color(0xFFE2E8F0),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Icon(
                              modeIcon(mode),
                              size: 19,
                              color: mode == currentMode
                                  ? Colors.white
                                  : const Color(0xFF475569),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  modeTitle(mode),
                                  style: TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w800,
                                    color: mode == currentMode
                                        ? const Color(0xFF14532D)
                                        : const Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  modeSubtitle(mode),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w500,
                                    color: mode == currentMode
                                        ? const Color(0xFF166534)
                                        : const Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          if (mode == currentMode)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFDCFCE7),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: const Text(
                                'Active',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF15803D),
                                ),
                              ),
                            )
                          else
                            const Icon(
                              Icons.chevron_right_rounded,
                              color: Color(0xFF94A3B8),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
    } finally {
      _isRoleSheetOpen = false;
    }

    if (picked != null && picked != currentMode && context.mounted) {
      await switchRole(context, targetMode: picked);
    }
  }

  /// Executes role switching and onboarding routing for Buyer, Seller, or Driver.
  static Future<void> switchRole(
    BuildContext context, {
    required DashboardMode targetMode,
  }) async {
    final adminRepository = AdminRepository();
    final userRepository = UserRepository();
    final sellerRepository = SellerRepository();

    try {
      await adminRepository.switchMode(modeLabel(targetMode));
      final uid = AuthSessionService.currentUser?.uid;
      await TokenService.saveLastLogoutMode(modeLabel(targetMode), userKey: uid);
      if (!context.mounted) return;

      if (targetMode == DashboardMode.buyer) {
        context.go('/dashboard/buyer');
        return;
      }

      if (targetMode == DashboardMode.driver) {
        context.go('/driver');
        return;
      }

      final user = await userRepository.getCurrentUser();
      final userKey =
          UserRepository.extractUserStorageKey(user) ??
          AuthSessionService.currentUser?.uid;
      final localHasSellerStore = await TokenService.getHasSellerStoreCreated(
        userKey: userKey,
      );

      if (!context.mounted) return;

      final hasSellerStoreFromApi = UserRepository.extractHasSellerStore(user);
      final hasSellerStore = hasSellerStoreFromApi || localHasSellerStore;
      final profileCompleted = UserRepository.extractProfileCompleted(user);

      if (hasSellerStoreFromApi && !localHasSellerStore) {
        await TokenService.saveHasSellerStoreCreated(true, userKey: userKey);
      }
      if (!context.mounted) return;

      if (!profileCompleted) {
        context.go('/profile/buyer');
      } else if (!hasSellerStore) {
        context.go('/seller/create-store');
      } else {
        try {
          final store = await sellerRepository.getMyStore();
          final isApproved = SellerRepository.extractIsApproved(store);
          if (!context.mounted) return;
          context.go(
            isApproved ? '/dashboard/seller' : '/seller/pending-approval',
          );
        } catch (e) {
          if (!context.mounted) return;
          if (e is DioException && e.response?.statusCode == 404) {
            context.go('/seller/create-store');
          } else {
            context.go('/seller/pending-approval');
          }
        }
      }
    } catch (e) {
      if (!context.mounted) return;
      final msg = ApiErrorFormatter.format(
        e,
        fallback: 'Unable to switch role right now.',
      );
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    }
  }

  static String modeLabel(DashboardMode mode) {
    switch (mode) {
      case DashboardMode.buyer:
        return 'Buyer';
      case DashboardMode.seller:
        return 'Seller';
      case DashboardMode.driver:
        return 'Driver';
    }
  }

  static String modeTitle(DashboardMode mode) {
    switch (mode) {
      case DashboardMode.buyer:
        return 'Buyer Workspace';
      case DashboardMode.seller:
        return 'Seller Hub';
      case DashboardMode.driver:
        return 'Driver Hub';
    }
  }

  static String modeSubtitle(DashboardMode mode) {
    switch (mode) {
      case DashboardMode.buyer:
        return 'Browse surplus produce, rescue deals & track orders';
      case DashboardMode.seller:
        return 'Manage store listings, pricing & pickup/delivery orders';
      case DashboardMode.driver:
        return 'Accept nearby deliveries, navigate routes & track earnings';
    }
  }

  static IconData modeIcon(DashboardMode mode) {
    switch (mode) {
      case DashboardMode.buyer:
        return Icons.shopping_bag_outlined;
      case DashboardMode.seller:
        return Icons.storefront_outlined;
      case DashboardMode.driver:
        return Icons.local_shipping_outlined;
    }
  }

  @override
  State<DashboardModeSwitcher> createState() => _DashboardModeSwitcherState();
}

class _DashboardModeSwitcherState extends State<DashboardModeSwitcher> {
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
      await DashboardModeSwitcher.switchRole(context, targetMode: mode);
    } finally {
      if (mounted) {
        setState(() {
          _switching = false;
          _pendingMode = null;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (widget.compact) {
      return const SizedBox.shrink();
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
                                        DashboardModeSwitcher.modeIcon(mode),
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
                                        child: Text(
                                          DashboardModeSwitcher.modeLabel(mode),
                                        ),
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
}

class _ProfileLongPressDestination extends StatelessWidget {
  const _ProfileLongPressDestination({required this.currentMode});

  final DashboardMode currentMode;

  void _openRoleSwitcher(BuildContext context) {
    HapticFeedback.mediumImpact();
    DashboardModeSwitcher.showRoleSwitcherSheet(
      context,
      currentMode: currentMode,
    );
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      onSecondaryTap: () => _openRoleSwitcher(context),
      child: RawGestureDetector(
        behavior: HitTestBehavior.opaque,
        gestures: <Type, GestureRecognizerFactory>{
          LongPressGestureRecognizer:
              GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
                () => LongPressGestureRecognizer(
                  duration: const Duration(milliseconds: 400),
                ),
                (LongPressGestureRecognizer instance) {
                  instance.onLongPress = () => _openRoleSwitcher(context);
                },
              ),
        },
        child: const NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person_rounded),
          label: 'Profile',
          // Empty string disables NavigationDestination's internal Tooltip so
          // its LongPressGestureRecognizer does not steal the long-press.
          tooltip: '',
        ),
      ),
    );
  }
}
