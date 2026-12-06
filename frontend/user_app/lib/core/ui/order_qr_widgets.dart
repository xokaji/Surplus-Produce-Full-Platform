// ignore_for_file: use_build_context_synchronously

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:mobile_scanner/mobile_scanner.dart';

import '../network/api_error_formatter.dart';
import '../network/dio_client.dart';

enum OrderQrStage {
  pickupHandoff('PickupHandoff', 'Store Pickup Handoff'),
  driverPickup('DriverPickup', 'Driver Store Handover'),
  buyerDelivery('BuyerDelivery', 'Doorstep Delivery Verification');

  const OrderQrStage(this.apiValue, this.displayTitle);
  final String apiValue;
  final String displayTitle;
}

class OrderQrTokenData {
  const OrderQrTokenData({
    required this.orderId,
    required this.shortOrderCode,
    required this.stage,
    required this.stageLabel,
    required this.qrPayload,
    required this.manualPinCode,
    required this.paymentMethod,
    required this.amountToCollectLkr,
    required this.counterpartyName,
    required this.instructions,
  });

  final String orderId;
  final String shortOrderCode;
  final OrderQrStage stage;
  final String stageLabel;
  final String qrPayload;
  final String manualPinCode;
  final String paymentMethod;
  final double amountToCollectLkr;
  final String counterpartyName;
  final String instructions;

  factory OrderQrTokenData.fromJson(
    Map<String, dynamic> json,
    OrderQrStage fallbackStage,
  ) {
    final stageRaw = (json['stage'] ?? '').toString().trim();
    OrderQrStage parsedStage = fallbackStage;
    for (final s in OrderQrStage.values) {
      if (s.apiValue.toLowerCase() == stageRaw.toLowerCase()) {
        parsedStage = s;
        break;
      }
    }
    return OrderQrTokenData(
      orderId: (json['orderId'] ?? '').toString(),
      shortOrderCode: (json['shortOrderCode'] ?? '#A0000').toString(),
      stage: parsedStage,
      stageLabel: (json['stageLabel'] ?? parsedStage.displayTitle).toString(),
      qrPayload: (json['qrPayload'] ?? '').toString(),
      manualPinCode: (json['manualPinCode'] ?? '').toString(),
      paymentMethod: (json['paymentMethod'] ?? 'CashOnDelivery').toString(),
      amountToCollectLkr:
          (json['amountToCollectLkr'] as num?)?.toDouble() ?? 0.0,
      counterpartyName: (json['counterpartyName'] ?? '').toString(),
      instructions: (json['instructions'] ?? '').toString(),
    );
  }
}

class OrderQrService {
  OrderQrService._();

  /// Stores the most recently viewed QR pass in memory so single-device
  /// demonstrations (switching Buyer <-> Seller <-> Driver on one phone/emulator)
  /// can scan the active pass in a single tap.
  static OrderQrTokenData? lastGeneratedToken;

  static Future<OrderQrTokenData> fetchQrToken({
    required String orderId,
    required OrderQrStage stage,
  }) async {
    final response = await DioClient.instance.get(
      '/orders/$orderId/qr-token',
      queryParameters: {'stage': stage.apiValue},
    );
    final raw = response.data;
    final map = raw is Map<String, dynamic>
        ? raw
        : (raw is Map ? Map<String, dynamic>.from(raw) : <String, dynamic>{});
    final token = OrderQrTokenData.fromJson(map, stage);
    lastGeneratedToken = token;
    return token;
  }

  static Future<Map<String, dynamic>> verifyQr({
    required OrderQrStage stage,
    String? orderId,
    String? qrPayload,
    String? pinCode,
  }) async {
    final response = await DioClient.instance.post(
      '/orders/verify-qr',
      data: <String, dynamic>{
        'stage': stage.apiValue,
        if (orderId != null && orderId.trim().isNotEmpty)
          'orderId': orderId.trim(),
        if (qrPayload != null && qrPayload.trim().isNotEmpty)
          'qrPayload': qrPayload.trim(),
        if (pinCode != null && pinCode.trim().isNotEmpty)
          'pinCode': pinCode.trim(),
      },
    );
    final raw = response.data;
    if (raw is Map<String, dynamic>) return raw;
    if (raw is Map) return Map<String, dynamic>.from(raw);
    return const <String, dynamic>{};
  }
}

/// Modal bottom sheet that displays a scannable ISO/IEC 18004 QR Code Pass
/// and a 6-character backup verification PIN for Buyers and Sellers.
class OrderQrPassSheet extends StatefulWidget {
  const OrderQrPassSheet({
    super.key,
    required this.orderId,
    required this.stage,
    this.orderCodeHint,
  });

  final String orderId;
  final OrderQrStage stage;
  final String? orderCodeHint;

  static Future<void> show(
    BuildContext context, {
    required String orderId,
    required OrderQrStage stage,
    String? orderCodeHint,
  }) {
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OrderQrPassSheet(
        orderId: orderId,
        stage: stage,
        orderCodeHint: orderCodeHint,
      ),
    );
  }

  @override
  State<OrderQrPassSheet> createState() => _OrderQrPassSheetState();
}

