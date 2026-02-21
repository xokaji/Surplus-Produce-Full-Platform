// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../admin/data/admin_repository.dart';
import '../../user/data/user_repository.dart';

class BuyerDashboardPage extends StatefulWidget {
  const BuyerDashboardPage({super.key});

  @override
  State<BuyerDashboardPage> createState() => _BuyerDashboardPageState();
}

class _BuyerDashboardPageState extends State<BuyerDashboardPage> {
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
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Buyer Dashboard'),
        actions: [
          IconButton(
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Text('Marketplace, products, and orders go here.'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _switching ? null : _switchToSeller,
              child: _switching
                  ? const CircularProgressIndicator()
                  : const Text('Switch to Seller'),
            ),
          ],
        ),
      ),
    );
  }
}
