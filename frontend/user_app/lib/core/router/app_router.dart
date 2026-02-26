import 'package:go_router/go_router.dart';
import '../../features/auth/presentation/get_started_page.dart';
import '../../features/auth/presentation/login_page.dart';
import '../../features/auth/presentation/register_page.dart';
import '../../features/dashboard/presentation/buyer_dashboard_page.dart';
import '../../features/dashboard/presentation/seller_dashboard_page.dart';
import '../../features/marketplace/presentation/cart_page.dart';
import '../../features/marketplace/presentation/wishlist_page.dart';
import '../../features/profile/presentation/buyer_profile_page.dart';
import '../../features/seller/presentation/seller_pending_approval_page.dart';
import '../../features/seller/presentation/seller_store_page.dart';

final appRouter = GoRouter(
  initialLocation: '/',
  routes: [
    GoRoute(path: '/', builder: (context, state) => const GetStartedPage()),
    GoRoute(path: '/login', builder: (context, state) => const LoginPage()),
    GoRoute(path: '/register', builder: (context, state) => const RegisterPage()),
    GoRoute(
      path: '/profile/buyer',
      builder: (context, state) => const BuyerProfilePage(),
    ),
    GoRoute(
      path: '/dashboard/buyer',
      builder: (context, state) => const BuyerDashboardPage(),
    ),
    GoRoute(
      path: '/dashboard/seller',
      builder: (context, state) => const SellerDashboardPage(),
    ),
    GoRoute(path: '/marketplace/cart', builder: (context, state) => const CartPage()),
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
