// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/token_service.dart';
import '../../../../core/ui/app_spacing.dart';
import '../../../../core/ui/premium_widgets.dart';
import '../../../admin/data/admin_repository.dart';
import '../../../seller/data/seller_repository.dart';
import '../../../user/data/user_repository.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _adminRepository = AdminRepository();
  final _userRepository = UserRepository();
  final _sellerRepository = SellerRepository();
  bool _switching = false;

  Future<void> _switchToSeller() async {
    setState(() => _switching = true);

    try {
      await _adminRepository.switchMode('Seller');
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
        setState(() => _switching = false);
      }
    }
  }

  Future<void> _logout() async {
    await TokenService.saveLastLogoutMode('buyer');
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: pagePadding(context),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const PremiumSectionTitle(
              title: 'Profile',
              subtitle: 'Manage your account and mode preferences',
            ),
            const SizedBox(height: AppSpacing.md),
            const PremiumSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Buyer Account',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 8),
                  Text('Manage your buying experience and account settings.'),
                ],
              ),
            ),
            const SizedBox(height: AppSpacing.md),
            PremiumPrimaryButton(
              onPressed: _switchToSeller,
              isLoading: _switching,
              leading: const Icon(Icons.storefront_outlined, size: 18),
              label: 'Switch to Seller Mode',
            ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: () => context.go('/profile/buyer'),
              icon: const Icon(Icons.person_outline),
              label: const Text('Open Detailed Profile'),
            ),
            const SizedBox(height: AppSpacing.xs),
            OutlinedButton.icon(
              onPressed: () => context.go('/driver'),
              icon: const Icon(Icons.delivery_dining_outlined),
              label: const Text('Driver Delivery Hub'),
            ),
            const Spacer(),
            OutlinedButton.icon(
              onPressed: _logout,
              icon: const Icon(Icons.logout),
              label: const Text('Logout'),
            ),
          ],
        ),
      ),
    );
  }
}
