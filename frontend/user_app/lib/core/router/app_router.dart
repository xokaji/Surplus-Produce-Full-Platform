import 'dart:async';

import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/get_started_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_guide_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/dashboard/presentation/buyer_dashboard_page.dart';
import '../../features/dashboard/presentation/seller_dashboard_page.dart';
import '../../features/driver/presentation/driver_hub_page.dart';
import '../../features/marketplace/domain/marketplace_product.dart';
import '../../features/marketplace/presentation/cart_page.dart';
import '../../features/marketplace/presentation/checkout_page.dart';
import '../../features/marketplace/presentation/product_details_page.dart';
import '../../features/payments/presentation/wallet_payouts_page.dart';
import '../../features/profile/presentation/buyer_profile_page.dart';
import '../../features/profile/presentation/driver_profile_page.dart';
import '../../features/profile/presentation/seller_profile_page.dart';
import '../../features/seller/presentation/seller_pending_approval_page.dart';
import '../../features/seller/presentation/seller_store_page.dart';
import '../../features/support/presentation/support_report_page.dart';
import '../services/auth_session_service.dart';

class _RouterAuthRefreshNotifier extends ChangeNotifier {
  _RouterAuthRefreshNotifier() {
    _tryAttach();
  }

  StreamSubscription<User?>? _sub;

  void _tryAttach() {
    if (_sub != null) return;
    try {
      if (Firebase.apps.isNotEmpty) {
        _sub = FirebaseAuth.instance.authStateChanges().listen((_) {
          notifyListeners();
        });
      }
    } catch (_) {
      // Safe no-op in unit/widget test environments without Firebase init.
    }
  }

  void ensureAttached() => _tryAttach();

  @override
  void dispose() {
    _sub?.cancel();
    super.dispose();
  }
}

final _authRefreshNotifier = _RouterAuthRefreshNotifier();

bool _isProtectedPath(String path) {
  const protectedPrefixes = <String>[
    '/dashboard',
    '/home',
    '/seller',
    '/driver',
    '/marketplace',
    '/cart',
    '/checkout',
    '/profile',
    '/complete-profile',
    '/support',
  ];
  for (final prefix in protectedPrefixes) {
    if (path == prefix || path.startsWith('$prefix/')) {
      return true;
    }
  }
  return false;
}

