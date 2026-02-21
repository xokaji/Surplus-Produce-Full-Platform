// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/services/token_service.dart';
import '../../../admin/data/admin_repository.dart';
import '../../../user/data/user_repository.dart';

class ProfileTab extends StatefulWidget {
  const ProfileTab({super.key});

  @override
  State<ProfileTab> createState() => _ProfileTabState();
}

class _ProfileTabState extends State<ProfileTab> {
  final _adminRepository = AdminRepository();
  final _userRepository = UserRepository();
  bool _switching = false;

  Future<void> _switchToSeller() async {
    setState(() => _switching = true);

    try {
      await _adminRepository.switchMode('Seller');
      final user = await _userRepository.getCurrentUser();
      if (!mounted) return;

      final hasSellerStore = user['hasSellerStore'] == true;
      final profileCompleted = user['profileCompleted'] == true;

      if (!profileCompleted) {
        context.go('/profile/buyer');
      } else if (hasSellerStore) {
        context.go('/dashboard/seller');
      } else {
        context.go('/seller/create-store');
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Switch mode failed: $e')),
      );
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
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text(
              'Profile',
              style: TextStyle(fontSize: 24, fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Buyer Account', style: TextStyle(fontWeight: FontWeight.bold)),
                  SizedBox(height: 6),
                  Text('Manage your buying experience and account settings.'),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _switching ? null : _switchToSeller,
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1B5E20),
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
              icon: _switching
                  ? const SizedBox(
                      height: 14,
                      width: 14,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.storefront_outlined),
              label: const Text('Switch to Seller Mode'),
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: () => context.go('/profile/buyer'),
              icon: const Icon(Icons.person_outline),
              label: const Text('Open Detailed Profile'),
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