class _OrderQrPassSheetState extends State<OrderQrPassSheet> {
  OrderQrTokenData? _token;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadToken();
  }

  Future<void> _loadToken() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final token = await OrderQrService.fetchQrToken(
        orderId: widget.orderId,
        stage: widget.stage,
      );
      if (!mounted) return;
      setState(() {
        _token = token;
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

  @override
  Widget build(BuildContext context) {
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    return Container(
      padding: EdgeInsets.fromLTRB(18, 12, 18, 18 + bottomPadding),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAF9),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Botanical Mint Header Card
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFEAF6EE), Color(0xFFDDF4E6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFB7E4C7)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F7A4D),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.qr_code_2_rounded,
                      color: Colors.white,
                      size: 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _token?.stageLabel ?? widget.stage.displayTitle,
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Order ${_token?.shortOrderCode ?? widget.orderCodeHint ?? ""} • Cryptographic Handoff Pass',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.of(context).pop(),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            if (_loading)
              Container(
                height: 280,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: const Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      CircularProgressIndicator(color: Color(0xFF1F7A4D)),
                      SizedBox(height: 12),
                      Text(
                        'Generating signed handoff QR pass...',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              )
            else if (_error != null)
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Column(
                  children: [
                    const Icon(
                      Icons.error_outline_rounded,
                      color: Color(0xFFDC2626),
                      size: 34,
                    ),
                    const SizedBox(height: 10),
                    Text(
                      _error!,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        color: Color(0xFF991B1B),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _loadToken,
                      icon: const Icon(Icons.refresh_rounded, size: 18),
                      label: const Text('Retry'),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1F7A4D),
                      ),
                    ),
                  ],
                ),
              )
            else if (_token != null) ...[
              Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0F0F172A),
                      blurRadius: 12,
                      offset: Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Order & COD Summary Strip
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFEAF6EE),
                            borderRadius: BorderRadius.circular(999),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(
                                Icons.verified_user_outlined,
                                size: 14,
                                color: Color(0xFF1F7A4D),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                _token!.shortOrderCode,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12.5,
                                  color: Color(0xFF14532D),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Spacer(),
                        Builder(
                          builder: (_) {
                            final token = _token!;
                            final isPrepaid = token.amountToCollectLkr <= 0 ||
                                token.paymentMethod.toLowerCase().contains(
                                  'online',
                                ) ||
                                token.paymentMethod.toLowerCase().contains(
                                  'payhere',
                                );
                            final pillBg = isPrepaid
                                ? const Color(0xFFEFF6FF)
                                : const Color(0xFFF0FDF4);
                            final pillBorder = isPrepaid
                                ? const Color(0xFFBFDBFE)
                                : const Color(0xFFBBF7D0);
                            final pillFg = isPrepaid
                                ? const Color(0xFF1D4ED8)
                                : const Color(0xFF15803D);
                            final pillIcon = isPrepaid
                                ? Icons.verified_rounded
                                : Icons.payments_outlined;
                            final pillLabel = isPrepaid
                                ? 'PREPAID · LKR 0 DUE'
                                : token.stage == OrderQrStage.driverPickup
                                    ? 'Driver Pays: LKR ${token.amountToCollectLkr.toStringAsFixed(0)}'
                                    : 'COD Due: LKR ${token.amountToCollectLkr.toStringAsFixed(0)}';

                            return Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: pillBg,
                                borderRadius: BorderRadius.circular(999),
                                border: Border.all(color: pillBorder),
                              ),
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(pillIcon, size: 14, color: pillFg),
                                  const SizedBox(width: 5),
                                  Text(
                                    pillLabel,
                                    style: TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 12,
                                      color: pillFg,
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    // Crisp ISO/IEC 18004 QR Code Canvas
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(18),
                        border: Border.all(
                          color: const Color(0xFFB7E4C7),
                          width: 2,
                        ),
                      ),
                      child: SizedBox(
                        width: 210,
                        height: 210,
                        child: CustomPaint(
                          painter: _IsoQrCodePainter(
                            data: _token!.qrPayload,
                            foregroundColor: const Color(0xFF0F172A),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    if (_token!.counterpartyName.isNotEmpty) ...[
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.badge_outlined,
                            size: 16,
                            color: Color(0xFF64748B),
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Handoff Partner: ${_token!.counterpartyName}',
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF334155),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                    ],
                    // 6-Character Manual Verification PIN Fallback Box
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 10,
                      ),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 34,
                            height: 34,
                            decoration: BoxDecoration(
                              color: const Color(0xFFEAF6EE),
                              borderRadius: BorderRadius.circular(9),
                            ),
                            child: const Icon(
                              Icons.pin_outlined,
                              size: 18,
                              color: Color(0xFF1F7A4D),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'Backup 6-Character Handoff Code',
                                  style: TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _token!.manualPinCode,
                                  style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w900,
                                    letterSpacing: 2.0,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          IconButton.filledTonal(
                            onPressed: () async {
                              await Clipboard.setData(
                                ClipboardData(text: _token!.manualPinCode),
                              );
                              if (!mounted) return;
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Copied backup code ${_token!.manualPinCode}',
                                  ),
                                ),
                              );
                            },
                            tooltip: 'Copy backup code',
                            icon: const Icon(Icons.copy_rounded, size: 18),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(11),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF0FDF4),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(
                            Icons.info_outline_rounded,
                            size: 17,
                            color: Color(0xFF15803D),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _token!.instructions,
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF166534),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: () => Navigator.of(context).pop(),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: const Text('Done'),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFF1F7A4D),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Modal bottom sheet used by Sellers (`PickupHandoff`) and Drivers
/// (`DriverPickup` & `BuyerDelivery`) to scan a QR pass or enter the
/// 6-character backup verification PIN.
class OrderQrScannerSheet extends StatefulWidget {
  const OrderQrScannerSheet({
    super.key,
    required this.stage,
    this.orderId,
    this.orderCodeHint,
    this.expectedCounterparty,
    this.enableLiveCamera = true,
  });

