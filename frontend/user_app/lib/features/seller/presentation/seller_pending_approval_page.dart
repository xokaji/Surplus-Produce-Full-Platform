// ignore_for_file: use_build_context_synchronously

import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error_formatter.dart';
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
  bool _resubmitting = false;
  String? _error;
  Map<String, dynamic>? _store;

  @override
  void initState() {
    super.initState();
    _checkAndRedirect();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 5), (_) {
      _checkAndRedirect();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  int? _extractStatus(Map<String, dynamic>? store) {
    if (store == null) return null;
    final status = store['status'];
    if (status is num) return status.toInt();
    if (status is String) {
      final s = status.trim().toLowerCase();
      if (s == 'approved') return 1;
      if (s == 'rejected') return 2;
      if (s == 'suspended') return 3;
      return 0; // pending
    }
    return null;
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
      if (!mounted) return;
      setState(() {
        _store = store;
      });

      final approved = SellerRepository.extractIsApproved(store);
      if (approved) {
        _timer?.cancel();
        context.go('/dashboard/seller');
        return;
      }

      final statusCode = _extractStatus(store);
      if (statusCode == 2) {
        // Stop timer when rejected so it doesn't poll repeatedly
        _timer?.cancel();
      }
    } catch (e) {
      String? message;
      if (e is DioException && e.response?.statusCode == 404) {
        message = 'No seller store found for this account.';
      } else {
        message = ApiErrorFormatter.format(e);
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

  Future<void> _handleResubmit() async {
    setState(() {
      _resubmitting = true;
      _error = null;
    });

    try {
      final updated = await _sellerRepository.resubmitStore();
      if (!mounted) return;
      setState(() {
        _store = updated;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Store resubmitted for admin review!'),
          backgroundColor: Color(0xFF1E5E3A),
        ),
      );
      // Restart periodic checking
      _startTimer();
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiErrorFormatter.format(e);
      });
    } finally {
      if (mounted) {
        setState(() => _resubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final statusCode = _extractStatus(_store);
    final isRejected = statusCode == 2;
    final isSuspended = statusCode == 3;
    final rejectionReason = _store?['rejectionReason']?.toString().trim();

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
              PremiumSectionTitle(
                title: isRejected
                    ? 'Store Rejected'
                    : isSuspended
                        ? 'Store Suspended'
                        : 'Store Submitted',
                subtitle: isRejected
                    ? 'Review feedback and resubmit for approval'
                    : isSuspended
                        ? 'This store account has been deactivated'
                        : 'Wait until approved by admin panel',
              ),
              const SizedBox(height: AppSpacing.md),
              if (isRejected) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFCA5A5)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Row(
                        children: [
                          Icon(
                            Icons.error_outline_rounded,
                            color: Color(0xFFDC2626),
                            size: 26,
                          ),
                          SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Application Not Approved',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: Color(0xFF991B1B),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      Text(
                        rejectionReason != null && rejectionReason.isNotEmpty
                            ? 'Admin Feedback: "$rejectionReason"'
                            : 'Your store submission was rejected by our verification team.',
                        style: const TextStyle(
                          fontSize: 14,
                          color: Color(0xFF7F1D1D),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      const SizedBox(height: AppSpacing.md),
                      FilledButton.icon(
                        onPressed: _resubmitting ? null : _handleResubmit,
                        icon: _resubmitting
                            ? const SizedBox(
                                width: 16,
                                height: 16,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Icon(Icons.refresh_rounded),
                        label: Text(
                          _resubmitting
                              ? 'Resubmitting…'
                              : 'Resubmit for Review',
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFF1E5E3A),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else if (isSuspended) ...[
                Container(
                  padding: const EdgeInsets.all(AppSpacing.md),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFFFBEB),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: const Color(0xFFFCD34D)),
                  ),
                  child: const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.warning_amber_rounded,
                            color: Color(0xFFD97706),
                            size: 26,
                          ),
                          SizedBox(width: AppSpacing.sm),
                          Expanded(
                            child: Text(
                              'Store Account Suspended',
                              style: TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                                color: Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: AppSpacing.sm),
                      Text(
                        'This store account has been suspended by the platform administrator. Please contact customer support.',
                        style: TextStyle(
                          fontSize: 14,
                          color: Color(0xFF78350F),
                        ),
                      ),
                    ],
                  ),
                ),
              ] else ...[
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
              if (_error != null) ...[
                const SizedBox(height: AppSpacing.md),
                Container(
                  padding: const EdgeInsets.all(AppSpacing.sm),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF2F2),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    _error!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
