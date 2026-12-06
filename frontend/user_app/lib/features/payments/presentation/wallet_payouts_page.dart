import 'dart:async';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:payhere_mobilesdk_flutter/payhere_mobilesdk_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../data/payment_wallet_repository.dart';
import '../domain/payment_models.dart';

/// Shared PayHere checkout sheet used from CheckoutPage and unpaid OrdersTab items.
Future<bool> showPayHerePaymentModal(
  BuildContext context, {
  required String orderId,
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _PayHereCheckoutSheet(orderId: orderId),
  );
  return result == true;
}

class _PayHereCheckoutSheet extends StatefulWidget {
  const _PayHereCheckoutSheet({required this.orderId});
  final String orderId;

  @override
  State<_PayHereCheckoutSheet> createState() => _PayHereCheckoutSheetState();
}

class _PayHereCheckoutSheetState extends State<_PayHereCheckoutSheet> {
  final _repo = PaymentWalletRepository.instance;
  PayHereCheckoutSession? _session;
  bool _loading = true;
  bool _launchingSdk = false;
  bool _pollingConfirmation = false;
  bool _pendingConfirmationNotice = false;
  bool _checking = false;
  bool _mocking = false;
  String? _statusNotice;
  String? _error;

  @override
  void initState() {
    super.initState();
    _initSession();
  }

  Future<void> _initSession() async {
    setState(() {
      _loading = true;
      _error = null;
      _statusNotice = null;
      _pendingConfirmationNotice = false;
    });
    try {
      final session = await _repo.initiatePayHereCheckout(widget.orderId);
      if (!mounted) return;
      setState(() {
        _session = session;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiErrorFormatter.format(e);
        _loading = false;
      });
    }
  }