  final OrderQrStage stage;
  final String? orderId;
  final String? orderCodeHint;
  final String? expectedCounterparty;
  final bool enableLiveCamera;

  /// Opens the scanner sheet and returns `true` when the order handoff
  /// has been cryptographically verified and updated on the backend.
  static Future<bool> show(
    BuildContext context, {
    required OrderQrStage stage,
    String? orderId,
    String? orderCodeHint,
    String? expectedCounterparty,
    bool enableLiveCamera = true,
  }) async {
    final verified = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => OrderQrScannerSheet(
        stage: stage,
        orderId: orderId,
        orderCodeHint: orderCodeHint,
        expectedCounterparty: expectedCounterparty,
        enableLiveCamera: enableLiveCamera,
      ),
    );
    return verified == true;
  }

  @override
  State<OrderQrScannerSheet> createState() => _OrderQrScannerSheetState();
}

class _OrderQrScannerSheetState extends State<OrderQrScannerSheet> {
  final _pinController = TextEditingController();
  bool _manualMode = false;
  bool _verifying = false;
  String? _errorMessage;
  String? _lastScannedRaw;
  DateTime? _lastScannedAt;

  bool get _useLiveCamera {
    if (!widget.enableLiveCamera) return false;
    if (kIsWeb) return true;
    return defaultTargetPlatform == TargetPlatform.android ||
        defaultTargetPlatform == TargetPlatform.iOS ||
        defaultTargetPlatform == TargetPlatform.macOS;
  }

  @override
  void dispose() {
    _pinController.dispose();
    super.dispose();
  }

  Future<void> _handleCameraQrDetected(String rawValue) async {
    final trimmed = rawValue.trim();
    if (trimmed.isEmpty || _verifying) return;

    final now = DateTime.now();
    if (_lastScannedRaw == trimmed &&
        _lastScannedAt != null &&
        now.difference(_lastScannedAt!) < const Duration(milliseconds: 2500)) {
      return;
    }
    _lastScannedRaw = trimmed;
    _lastScannedAt = now;

    unawaited(HapticFeedback.mediumImpact());
    if (trimmed.startsWith('{')) {
      await _submitVerification(qrPayload: trimmed);
    } else {
      _pinController.text = trimmed.toUpperCase();
      await _submitVerification(pinCode: trimmed);
    }
  }

