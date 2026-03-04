import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/get_started_page.dart';
import '../../features/auth/presentation/forgot_password_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/dashboard/presentation/buyer_dashboard_page.dart';
import '../../features/dashboard/presentation/seller_dashboard_page.dart';
import '../../features/marketplace/presentation/cart_page.dart';
import '../../features/marketplace/presentation/checkout_page.dart';
import '../../features/marketplace/presentation/product_details_page.dart';
import '../../features/marketplace/domain/marketplace_product.dart';
import '../../features/marketplace/presentation/wishlist_page.dart';
import '../../features/profile/presentation/buyer_profile_page.dart';
import '../../features/profile/presentation/seller_profile_page.dart';
import '../../features/driver/presentation/driver_hub_page.dart';
import '../../features/seller/presentation/seller_pending_approval_page.dart';
import '../../features/seller/presentation/seller_store_page.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const GetStartedPage()),
    GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
    GoRoute(
      path: '/forgot-password',
      builder: (context, state) {
        final email = state.uri.queryParameters['email'];
        return ForgotPasswordPage(initialEmail: email);
      },
    ),
    GoRoute(
      path: '/register',
      builder: (context, state) => const RegisterPage(),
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
      path: '/dashboard/buyer',
      builder: (context, state) => const BuyerDashboardPage(),
    ),
    GoRoute(
      path: '/dashboard/seller',
      builder: (context, state) => const SellerDashboardPage(),
    ),
    GoRoute(
      path: '/driver',
      builder: (context, state) => const DriverHubPage(),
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
      path: '/marketplace/wishlist',
      builder: (context, state) => const WishlistPage(),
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