final appRouter = GoRouter(
  initialLocation: '/',
  refreshListenable: _authRefreshNotifier,
  redirect: (context, state) {
    _authRefreshNotifier.ensureAttached();
    final path = state.matchedLocation;

    final isAuthenticated = AuthSessionService.currentUser != null;

    if (_isProtectedPath(path) && !isAuthenticated) {
      return '/login';
    }

    // Alias canonical routes while keeping all existing internal paths working.
    if (path == '/home') return '/dashboard/buyer';
    if (path == '/seller') return '/dashboard/seller';
    if (path == '/cart') return '/marketplace/cart';
    if (path == '/checkout') return '/marketplace/checkout';
    if (path == '/complete-profile' || path == '/profile') {
      return '/profile/buyer';
    }
    if (path == '/support') return '/support/report';

    // Redirect already-signed-in users away from `/login` or `/register` unless
    // an active login/registration submission is still completing.
    if (isAuthenticated && !AuthSessionService.isAuthFlowInProgress) {
      final fromLogin = state.uri.queryParameters['from'] == 'login';
      if (path == '/login' ||
          path == '/register-guide' ||
          (path == '/register' && !fromLogin)) {
        return '/';
      }
    }

    return null;
  },
  routes: [
    GoRoute(path: '/', builder: (context, state) => const GetStartedPage()),
    GoRoute(
      path: '/home',
      redirect: (context, state) => '/dashboard/buyer',
    ),
    GoRoute(
      path: '/seller',
      redirect: (context, state) => '/dashboard/seller',
    ),
    GoRoute(
      path: '/cart',
      redirect: (context, state) => '/marketplace/cart',
    ),
    GoRoute(
      path: '/checkout',
      redirect: (context, state) => '/marketplace/checkout',
    ),
    GoRoute(
      path: '/complete-profile',
      redirect: (context, state) => '/profile/buyer',
    ),
    GoRoute(
      path: '/support',
      redirect: (context, state) => '/support/report',
    ),
    GoRoute(
      path: '/login',
      pageBuilder: (context, state) {
        final from = state.uri.queryParameters['from'];
        final beginOffset = switch (from) {
          'register' => const Offset(-0.22, 0),
          'logout' => const Offset(0, 0.18),
          _ => const Offset(0.22, 0),
        };
        return _buildAuthTransitionPage(
          state: state,
          beginOffset: beginOffset,
          child: const LoginPage(),
        );
      },
    ),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) {
        final email = state.uri.queryParameters['email'];
        return ForgotPasswordPage(initialEmail: email);
      },
    ),
    GoRoute(
      path: '/register',
      pageBuilder: (context, state) {
        final from = state.uri.queryParameters['from'];
        final beginOffset = from == 'login'
            ? const Offset(0.22, 0)
            : const Offset(-0.22, 0);
        return _buildAuthTransitionPage(
          state: state,
          beginOffset: beginOffset,
          child: const RegisterPage(),
        );
      },
    ),
    GoRoute(
      path: '/register-guide',
      pageBuilder: (context, state) {
        final from = state.uri.queryParameters['from'];
        final beginOffset = from == 'login'
            ? const Offset(0.22, 0)
            : const Offset(-0.22, 0);
        return _buildAuthTransitionPage(
          state: state,
          beginOffset: beginOffset,
          child: const RegisterGuidePage(),
        );
      },
    ),
    GoRoute(
      path: '/profile/buyer',
      builder: (context, state) => const BuyerProfilePage(),
    ),
    GoRoute(
      path: '/profile/seller',
      builder: (context, state) => const SellerProfilePage(),
    ),
    GoRoute(
      path: '/profile/driver',
      builder: (context, state) => const DriverProfilePage(),
    ),
    GoRoute(
      path: '/support/report',
      builder: (context, state) {
        final qp = state.uri.queryParameters;
        return SupportReportPage(
          initialRole: qp['role'],
          initialPresetId: qp['preset'],
          initialView: qp['view'],
          initialOrderId: qp['orderId'],
        );
      },
    ),
    GoRoute(
      path: '/dashboard/buyer',
      builder: (context, state) => const BuyerDashboardPage(),
    ),
    GoRoute(
      path: '/dashboard/seller',
      builder: (context, state) => const SellerDashboardPage(),
    ),
    GoRoute(
      path: '/driver',
      builder: (context, state) {
        final tab = state.uri.queryParameters['tab']?.toLowerCase();
        final initialTabIndex = switch (tab) {
          'orders' => 1,
          'profile' => 2,
          _ => 0,
        };
        return DriverHubPage(initialTabIndex: initialTabIndex);
      },
    ),
    GoRoute(
      path: '/marketplace/cart',
      builder: (context, state) => const CartPage(),
    ),
    GoRoute(
      path: '/marketplace/checkout',
      builder: (context, state) => const CheckoutPage(),
    ),
    GoRoute(
      path: '/marketplace/product/:id',
      builder: (context, state) {
        final id = state.pathParameters['id'] ?? '';
        final extra = state.extra;
        final initial = extra is MarketplaceProduct ? extra : null;
        return ProductDetailsPage(productId: id, initial: initial);
      },
    ),
    GoRoute(
      path: '/seller/wallet',
      builder: (context, state) => const WalletPayoutsPage(role: 'Seller'),
    ),
    GoRoute(
      path: '/driver/wallet',
      builder: (context, state) => const WalletPayoutsPage(role: 'Driver'),
    ),
    GoRoute(
      path: '/seller/create-store',
      builder: (context, state) => const SellerStorePage(),
    ),
    GoRoute(
      path: '/seller/pending-approval',
      builder: (context, state) => const SellerPendingApprovalPage(),
    ),
    GoRoute(
      path: '/seller/create-store/details',
      builder: (context, state) {
        final data = state.extra;
        if (data is! SellerStorePageOneData) {
          return const SellerStorePage();
        }
        return SellerStoreDetailsPage(stepOneData: data);
      },
    ),
  ],
);

CustomTransitionPage<void> _buildAuthTransitionPage({
  required GoRouterState state,
  required Offset beginOffset,
  required Widget child,
}) {
  return CustomTransitionPage<void>(
    key: state.pageKey,
    child: child,
    transitionDuration: const Duration(milliseconds: 430),
    reverseTransitionDuration: const Duration(milliseconds: 360),
    transitionsBuilder: (context, animation, secondaryAnimation, child) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: Curves.easeOutCubic,
        reverseCurve: Curves.easeInCubic,
      );

      return FadeTransition(
        opacity: Tween<double>(begin: 0.0, end: 1.0).animate(curved),
        child: SlideTransition(
          position: Tween<Offset>(begin: beginOffset, end: Offset.zero).animate(
            CurvedAnimation(
              parent: animation,
              curve: Curves.easeOutQuart,
              reverseCurve: Curves.easeInQuart,
            ),
          ),
          child: child,
        ),
      );
    },
  );
}