  Future<void> _startPayment() async {
    final session = _session;
    if (session == null) return;

    if (kIsWeb) {
      await _launchWebBridge(session);
      return;
    }

    final mobileSecret = session.mobileMerchantSecret?.trim();
    if (mobileSecret == null || mobileSecret.isEmpty) {
      setState(() {
        _error =
            'PayHere Mobile App secret is not configured on the server yet. Add PayHereConfig:MobileMerchantSecret in appsettings.json and restart the API.';
        _statusNotice = null;
      });
      return;
    }

    setState(() {
      _launchingSdk = true;
      _error = null;
      _statusNotice = null;
      _pendingConfirmationNotice = false;
    });

    final paymentObject = <String, dynamic>{
      'sandbox': session.sandbox,
      'merchant_id': session.merchantId,
      'merchant_secret': mobileSecret,
      'notify_url': session.notifyUrl,
      'order_id': session.orderId,
      'items': (session.items != null && session.items!.trim().isNotEmpty)
          ? session.items!.trim()
          : session.itemsSummary,
      'amount': session.amountFormatted,
      'currency': session.currency,
      'first_name': session.firstName,
      'last_name': session.lastName,
      'email': session.email,
      'phone': session.phone,
      'address': session.address,
      'city': session.city,
      'country': session.country,
    };

    try {
      PayHere.startPayment(
        paymentObject,
        (paymentId) {
          if (!mounted) return;
          unawaited(_pollAfterSdkSuccess(paymentId));
        },
        (error) {
          if (!mounted) return;
          setState(() {
            _launchingSdk = false;
            _pollingConfirmation = false;
            _error = 'PayHere payment failed: $error';
          });
        },
        () {
          if (!mounted) return;
          setState(() {
            _launchingSdk = false;
            _pollingConfirmation = false;
            _statusNotice =
                'Payment was dismissed before completion. Tap Pay via PayHere to try again.';
          });
        },
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _launchingSdk = false;
        _error = 'Unable to launch PayHere SDK: ${ApiErrorFormatter.format(e)}';
      });
    }
  }

  Future<void> _pollAfterSdkSuccess(String paymentId) async {
    setState(() {
      _launchingSdk = false;
      _pollingConfirmation = true;
      _pendingConfirmationNotice = false;
      _error = null;
      _statusNotice =
          'Payment received (Ref: $paymentId). Confirming with Surplify...';
    });

    const maxAttempts = 6; // 6 x 2s = ~12 seconds
    for (var attempt = 0; attempt < maxAttempts; attempt++) {
      if (!mounted) return;
      try {
        final status = await _repo.getOrderPaymentStatus(widget.orderId);
        if (!mounted) return;
        if (status.paymentStatus.isPaidOnline) {
          setState(() => _pollingConfirmation = false);
          Navigator.of(context).pop(true);
          return;
        }
      } catch (_) {
        // Keep polling transiently while IPN webhook completes.
      }

      if (attempt < maxAttempts - 1) {
        await Future<void>.delayed(const Duration(seconds: 2));
      }
    }

    if (!mounted) return;
    setState(() {
      _pollingConfirmation = false;
      _pendingConfirmationNotice = true;
      _statusNotice =
          'Payment received (Ref: $paymentId), confirming with server. Tap Verify Payment Status in a few seconds.';
    });
  }

  Future<void> _launchWebBridge(PayHereCheckoutSession session) async {
    if (session.hostedCheckoutBridgeUrl.isEmpty) return;
    final uri = Uri.tryParse(session.hostedCheckoutBridgeUrl);
    if (uri == null) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _verifyStatus() async {
    setState(() {
      _checking = true;
      _error = null;
    });
    try {
      final status = await _repo.getOrderPaymentStatus(widget.orderId);
      if (!mounted) return;
      if (status.paymentStatus.isPaidOnline) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() {
        _checking = false;
        _error =
            'Payment is still ${status.paymentStatus.label}. Complete checkout in PayHere, then tap Verify Payment Status.';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _checking = false;
        _error = ApiErrorFormatter.format(e);
      });
    }
  }

  Future<void> _completeSandboxMock() async {
    setState(() {
      _mocking = true;
      _error = null;
    });
    try {
      final status = await _repo.completeSandboxMockPayment(widget.orderId);
      if (!mounted) return;
      if (status.paymentStatus.isPaidOnline) {
        Navigator.of(context).pop(true);
        return;
      }
      setState(() => _mocking = false);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _mocking = false;
        _error = ApiErrorFormatter.format(e);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: AppTheme.surfaceTint,
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      padding: EdgeInsets.fromLTRB(
        20,
        16,
        20,
        MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Center(
            child: Container(
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(99),
              ),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6EE),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(
                  Icons.credit_card_outlined,
                  color: AppTheme.brandGreen,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'PayHere Online Checkout',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: AppTheme.slate900,
                      ),
                    ),
                    Text(
                      _session?.sandbox == true
                          ? 'Sandbox Mode · Visa, Master, LankaQR, FriMi'
                          : 'Secured by PayHere Sri Lanka',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slate600,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                onPressed: () => Navigator.of(context).pop(false),
                icon: const Icon(Icons.close_rounded),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (_loading)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 28),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (_session != null) ...[
            PremiumSurfaceCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Order ${_session!.shortOrderCode}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppTheme.slate600,
                        ),
                      ),
                      Text(
                        CurrencyFormatter.lkr(_session!.amount, decimals: 2),
                        style: GoogleFonts.inter(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppTheme.brandGreenDark,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Text(
                    _session!.itemsSummary,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppTheme.slate600,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Row(
                    children: [
                      Icon(
                        Icons.verified_user_outlined,
                        size: 16,
                        color: AppTheme.brandGreen,
                      ),
                      SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Zero cash needed at pickup or doorstep. Full refund queued automatically if seller rejects.',
                          style: TextStyle(
                            fontSize: 12,
                            color: AppTheme.slate600,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            if (_statusNotice != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _pendingConfirmationNotice
                      ? const Color(0xFFFFFBEB)
                      : const Color(0xFFEFF6FF),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: _pendingConfirmationNotice
                        ? const Color(0xFFFDE68A)
                        : const Color(0xFFBFDBFE),
                  ),
                ),
                child: Row(
                  children: [
                    if (_pollingConfirmation)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    else
                      Icon(
                        _pendingConfirmationNotice
                            ? Icons.schedule_rounded
                            : Icons.info_outline_rounded,
                        size: 18,
                        color: _pendingConfirmationNotice
                            ? const Color(0xFFB45309)
                            : const Color(0xFF1D4ED8),
                      ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _statusNotice!,
                        style: TextStyle(
                          fontSize: 12,
                          color: _pendingConfirmationNotice
                              ? const Color(0xFFB45309)
                              : const Color(0xFF1D4ED8),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (_error != null) ...[
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      size: 18,
                      color: Color(0xFFB91C1C),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _error!,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFB91C1C),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 16),
            PremiumPrimaryButton(
              label: _pollingConfirmation
                  ? 'Confirming Payment...'
                  : 'Pay via PayHere (${CurrencyFormatter.lkr(_session!.amount)})',
              isLoading: _launchingSdk || _pollingConfirmation,
              leading: Icon(
                kIsWeb
                    ? Icons.open_in_new_rounded
                    : Icons.credit_card_outlined,
                size: 18,
              ),
              onPressed: (_launchingSdk || _pollingConfirmation)
                  ? null
                  : _startPayment,
            ),
            const SizedBox(height: 10),
            OutlinedButton.icon(
              onPressed: _checking ? null : _verifyStatus,
              icon: _checking
                  ? const SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Verify Payment Status'),
            ),
            if (_session!.allowSandboxMock) ...[
              const SizedBox(height: 10),
              TextButton.icon(
                onPressed: _mocking ? null : _completeSandboxMock,
                icon: _mocking
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.science_outlined, size: 18),
                label: const Text('Simulate Successful PayHere Sandbox Payment'),
              ),
            ],
          ] else ...[
            Text(
              _error ?? 'Unable to start PayHere checkout.',
              style: const TextStyle(color: Color(0xFFB91C1C)),
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _initSession,
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry'),
            ),
          ],
        ],
      ),
    );
  }
}

class WalletPayoutsPage extends StatefulWidget {
  const WalletPayoutsPage({super.key, required this.role});

  /// 'Seller' or 'Driver'
  final String role;

  @override
  State<WalletPayoutsPage> createState() => _WalletPayoutsPageState();
}

class _WalletPayoutsPageState extends State<WalletPayoutsPage> {
  final _repo = PaymentWalletRepository.instance;
  WalletSummary? _summary;
  bool _loading = true;
  String? _error;
  int _selectedTab = 0; // 0 = Ledger, 1 = Payout Requests

  bool get _isDriver => widget.role.toLowerCase() == 'driver';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final data = await _repo.getMyWalletSummary(role: widget.role);
      if (!mounted) return;
      setState(() {
        _summary = data;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = ApiErrorFormatter.format(e);
        _loading = false;
      });
    }
  }

  Future<void> _openBankDetailsSheet() async {
    final s = _summary;
    final bankCtrl = TextEditingController(text: s?.bankName ?? '');
    final branchCtrl = TextEditingController(text: s?.bankBranch ?? '');
    final holderCtrl = TextEditingController(text: s?.accountHolderName ?? '');
    final accCtrl = TextEditingController(text: s?.accountNumber ?? '');
    final formKey = GlobalKey<FormState>();
    var saving = false;

    final saved = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              decoration: const BoxDecoration(
                color: AppTheme.surfaceTint,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                18,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Icon(
                            Icons.account_balance_outlined,
                            color: AppTheme.brandGreen,
                          ),
                          const SizedBox(width: 10),
                          const Expanded(
                            child: Text(
                              'Payout Bank Account Details',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.of(ctx).pop(false),
                            icon: const Icon(Icons.close_rounded),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: bankCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Bank Name (e.g. Commercial Bank)',
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: branchCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Branch Name',
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: holderCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Account Holder Name',
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: accCtrl,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                          labelText: 'Account Number',
                        ),
                        validator: (v) =>
                            v == null || v.trim().isEmpty ? 'Required' : null,
                      ),
                      const SizedBox(height: 18),
                      PremiumPrimaryButton(
                        label: 'Save Bank Details',
                        isLoading: saving,
                        onPressed: saving
                            ? null
                            : () async {
                                if (!formKey.currentState!.validate()) return;
                                setSheetState(() => saving = true);
                                try {
                                  await _repo.updateBankDetails(
                                    role: widget.role,
                                    bankName: bankCtrl.text,
                                    bankBranch: branchCtrl.text,
                                    accountHolderName: holderCtrl.text,
                                    accountNumber: accCtrl.text,
                                  );
                                  if (ctx.mounted) Navigator.of(ctx).pop(true);
                                } catch (e) {
                                  setSheetState(() => saving = false);
                                  if (ctx.mounted) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          ApiErrorFormatter.format(e),
                                        ),
                                      ),
                                    );
                                  }
                                }
                              },
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );

    if (saved == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Bank details saved successfully.')),
      );
      await _load();
    }
  }

  Future<void> _openRequestPayoutSheet() async {
    final s = _summary;
    if (s == null) return;
    if (!s.hasBankDetails) {
      await _openBankDetailsSheet();
      return;
    }

    final amountCtrl = TextEditingController(
      text: s.availableBalance > 0
          ? s.availableBalance.toStringAsFixed(2)
          : '',
    );
    final formKey = GlobalKey<FormState>();
    var submitting = false;

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setSheetState) {
            return Container(
              decoration: const BoxDecoration(
                color: AppTheme.surfaceTint,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              padding: EdgeInsets.fromLTRB(
                20,
                18,
                20,
                MediaQuery.of(ctx).viewInsets.bottom + 24,
              ),
              child: Form(
                key: formKey,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.outbox_outlined,
                          color: AppTheme.brandGreen,
                        ),
                        const SizedBox(width: 10),
                        const Expanded(
                          child: Text(
                            'Request Bank Payout',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.of(ctx).pop(false),
                          icon: const Icon(Icons.close_rounded),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Transfer to ${s.bankName} (${s.bankBranch}) · ${s.accountNumber}',
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppTheme.slate600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: amountCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: 'Withdrawal Amount (LKR)',
                        helperText:
                            'Available: ${CurrencyFormatter.lkr(s.availableBalance, decimals: 2)} · Min: ${CurrencyFormatter.lkr(s.minimumPayoutAmountLkr)}',
                      ),
                      validator: (v) {
                        final parsed = double.tryParse((v ?? '').trim());
                        if (parsed == null || parsed <= 0) {
                          return 'Enter a valid amount';
                        }
                        if (parsed < s.minimumPayoutAmountLkr) {
                          return 'Minimum payout is ${CurrencyFormatter.lkr(s.minimumPayoutAmountLkr)}';
                        }
                        if (parsed > s.availableBalance) {
                          return 'Exceeds available wallet balance';
                        }
                        return null;
                      },
                    ),
                    const SizedBox(height: 18),
                    PremiumPrimaryButton(
                      label: 'Submit Payout Request',
                      isLoading: submitting,
                      onPressed: submitting
                          ? null
                          : () async {
                              if (!formKey.currentState!.validate()) return;
                              setSheetState(() => submitting = true);
                              try {
                                await _repo.requestPayout(
                                  role: widget.role,
                                  amount: double.parse(amountCtrl.text.trim()),
                                );
                                if (ctx.mounted) Navigator.of(ctx).pop(true);
                              } catch (e) {
                                setSheetState(() => submitting = false);
                                if (ctx.mounted) {
                                  ScaffoldMessenger.of(ctx).showSnackBar(
                                    SnackBar(
                                      content: Text(
                                        ApiErrorFormatter.format(e),
                                      ),
                                    ),
                                  );
                                }
                              }
                            },
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );

    if (submitted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Payout request submitted for admin transfer.'),
        ),
      );
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final title = _isDriver ? 'Driver Earnings & Wallet' : 'Seller Wallet & Payouts';
    return Scaffold(
      appBar: AppBar(
        leading: const AppBackButton(),
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Bank details',
            onPressed: _summary == null ? null : _openBankDetailsSheet,
            icon: const Icon(Icons.account_balance_outlined),
          ),
          IconButton(
            tooltip: 'Refresh',
            onPressed: _load,
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.error_outline_rounded,
                          size: 40,
                          color: Color(0xFFDC2626),
                        ),
                        const SizedBox(height: 12),
                        Text(_error!, textAlign: TextAlign.center),
                        const SizedBox(height: 14),
                        FilledButton(
                          onPressed: _load,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                    padding: const EdgeInsets.all(AppSpacing.md),
                    children: [
                      _buildHeroCard(_summary!),
                      const SizedBox(height: 14),
                      _buildDualStats(_summary!),
                      const SizedBox(height: 14),
                      _buildBankCard(_summary!),
                      const SizedBox(height: 18),
                      _buildTabs(),
                      const SizedBox(height: 12),
                      if (_selectedTab == 0)
                        _buildTransactionsList(_summary!.recentTransactions)
                      else
                        _buildPayoutsList(_summary!.payoutRequests),
                      const SizedBox(height: 28),
                    ],
                  ),
                ),
    );
  }

  Widget _buildHeroCard(WalletSummary s) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.brandGreenDark, AppTheme.brandGreen],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(
                Icons.account_balance_wallet_outlined,
                color: Color(0xFFDDF4E6),
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                'Online Wallet Balance (Withdrawable)',
                style: TextStyle(
                  color: Color(0xFFDDF4E6),
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            CurrencyFormatter.lkr(s.availableBalance, decimals: 2),
            style: GoogleFonts.inter(
              color: Colors.white,
              fontSize: 30,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'Pending Payout: ${CurrencyFormatter.lkr(s.pendingPayoutBalance, decimals: 2)} · Zero negative COD debt',
            style: const TextStyle(color: Color(0xFFDDF4E6), fontSize: 12),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: AppTheme.brandGreenDark,
                  ),
                  onPressed: s.availableBalance >= s.minimumPayoutAmountLkr
                      ? _openRequestPayoutSheet
                      : null,
                  icon: const Icon(Icons.outbox_outlined, size: 18),
                  label: Text(
                    s.hasBankDetails ? 'Request Payout' : 'Add Bank & Withdraw',
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDualStats(WalletSummary s) {
    return Row(
      children: [
        Expanded(
          child: PremiumSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.credit_card_outlined,
                      size: 16,
                      color: AppTheme.brandGreen,
                    ),
                    SizedBox(width: 6),
                    Text(
                      'Online Earned',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.slate600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  CurrencyFormatter.lkr(s.lifetimeOnlineEarned),
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.slate900,
                  ),
                ),
                Text(
                  '${s.completedOnlineOrdersCount} prepaid orders',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.slate600,
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: PremiumSurfaceCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(
                      Icons.payments_outlined,
                      size: 16,
                      color: Color(0xFFD97706),
                    ),
                    SizedBox(width: 6),
                    Text(
                      'COD Cash Kept',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppTheme.slate600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  CurrencyFormatter.lkr(s.lifetimeCodEarned),
                  style: GoogleFonts.inter(
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.slate900,
                  ),
                ),
                Text(
                  '${s.completedCodOrdersCount} cash orders',
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppTheme.slate600,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildBankCard(WalletSummary s) {
    return PremiumSurfaceCard(
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF6EE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(
              Icons.account_balance_outlined,
              color: AppTheme.brandGreen,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  s.hasBankDetails ? '${s.bankName} · ${s.bankBranch}' : 'No Payout Bank Account',
                  style: const TextStyle(
                    fontWeight: FontWeight.w700,
                    fontSize: 13,
                  ),
                ),
                Text(
                  s.hasBankDetails
                      ? '${s.accountHolderName} · ${s.accountNumber}'
                      : 'Add your Sri Lankan bank details to receive online payouts.',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.slate600,
                  ),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _openBankDetailsSheet,
            child: Text(s.hasBankDetails ? 'Edit' : 'Add'),
          ),
        ],
      ),
    );
  }

  Widget _buildTabs() {
    return Row(
      children: [
        Expanded(
          child: ChoiceChip(
            label: const Text('Wallet Ledger'),
            selected: _selectedTab == 0,
            onSelected: (_) => setState(() => _selectedTab = 0),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: ChoiceChip(
            label: Text('Payout Requests (${_summary?.payoutRequests.length ?? 0})'),
            selected: _selectedTab == 1,
            onSelected: (_) => setState(() => _selectedTab = 1),
          ),
        ),
      ],
    );
  }

  Widget _buildTransactionsList(List<WalletTransactionItem> items) {
    if (items.isEmpty) {
      return const PremiumSurfaceCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Icon(
                Icons.receipt_long_outlined,
                size: 32,
                color: AppTheme.slate600,
              ),
              SizedBox(height: 8),
              Text(
                'No online wallet transactions yet',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              SizedBox(height: 4),
              Text(
                'Completed PayHere orders automatically credit your wallet here.',
                textAlign: TextAlign.center,
                style: TextStyle(fontSize: 12, color: AppTheme.slate600),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: items.map((t) {
        final isPositive = t.amount >= 0;
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PremiumSurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Icon(
                  isPositive
                      ? Icons.arrow_downward_rounded
                      : Icons.arrow_upward_rounded,
                  size: 18,
                  color: isPositive
                      ? const Color(0xFF15803D)
                      : const Color(0xFFB45309),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.description,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      Text(
                        'Balance: ${CurrencyFormatter.lkr(t.balanceAfter, decimals: 2)}',
                        style: const TextStyle(
                          fontSize: 12,
                          color: AppTheme.slate600,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${isPositive ? '+' : ''}${CurrencyFormatter.lkr(t.amount, decimals: 2)}',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: isPositive
                        ? const Color(0xFF15803D)
                        : AppTheme.slate900,
                  ),
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPayoutsList(List<PayoutRequestItem> items) {
    if (items.isEmpty) {
      return const PremiumSurfaceCard(
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Column(
            children: [
              Icon(
                Icons.account_balance_outlined,
                size: 32,
                color: AppTheme.slate600,
              ),
              SizedBox(height: 8),
              Text(
                'No payout requests yet',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      children: items.map((p) {
        final isPaid = p.status.toLowerCase() == 'paid';
        final isRejected = p.status.toLowerCase() == 'rejected';
        final statusColor = isPaid
            ? const Color(0xFF15803D)
            : isRejected
                ? const Color(0xFFB91C1C)
                : const Color(0xFFB45309);
        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: PremiumSurfaceCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      CurrencyFormatter.lkr(p.amount, decimals: 2),
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w800,
                        fontSize: 15,
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: statusColor.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        p.status,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: statusColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                Text(
                  '${p.bankName} · ${p.bankBranch} (${p.accountNumber})',
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppTheme.slate600,
                  ),
                ),
                if (p.adminReferenceNumber != null &&
                    p.adminReferenceNumber!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'Transfer Ref: ${p.adminReferenceNumber}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AppTheme.brandGreenDark,
                    ),
                  ),
                ],
                if (p.adminNote != null && p.adminNote!.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    p.adminNote!,
                    style: const TextStyle(
                      fontSize: 12,
                      color: AppTheme.slate600,
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}