  Future<void> _submitVerification({
    String? qrPayload,
    String? pinCode,
  }) async {
    if (_verifying) return;
    setState(() {
      _verifying = true;
      _errorMessage = null;
    });

    try {
      final updatedOrder = await OrderQrService.verifyQr(
        stage: widget.stage,
        orderId: widget.orderId,
        qrPayload: qrPayload,
        pinCode: pinCode,
      );
      if (!mounted) return;
      final verifiedId = (updatedOrder['id'] ?? widget.orderId ?? '')
          .toString();
      final shortCode = _shortCode(verifiedId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: const Color(0xFF15803D),
          content: Text(
            'Verified ${widget.stage.displayTitle} for Order $shortCode',
          ),
        ),
      );
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _verifying = false;
        _errorMessage = ApiErrorFormatter.format(e);
      });
    }
  }

  Future<void> _pasteAndVerifyFromClipboard() async {
    final data = await Clipboard.getData(Clipboard.kTextPlain);
    final text = data?.text?.trim() ?? '';
    if (text.isEmpty) {
      setState(() {
        _errorMessage =
            'Clipboard is empty. Copy the 6-character code or QR payload first.';
      });
      return;
    }
    if (text.startsWith('{')) {
      await _submitVerification(qrPayload: text);
    } else {
      _pinController.text = text.toUpperCase();
      await _submitVerification(pinCode: text);
    }
  }

  Future<void> _simulateActivePassScan() async {
    final cached = OrderQrService.lastGeneratedToken;
    if (cached != null &&
        cached.stage == widget.stage &&
        (widget.orderId == null ||
            widget.orderId!.isEmpty ||
            cached.orderId.toLowerCase() == widget.orderId!.toLowerCase())) {
      await _submitVerification(qrPayload: cached.qrPayload);
      return;
    }

    setState(() {
      _manualMode = true;
      _errorMessage =
          'Open the QR Pass on the counterparty screen first, or enter the 6-character verification code below.';
    });
  }

  String _shortCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    if (clean.isEmpty) return widget.orderCodeHint ?? '#A0000';
    final tail = clean.length >= 4 ? clean.substring(clean.length - 4) : clean;
    return '#A${tail.padLeft(4, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final viewInsets = MediaQuery.viewInsetsOf(context);
    final bottomPadding = MediaQuery.paddingOf(context).bottom;
    final cached = OrderQrService.lastGeneratedToken;
    final hasMatchingCachedPass =
        cached != null &&
        cached.stage == widget.stage &&
        (widget.orderId == null ||
            widget.orderId!.isEmpty ||
            cached.orderId.toLowerCase() == widget.orderId!.toLowerCase());

    return Container(
      padding: EdgeInsets.fromLTRB(
        18,
        12,
        18,
        18 + bottomPadding + viewInsets.bottom,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFFF8FAF9),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 44,
                height: 5,
                decoration: BoxDecoration(
                  color: const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(999),
                ),
              ),
            ),
            const SizedBox(height: 12),
            // Header Banner
            Container(
              padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFEAF6EE), Color(0xFFDDF4E6)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: const Color(0xFFB7E4C7)),
              ),
              child: Row(
                children: [
                  Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: const Color(0xFF1F7A4D),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(
                      Icons.qr_code_scanner_rounded,
                      color: Colors.white,
                      size: 23,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Verify ${widget.stage.displayTitle}',
                          style: const TextStyle(
                            fontSize: 16.5,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          widget.orderCodeHint != null
                              ? 'Order ${widget.orderCodeHint} • Scan QR or Enter 6-Char PIN'
                              : 'Scan Counterparty QR Pass or Enter 6-Char PIN',
                          style: const TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF166534),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: _verifying
                        ? null
                        : () => Navigator.of(context).pop(false),
                    icon: const Icon(
                      Icons.close_rounded,
                      color: Color(0xFF1E293B),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),

            // Mode Switcher: QR Scanner vs 6-Char Backup PIN
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: const Color(0xFFE2E8F0),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _manualMode = false;
                        _errorMessage = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: !_manualMode
                              ? Colors.white
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.qr_code_scanner_rounded,
                              size: 16,
                              color: !_manualMode
                                  ? const Color(0xFF1F7A4D)
                                  : const Color(0xFF475569),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Scan QR Pass',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: !_manualMode
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: GestureDetector(
                      onTap: () => setState(() {
                        _manualMode = true;
                        _errorMessage = null;
                      }),
                      child: Container(
                        padding: const EdgeInsets.symmetric(vertical: 9),
                        decoration: BoxDecoration(
                          color: _manualMode
                              ? Colors.white
                              : Colors.transparent,
                          borderRadius: BorderRadius.circular(9),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.pin_outlined,
                              size: 16,
                              color: _manualMode
                                  ? const Color(0xFF1F7A4D)
                                  : const Color(0xFF475569),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'Enter 6-Char PIN',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: _manualMode
                                    ? const Color(0xFF0F172A)
                                    : const Color(0xFF475569),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            if (_errorMessage != null) ...[
              Container(
                margin: const EdgeInsets.only(bottom: 12),
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFEF2F2),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFECACA)),
                ),
                child: Row(
                  children: [
                    const Icon(
                      Icons.report_problem_outlined,
                      color: Color(0xFFDC2626),
                      size: 19,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        _errorMessage!,
                        style: const TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF991B1B),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],

            if (!_manualMode)
              // QR Scanner Viewfinder Card
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  children: [
                    if (_useLiveCamera)
                      _LiveQrCameraView(
                        isVerifying: _verifying,
                        onCodeDetected: _handleCameraQrDetected,
                        onSwitchToPin: () => setState(() {
                          _manualMode = true;
                          _errorMessage = null;
                        }),
                      )
                    else
                      Container(
                        height: 190,
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: const Color(0xFF0F172A),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(
                            color: const Color(0xFF1F7A4D),
                            width: 2,
                          ),
                        ),
                        child: Stack(
                          alignment: Alignment.center,
                          children: [
                            Container(
                              width: 136,
                              height: 136,
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: const Color(0xFF4ADE80),
                                  width: 2,
                                ),
                              ),
                              child: const Center(
                                child: Icon(
                                  Icons.qr_code_2_rounded,
                                  size: 68,
                                  color: Color(0x554ADE80),
                                ),
                              ),
                            ),
                            Positioned(
                              bottom: 12,
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 4,
                                ),
                                decoration: BoxDecoration(
                                  color: const Color(0xCC1E293B),
                                  borderRadius: BorderRadius.circular(999),
                                ),
                                child: Text(
                                  hasMatchingCachedPass
                                      ? 'Active Pass Detected (${cached.shortOrderCode})'
                                      : 'Camera Unavailable Here • Use PIN or Clipboard',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 14),
                    if (hasMatchingCachedPass) ...[
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.icon(
                          onPressed: _verifying
                              ? null
                              : _simulateActivePassScan,
                          icon: _verifying
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(
                                  Icons.qr_code_scanner_rounded,
                                  size: 19,
                                ),
                          label: Text(
                            'Scan Active Pass (${cached.shortOrderCode})',
                          ),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1F7A4D),
                            padding: const EdgeInsets.symmetric(vertical: 13),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _verifying
                                ? null
                                : _pasteAndVerifyFromClipboard,
                            icon: const Icon(
                              Icons.content_paste_go_rounded,
                              size: 17,
                            ),
                            label: const Text('Scan Copied Pass'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF1F7A4D),
                              side: const BorderSide(color: Color(0xFF86EFAC)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: _verifying
                                ? null
                                : () => setState(() => _manualMode = true),
                            icon: const Icon(Icons.pin_outlined, size: 17),
                            label: const Text('Type 6-Char PIN'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: const Color(0xFF334155),
                              side: const BorderSide(color: Color(0xFFCBD5E1)),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              )
            else
              // 6-Char Backup PIN Verification Card
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE2E8F0)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Enter 6-Character Handoff Code',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Enter the 6-character code displayed below the QR code on the counterparty screen (e.g. 8F4-K92).',
                      style: TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 14),
                    TextField(
                      controller: _pinController,
                      textCapitalization: TextCapitalization.characters,
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 3.0,
                        color: Color(0xFF0F172A),
                      ),
                      decoration: InputDecoration(
                        hintText: 'XXX-XXX',
                        prefixIcon: const Icon(Icons.pin_outlined),
                        suffixIcon: IconButton(
                          onPressed: _pasteAndVerifyFromClipboard,
                          tooltip: 'Paste from clipboard',
                          icon: const Icon(Icons.content_paste_rounded),
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                    FilledButton.icon(
                      onPressed: _verifying
                          ? null
                          : () {
                              final code = _pinController.text.trim();
                              if (code.isEmpty) {
                                setState(() {
                                  _errorMessage =
                                      'Please enter the 6-character verification code.';
                                });
                                return;
                              }
                              _submitVerification(pinCode: code);
                            },
                      icon: _verifying
                          ? const SizedBox(
                              width: 17,
                              height: 17,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.verified_outlined, size: 19),
                      label: const Text(
                        'Verify & Complete Handoff',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF1F7A4D),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _LiveQrCameraView extends StatefulWidget {
  const _LiveQrCameraView({
    required this.isVerifying,
    required this.onCodeDetected,
    required this.onSwitchToPin,
  });

  final bool isVerifying;
  final Future<void> Function(String rawValue) onCodeDetected;
  final VoidCallback onSwitchToPin;

  @override
  State<_LiveQrCameraView> createState() => _LiveQrCameraViewState();
}

class _LiveQrCameraViewState extends State<_LiveQrCameraView>
    with WidgetsBindingObserver {
  late final MobileScannerController _controller = MobileScannerController(
    autoStart: true,
    facing: CameraFacing.back,
    formats: const [BarcodeFormat.qrCode],
    detectionSpeed: DetectionSpeed.normal,
    detectionTimeoutMs: 500,
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    switch (state) {
      case AppLifecycleState.resumed:
        if (!_controller.value.isRunning && !_controller.value.isStarting) {
          unawaited(_controller.start().catchError((Object _) {}));
        }
        break;
      case AppLifecycleState.inactive:
      case AppLifecycleState.paused:
      case AppLifecycleState.hidden:
      case AppLifecycleState.detached:
        if (_controller.value.isRunning) {
          unawaited(_controller.stop().catchError((Object _) {}));
        }
        break;
    }
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_controller.dispose());
    super.dispose();
  }

  Future<void> _restartCamera() async {
    try {
      await _controller.stop();
    } catch (_) {}
    if (!mounted) return;
    try {
      await _controller.start();
    } catch (_) {}
  }

  Future<void> _toggleTorch() async {
    try {
      await _controller.toggleTorch();
    } catch (_) {}
  }

  Future<void> _switchCamera() async {
    try {
      await _controller.switchCamera();
    } catch (_) {}
  }

  void _onBarcodeDetect(BarcodeCapture capture) {
    if (widget.isVerifying) return;
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue?.trim() ?? '';
      if (raw.isNotEmpty) {
        unawaited(widget.onCodeDetected(raw));
        return;
      }
    }
  }

  String _cameraErrorMessage(MobileScannerException error) {
    switch (error.errorCode) {
      case MobileScannerErrorCode.permissionDenied:
        return 'Camera permission denied. Allow Camera access for Surplify in device Settings, then tap Retry Camera.';
      case MobileScannerErrorCode.unsupported:
        return 'Live camera scanning is not supported on this device. Switch to the 6-Char PIN tab below.';
      default:
        final details = error.errorDetails?.message?.trim();
        if (details != null && details.isNotEmpty) {
          return details;
        }
        return 'Unable to start camera preview. Tap Retry Camera or use the 6-Char PIN tab.';
    }
  }

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: Container(
        height: 250,
        width: double.infinity,
        decoration: BoxDecoration(
          color: const Color(0xFF0F172A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFF1F7A4D),
            width: 2,
          ),
        ),
        child: Stack(
          fit: StackFit.expand,
          children: [
            MobileScanner(
              controller: _controller,
              fit: BoxFit.cover,
              tapToFocus: true,
              onDetect: _onBarcodeDetect,
              placeholderBuilder: (context) => const ColoredBox(
                color: Color(0xFF0F172A),
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      SizedBox(
                        width: 28,
                        height: 28,
                        child: CircularProgressIndicator(
                          strokeWidth: 2.5,
                          color: Color(0xFF4ADE80),
                        ),
                      ),
                      SizedBox(height: 10),
                      Text(
                        'Opening camera...',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              errorBuilder: (context, error) => Container(
                color: const Color(0xFF0F172A),
                padding: const EdgeInsets.all(16),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.videocam_off_rounded,
                      color: Color(0xFFFCA5A5),
                      size: 32,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      _cameraErrorMessage(error),
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        FilledButton.icon(
                          onPressed: _restartCamera,
                          icon: const Icon(Icons.refresh_rounded, size: 16),
                          label: const Text('Retry Camera'),
                          style: FilledButton.styleFrom(
                            backgroundColor: const Color(0xFF1F7A4D),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                        OutlinedButton.icon(
                          onPressed: widget.onSwitchToPin,
                          icon: const Icon(Icons.pin_outlined, size: 16),
                          label: const Text('Use 6-Char PIN'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.white,
                            side: const BorderSide(color: Color(0xFF64748B)),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 8,
                            ),
                            visualDensity: VisualDensity.compact,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            // Scan reticle, live controls, and status pill when camera has no error
            ValueListenableBuilder<MobileScannerState>(
              valueListenable: _controller,
              builder: (context, scannerState, _) {
                if (scannerState.error != null) {
                  return const SizedBox.shrink();
                }

                final torchOn = scannerState.torchState == TorchState.on;
                final torchAvailable =
                    scannerState.torchState != TorchState.unavailable;
                final canSwitchCamera = scannerState.availableCameras == null ||
                    scannerState.availableCameras! >= 2;

                return Stack(
                  fit: StackFit.expand,
                  children: [
                    // Corner scan bracket overlay
                    IgnorePointer(
                      child: Center(
                        child: SizedBox(
                          width: 158,
                          height: 158,
                          child: CustomPaint(
                            painter: _QrScanFramePainter(
                              color: widget.isVerifying
                                  ? const Color(0xFFFACC15)
                                  : const Color(0xFF4ADE80),
                            ),
                          ),
                        ),
                      ),
                    ),
                    // Top-right flashlight & camera-switch controls
                    Positioned(
                      top: 10,
                      right: 10,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          if (torchAvailable && scannerState.isRunning)
                            _CameraOverlayIconButton(
                              tooltip: torchOn
                                  ? 'Turn off flashlight'
                                  : 'Turn on flashlight',
                              icon: torchOn
                                  ? Icons.flash_on_rounded
                                  : Icons.flash_off_rounded,
                              iconColor: torchOn
                                  ? const Color(0xFFFDE047)
                                  : Colors.white,
                              onPressed: _toggleTorch,
                            ),
                          if (canSwitchCamera && scannerState.isRunning) ...[
                            const SizedBox(width: 6),
                            _CameraOverlayIconButton(
                              tooltip: 'Switch camera',
                              icon: Icons.cameraswitch_rounded,
                              iconColor: Colors.white,
                              onPressed: _switchCamera,
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Bottom live status indicator pill
                    Positioned(
                      bottom: 10,
                      left: 12,
                      right: 12,
                      child: Center(
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 5,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xCC0F172A),
                            borderRadius: BorderRadius.circular(999),
                            border: Border.all(
                              color: const Color(0x44FFFFFF),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              if (widget.isVerifying) ...[
                                const SizedBox(
                                  width: 12,
                                  height: 12,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Color(0xFF4ADE80),
                                  ),
                                ),
                                const SizedBox(width: 7),
                                const Text(
                                  'Verifying QR pass...',
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ] else ...[
                                Container(
                                  width: 7,
                                  height: 7,
                                  decoration: BoxDecoration(
                                    color: scannerState.isRunning
                                        ? const Color(0xFF4ADE80)
                                        : const Color(0xFFFBBF24),
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 7),
                                Text(
                                  scannerState.isRunning
                                      ? 'Camera Ready • Point at QR Pass'
                                      : 'Starting camera...',
                                  style: const TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w700,
                                    color: Colors.white,
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}

class _CameraOverlayIconButton extends StatelessWidget {
  const _CameraOverlayIconButton({
    required this.tooltip,
    required this.icon,
    required this.iconColor,
    required this.onPressed,
  });

  final String tooltip;
  final IconData icon;
  final Color iconColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: const Color(0xAA0F172A),
      shape: const CircleBorder(),
      child: IconButton(
        tooltip: tooltip,
        onPressed: onPressed,
        icon: Icon(icon, size: 18, color: iconColor),
        constraints: const BoxConstraints.tightFor(width: 34, height: 34),
        padding: EdgeInsets.zero,
      ),
    );
  }
}

class _QrScanFramePainter extends CustomPainter {
  const _QrScanFramePainter({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round
      ..style = PaintingStyle.stroke;

    const corner = 26.0;
    const radius = 12.0;

    // Top-left bracket
    canvas.drawPath(
      Path()
        ..moveTo(0, corner)
        ..lineTo(0, radius)
        ..quadraticBezierTo(0, 0, radius, 0)
        ..lineTo(corner, 0),
      paint,
    );

    // Top-right bracket
    canvas.drawPath(
      Path()
        ..moveTo(size.width - corner, 0)
        ..lineTo(size.width - radius, 0)
        ..quadraticBezierTo(size.width, 0, size.width, radius)
        ..lineTo(size.width, corner),
      paint,
    );

    // Bottom-left bracket
    canvas.drawPath(
      Path()
        ..moveTo(0, size.height - corner)
        ..lineTo(0, size.height - radius)
        ..quadraticBezierTo(0, size.height, radius, size.height)
        ..lineTo(corner, size.height),
      paint,
    );

    // Bottom-right bracket
    canvas.drawPath(
      Path()
        ..moveTo(size.width - corner, size.height)
        ..lineTo(size.width - radius, size.height)
        ..quadraticBezierTo(
          size.width,
          size.height,
          size.width,
          size.height - radius,
        )
        ..lineTo(size.width, size.height - corner),
      paint,
    );
  }

  @override
  bool shouldRepaint(covariant _QrScanFramePainter oldDelegate) {
    return oldDelegate.color != color;
  }
}

// ─────────────────────────────────────────────────────────────────────────────
// Pure-Dart ISO/IEC 18004 QR Code Matrix Encoder & Vector Painter (V1–V8 ECC-L)
// ─────────────────────────────────────────────────────────────────────────────

class _IsoQrCodePainter extends CustomPainter {
  _IsoQrCodePainter({
    required this.data,
    required this.foregroundColor,
  });

  final String data;
  final Color foregroundColor;

  @override
  void paint(Canvas canvas, Size size) {
    final matrix = _IsoQrEncoder.encode(data);
    final n = matrix.length;
    if (n == 0) return;

    final cellSize = size.width / n;
    final paint = Paint()
      ..color = foregroundColor
      ..style = PaintingStyle.fill;

    for (var r = 0; r < n; r++) {
      for (var c = 0; c < n; c++) {
        if (matrix[r][c]) {
          final rect = Rect.fromLTWH(
            c * cellSize,
            r * cellSize,
            cellSize + 0.35,
            cellSize + 0.35,
          );
          canvas.drawRect(rect, paint);
        }
      }
    }
  }

  @override
  bool shouldRepaint(covariant _IsoQrCodePainter oldDelegate) {
    return oldDelegate.data != data ||
        oldDelegate.foregroundColor != foregroundColor;
  }
}

class _QrVersionSpec {
  const _QrVersionSpec(
    this.version,
    this.size,
    this.dataCodewords,
    this.ecCodewordsPerBlock,
    this.numBlocks,
    this.alignmentCenters,
  );

  final int version;
  final int size;
  final int dataCodewords;
  final int ecCodewordsPerBlock;
  final int numBlocks;
  final List<int> alignmentCenters;
}

class _IsoQrEncoder {
  static const List<_QrVersionSpec> _specs = [
    _QrVersionSpec(1, 21, 19, 7, 1, []),
    _QrVersionSpec(2, 25, 34, 10, 1, [6, 18]),
    _QrVersionSpec(3, 29, 55, 15, 1, [6, 22]),
    _QrVersionSpec(4, 33, 80, 20, 1, [6, 26]),
    _QrVersionSpec(5, 37, 108, 26, 1, [6, 30]),
    _QrVersionSpec(6, 41, 136, 18, 2, [6, 34]),
    _QrVersionSpec(7, 45, 156, 20, 2, [6, 22, 38]),
    _QrVersionSpec(8, 49, 194, 24, 2, [6, 24, 42]),
  ];

  static List<List<bool>> encode(String text) {
    final bytes = utf8.encode(text);
    _QrVersionSpec spec = _specs.last;
    for (final s in _specs) {
      if (bytes.length + 2 <= s.dataCodewords) {
        spec = s;
        break;
      }
    }

    final payloadBytes = bytes.length + 2 <= spec.dataCodewords
        ? bytes
        : bytes.sublist(0, spec.dataCodewords - 2);

    // 1. Build Byte-Mode bit stream
    final bits = <int>[];
    void addBits(int val, int len) {
      for (var i = len - 1; i >= 0; i--) {
        bits.add((val >> i) & 1);
      }
    }

    addBits(0x4, 4); // Byte mode indicator (0100)
    addBits(payloadBytes.length, 8);
    for (final b in payloadBytes) {
      addBits(b, 8);
    }

    final maxDataBits = spec.dataCodewords * 8;
    final terminatorLen =
        (maxDataBits - bits.length) < 4 ? (maxDataBits - bits.length) : 4;
    addBits(0, terminatorLen);
    while (bits.length % 8 != 0) {
      bits.add(0);
    }

    final dataWords = <int>[];
    for (var i = 0; i < bits.length; i += 8) {
      var w = 0;
      for (var j = 0; j < 8; j++) {
        w = (w << 1) | bits[i + j];
      }
      dataWords.add(w);
    }

    const padBytes = [0xEC, 0x11];
    var padIdx = 0;
    while (dataWords.length < spec.dataCodewords) {
      dataWords.add(padBytes[padIdx % 2]);
      padIdx++;
    }

    // 2. Reed-Solomon Error Correction & Block Interleaving
    final blockSize = spec.dataCodewords ~/ spec.numBlocks;
    final dataBlocks = <List<int>>[];
    final ecBlocks = <List<int>>[];
    for (var b = 0; b < spec.numBlocks; b++) {
      final block = dataWords.sublist(b * blockSize, (b + 1) * blockSize);
      dataBlocks.add(block);
      ecBlocks.add(_computeReedSolomon(block, spec.ecCodewordsPerBlock));
    }

    final finalCodewords = <int>[];
    for (var i = 0; i < blockSize; i++) {
      for (var b = 0; b < spec.numBlocks; b++) {
        finalCodewords.add(dataBlocks[b][i]);
      }
    }
    for (var i = 0; i < spec.ecCodewordsPerBlock; i++) {
      for (var b = 0; b < spec.numBlocks; b++) {
        finalCodewords.add(ecBlocks[b][i]);
      }
    }

    // 3. Matrix Construction
    final n = spec.size;
    final modules = List.generate(n, (_) => List.filled(n, false));
    final isFunction = List.generate(n, (_) => List.filled(n, false));

    void setFunctionModule(int r, int c, bool dark) {
      if (r < 0 || r >= n || c < 0 || c >= n) return;
      modules[r][c] = dark;
      isFunction[r][c] = true;
    }

    void drawFinderPattern(int top, int left) {
      for (var dr = -1; dr <= 7; dr++) {
        for (var dc = -1; dc <= 7; dc++) {
          final r = top + dr;
          final c = left + dc;
          if (r < 0 || r >= n || c < 0 || c >= n) continue;
          final inOuter =
              dr >= 0 && dr <= 6 && dc >= 0 && dc <= 6 &&
              (dr == 0 || dr == 6 || dc == 0 || dc == 6);
          final inInner = dr >= 2 && dr <= 4 && dc >= 2 && dc <= 4;
          setFunctionModule(r, c, inOuter || inInner);
        }
      }
    }

    drawFinderPattern(0, 0);
    drawFinderPattern(0, n - 7);
    drawFinderPattern(n - 7, 0);

    // Timing patterns
    for (var i = 8; i < n - 8; i++) {
      setFunctionModule(6, i, i % 2 == 0);
      setFunctionModule(i, 6, i % 2 == 0);
    }

    // Alignment patterns
    final centers = spec.alignmentCenters;
    for (final r in centers) {
      for (final c in centers) {
        if ((r == 6 && c == 6) ||
            (r == 6 && c == n - 7) ||
            (r == n - 7 && c == 6)) {
          continue;
        }
        for (var dr = -2; dr <= 2; dr++) {
          for (var dc = -2; dc <= 2; dc++) {
            final dark =
                dr.abs() == 2 || dc.abs() == 2 || (dr == 0 && dc == 0);
            setFunctionModule(r + dr, c + dc, dark);
          }
        }
      }
    }

    // Dark module & reserved format areas
    setFunctionModule(4 * spec.version + 9, 8, true);
    for (var i = 0; i < 9; i++) {
      if (!isFunction[8][i]) setFunctionModule(8, i, false);
      if (!isFunction[i][8]) setFunctionModule(i, 8, false);
    }
    for (var i = 0; i < 8; i++) {
      if (!isFunction[8][n - 1 - i]) setFunctionModule(8, n - 1 - i, false);
      if (!isFunction[n - 1 - i][8]) setFunctionModule(n - 1 - i, 8, false);
    }

    if (spec.version >= 7) {
      var rem = spec.version;
      for (var i = 0; i < 12; i++) {
        rem = (rem << 1) ^ ((rem >> 11) * 0x1F25);
      }
      final vBits = (spec.version << 12) | rem;
      for (var i = 0; i < 18; i++) {
        final bit = ((vBits >> i) & 1) != 0;
        final a = n - 11 + (i % 3);
        final b = i ~/ 3;
        setFunctionModule(b, a, bit);
        setFunctionModule(a, b, bit);
      }
    }

    // 4. Zig-zag Data Bit Placement & Mask 0 ((r + c) % 2 == 0)
    final allBits = <bool>[];
    for (final cw in finalCodewords) {
      for (var i = 7; i >= 0; i--) {
        allBits.add(((cw >> i) & 1) != 0);
      }
    }

    var bitIdx = 0;
    var upward = true;
    for (var right = n - 1; right >= 1; right -= 2) {
      if (right == 6) right = 5;
      for (var vert = 0; vert < n; vert++) {
        final r = upward ? (n - 1 - vert) : vert;
        for (var j = 0; j < 2; j++) {
          final c = right - j;
          if (!isFunction[r][c]) {
            final dataBit = bitIdx < allBits.length ? allBits[bitIdx] : false;
            bitIdx++;
            final maskBit = (r + c) % 2 == 0;
            modules[r][c] = dataBit ^ maskBit;
          }
        }
      }
      upward = !upward;
    }

    // 5. Format information for ECC Level L (01) + Mask 0 (000) -> 0x77C4
    //    Per ISO/IEC 18004 Section 7.9, MSB (bit 14) is placed first in both
    //    the top-left copy and the split bottom-left/top-right copy.
    const formatBits = 0x77C4;
    bool fmtBit(int i) => ((formatBits >> i) & 1) != 0;

    // Copy 1: around top-left finder pattern
    for (var i = 0; i <= 5; i++) {
      modules[8][i] = fmtBit(14 - i);
    }
    modules[8][7] = fmtBit(8);
    modules[8][8] = fmtBit(7);
    modules[7][8] = fmtBit(6);
    for (var i = 0; i <= 5; i++) {
      modules[5 - i][8] = fmtBit(5 - i);
    }

    // Copy 2: bottom-left vertical (bits 14..8) & top-right horizontal (bits 7..0)
    for (var i = 0; i < 7; i++) {
      modules[n - 1 - i][8] = fmtBit(14 - i);
    }
    for (var i = 0; i < 8; i++) {
      modules[8][n - 8 + i] = fmtBit(7 - i);
    }

    return modules;
  }

  static List<int> _computeReedSolomon(List<int> data, int degree) {
    final exp = List<int>.filled(512, 0);
    final log = List<int>.filled(256, 0);
    var x = 1;
    for (var i = 0; i < 255; i++) {
      exp[i] = x;
      exp[i + 255] = x;
      log[x] = i;
      x <<= 1;
      if ((x & 0x100) != 0) x ^= 0x11D;
    }

    int gfMul(int a, int b) {
      if (a == 0 || b == 0) return 0;
      return exp[log[a] + log[b]];
    }

    var gen = <int>[1];
    for (var i = 0; i < degree; i++) {
      final next = List<int>.filled(gen.length + 1, 0);
      final root = exp[i];
      for (var j = 0; j < gen.length; j++) {
        next[j] ^= gen[j];
        next[j + 1] ^= gfMul(gen[j], root);
      }
      gen = next;
    }

    final rem = List<int>.filled(degree, 0);
    for (final b in data) {
      final factor = b ^ rem[0];
      for (var i = 0; i < degree - 1; i++) {
        rem[i] = rem[i + 1] ^ gfMul(gen[i + 1], factor);
      }
      rem[degree - 1] = gfMul(gen[degree], factor);
    }
    return rem;
  }
}
