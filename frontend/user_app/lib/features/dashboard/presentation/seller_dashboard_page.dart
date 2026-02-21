// ignore_for_file: use_build_context_synchronously

import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/services/token_service.dart';
import '../../admin/data/admin_repository.dart';

class SellerDashboardPage extends StatefulWidget {
  const SellerDashboardPage({super.key});

  @override
  State<SellerDashboardPage> createState() => _SellerDashboardPageState();
}

class _SellerDashboardPageState extends State<SellerDashboardPage> {
  final _adminRepository = AdminRepository();
  bool _switching = false;

  Future<void> _switchToBuyer() async {
    setState(() => _switching = true);

    try {
      await _adminRepository.switchMode('Buyer');
      if (!mounted) return;
      context.go('/dashboard/buyer');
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
    await TokenService.saveLastLogoutMode('seller');
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    context.go('/login');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Seller Dashboard'),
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
            const Text('Seller operations and store data go here.'),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _switching ? null : _switchToBuyer,
              child: _switching
                  ? const CircularProgressIndicator()
                  : const Text('Switch to Buyer'),
            ),
          ],
        ),
      ),
    );
  }
}
