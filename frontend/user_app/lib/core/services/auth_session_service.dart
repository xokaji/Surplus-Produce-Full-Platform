import 'dart:async';
import 'dart:ui';

import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../features/driver/application/driver_controller.dart';
import '../../features/marketplace/application/marketplace_store.dart';
import '../../features/seller/data/seller_repository.dart';
import '../../features/user/data/user_repository.dart';
import 'token_service.dart';

class AuthSessionService {
  /// Guard set while `LoginPage` or `RegisterPage` is mid-flight so router
  /// auth-state listeners don't prematurely redirect before `/users/register`
  /// or `/users/me` completes.
  static bool isAuthFlowInProgress = false;

  static final Set<FutureOr<void> Function()> _cleanupCallbacks =
      <FutureOr<void> Function()>{};

  static void registerCleanupCallback(FutureOr<void> Function() callback) {
    _cleanupCallbacks.add(callback);
  }

  static void unregisterCleanupCallback(FutureOr<void> Function() callback) {
    _cleanupCallbacks.remove(callback);
  }

  static User? get currentUser {
    try {
      if (Firebase.apps.isEmpty) return null;
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  /// Resolves the appropriate destination route for an authenticated `/users/me`
  /// payload, supporting Buyer, Seller (including pending/rejected/create-store),
  /// and Driver modes.
  static Future<String> resolvePostAuthRoute(
    Map<String, dynamic> user, {
    SellerRepository? sellerRepository,
  }) async {
    final requiresRegistration = user['requiresRegistration'] == true;
    if (requiresRegistration) {
      return '/register?from=login';
    }

    final profileCompleted = UserRepository.extractProfileCompleted(user);
    if (!profileCompleted) {
      return '/profile/buyer';
    }

    final uid =
        UserRepository.extractUserStorageKey(user) ?? currentUser?.uid;
    final lastLogoutMode = await TokenService.getLastLogoutMode(userKey: uid);

    final lastModeRaw = user['lastActiveMode'] ?? user['LastActiveMode'];
    final backendMode = _normalizeMode(lastModeRaw);

    final effectiveMode = (lastLogoutMode != null && lastLogoutMode.isNotEmpty)
        ? lastLogoutMode
        : backendMode;

    if (effectiveMode == 'driver') {
      return '/driver';
    }

    if (effectiveMode == 'seller') {
      final repo = sellerRepository ?? SellerRepository();
      try {
        final store = await repo.getMyStore();
        final isApproved = SellerRepository.extractIsApproved(store);
        return isApproved ? '/dashboard/seller' : '/seller/pending-approval';
      } catch (e) {
        if (e is DioException && e.response?.statusCode == 404) {
          return '/seller/create-store';
        }
        return '/seller/pending-approval';
      }
    }

    unawaited(MarketplaceStore.instance.refreshForShopOpen());
    return '/dashboard/buyer';
  }

  static String _normalizeMode(Object? raw) {
    if (raw is num) {
      final code = raw.toInt();
      if (code == 1) return 'seller';
      if (code == 2) return 'driver';
      return 'buyer';
    }
    final text = (raw ?? '').toString().trim().toLowerCase();
    if (text == '1' || text == 'seller') return 'seller';
    if (text == '2' || text == 'driver') return 'driver';
    return 'buyer';
  }

  static Future<void> logoutAndRedirect(
    BuildContext context, {
    required String mode,
  }) async {
    if (!context.mounted) return;

    ProviderContainer? container;
    try {
      container = ProviderScope.containerOf(context, listen: false);
    } catch (_) {
      container = null;
    }

    showGeneralDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierLabel: 'Signing out',
      barrierColor: Colors.transparent,
      transitionDuration: const Duration(milliseconds: 180),
      pageBuilder: (dialogContext, _, _) {
        return Stack(
          children: [
            Positioned.fill(
              child: BackdropFilter(
                filter: ImageFilter.blur(sigmaX: 7, sigmaY: 7),
                child: Container(color: Colors.black.withValues(alpha: 0.20)),
              ),
            ),
            Center(
              child: Material(
                color: Colors.transparent,
                child: Container(
                  width: 280,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 16,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFE2E8F0)),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x1F0F172A),
                        blurRadius: 18,
                        offset: Offset(0, 10),
                      ),
                    ],
                  ),
                  child: const Row(
                    children: [
                      SizedBox(
                        width: 20,
                        height: 20,
                        child: CircularProgressIndicator(strokeWidth: 2.2),
                      ),
                      SizedBox(width: 12),
                      Expanded(
                        child: Text(
                          'Signing you out securely...',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        );
      },
    );

    await Future.wait([
      _finishLogout(mode, container: container),
      Future<void>.delayed(const Duration(milliseconds: 500)),
    ]);

    if (!context.mounted) return;
    Navigator.of(context, rootNavigator: true).maybePop();
    context.go('/login?from=logout');
  }

  static Future<void> _finishLogout(
    String mode, {
    ProviderContainer? container,
  }) async {
    final uid = currentUser?.uid;

    try {
      await TokenService.saveLastLogoutMode(mode, userKey: uid);
    } catch (_) {}

    try {
      await TokenService.clearToken();
    } catch (_) {}

    // Clear Buyer cart, products, filters & active GPS stream so User B never
    // sees User A's cart or cached marketplace session.
    try {
      MarketplaceStore.instance.resetSession();
    } catch (_) {}

    // Run registered session cleanup callbacks (e.g. Driver GPS stream / pollers).
    final callbacks = List<FutureOr<void> Function()>.from(_cleanupCallbacks);
    for (final callback in callbacks) {
      try {
        await callback();
      } catch (_) {}
    }

    // Invalidate Riverpod driver controller state if mounted.
    if (container != null) {
      try {
        container.invalidate(driverControllerProvider);
      } catch (_) {}
    }

    try {
      if (Firebase.apps.isNotEmpty) {
        await FirebaseAuth.instance
            .signOut()
            .timeout(const Duration(seconds: 3));
      }
    } catch (_) {}
  }
}
