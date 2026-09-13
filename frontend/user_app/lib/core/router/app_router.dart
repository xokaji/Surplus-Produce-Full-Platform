import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/get_started_page.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_guide_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/dashboard/presentation/buyer_dashboard_page.dart';
import '../../features/dashboard/presentation/seller_dashboard_page.dart';
import '../../features/marketplace/presentation/cart_page.dart';
import '../../features/marketplace/presentation/checkout_page.dart';
import '../../features/marketplace/presentation/product_details_page.dart';
import '../../features/marketplace/domain/marketplace_product.dart';

import '../../features/profile/presentation/buyer_profile_page.dart';
import '../../features/profile/presentation/driver_profile_page.dart';
import '../../features/profile/presentation/seller_profile_page.dart';
import '../../features/driver/presentation/driver_hub_page.dart';
import '../../features/support/presentation/support_report_page.dart';
import '../../features/seller/presentation/seller_pending_approval_page.dart';
import '../../features/seller/presentation/seller_store_page.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const GetStartedPage()),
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
      builder: (context, state) => const SupportReportPage(),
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
