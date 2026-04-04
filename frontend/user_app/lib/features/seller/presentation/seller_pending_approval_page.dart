// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../data/seller_repository.dart';

class SellerPendingApprovalPage extends StatefulWidget {
  const SellerPendingApprovalPage({super.key});

  @override
  State<SellerPendingApprovalPage> createState() =>
      _SellerPendingApprovalPageState();
}

class _SellerPendingApprovalPageState extends State<SellerPendingApprovalPage> {
  final _sellerRepository = SellerRepository();
  Timer? _timer;
  bool _checking = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _checkAndRedirect();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      _checkAndRedirect();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _checkAndRedirect() async {
    if (!mounted) return;
    if (_checking == false) {
      setState(() {
        _checking = true;
        _error = null;
      });
    }

    try {
      final store = await _sellerRepository.getMyStore();
      final approved = SellerRepository.extractIsApproved(store);

      if (!mounted) return;
      if (approved) {
        _timer?.cancel();
        context.go('/dashboard/seller');
        return;
      }
    } catch (e) {
      String? message;
      if (e is DioException && e.response?.statusCode == 404) {
        message = 'No seller store found for this account.';
      }
      if (!mounted) return;
      setState(() {
        _error = message;
      });
    } finally {
      if (mounted) {
        setState(() => _checking = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: pagePadding(context),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton.filledTonal(
                  onPressed: () => context.go('/dashboard/buyer'),
                  icon: const Icon(Icons.arrow_back_outlined),
                  tooltip: 'Back to buyer home',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              const PremiumSectionTitle(
                title: 'Store Submitted',
                subtitle: 'Wait until approved by admin panel',
              ),
              const SizedBox(height: AppSpacing.md),
              PremiumSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.hourglass_top_outlined),
                        const SizedBox(width: AppSpacing.sm),
                        Expanded(
                          child: Text(
                            'Your seller store is under review.',
                            style: Theme.of(context).textTheme.titleMedium
                                ?.copyWith(fontWeight: FontWeight.w700),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    const Text(
                      'We will automatically open your seller dashboard once the admin approves your store.',
                    ),
                    if (_error != null) ...[
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        _error!,
                        style: TextStyle(
                          color: Theme.of(context).colorScheme.error,
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    Row(
                      children: [
                        if (_checking) ...[
                          const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                          const SizedBox(width: AppSpacing.sm),
                        ],
                        Text(
                          _checking ? 'Checking approval status…' : 'Waiting…',
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
