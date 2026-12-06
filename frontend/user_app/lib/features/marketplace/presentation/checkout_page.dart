import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../../../core/utils/currency_formatter.dart';
import '../../payments/domain/payment_models.dart';
import '../../payments/presentation/wallet_payouts_page.dart';
import '../../user/data/user_repository.dart';
import '../application/marketplace_store.dart';
import '../data/marketplace_repository.dart';
import 'widgets/marketplace_bottom_nav.dart';

enum FulfillmentType { delivery, pickup }

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  static final RegExp _slPhoneRegex = RegExp(r'^(?:\+94|0)\d{9}$');

  final _formKey = GlobalKey<FormState>();
  final _repository = MarketplaceRepository();

  static const double _codDeliveryCapLkr = 5000.0;

  FulfillmentType _fulfillment = FulfillmentType.delivery;
  PaymentMethodOption _paymentMethod = PaymentMethodOption.cashOnDelivery;

  final _street = TextEditingController();
  final _phone = TextEditingController();
  double? _deliveryLat;
  double? _deliveryLng;
  double _deliveryFee = 60;
  String? _profileCity;
  bool _loadingProfile = true;
  bool _capturingGps = false;
  bool _placing = false;

  @override
  void initState() {
    super.initState();
    final store = MarketplaceStore.instance;
    if (store.hasUserLocation) {
      _deliveryLat = store.userLatitude;
      _deliveryLng = store.userLongitude;
      unawaited(_refreshDeliveryFee());
    }
    _loadBuyerProfile();
  }

  @override
  void dispose() {
    _street.dispose();
    _phone.dispose();
    super.dispose();
  }

  Future<void> _loadBuyerProfile() async {
    try {
      final profile = await UserRepository().getProfile();
      if (!mounted) return;
      setState(() {
        _street.text = (profile['addressLine1'] ?? '').toString();
        _phone.text = (profile['phone'] ?? profile['phoneNumber'] ?? '')
            .toString();
        _profileCity = (profile['city'] ?? '').toString().trim();
        _loadingProfile = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadingProfile = false);
    }
  }

  Future<void> _refreshDeliveryFee() async {
    if (_deliveryLat == null || _deliveryLng == null) return;
    try {
      final fee = await _repository.previewDeliveryFee(
        deliveryLat: _deliveryLat!,
        deliveryLng: _deliveryLng!,
      );
      if (mounted) setState(() => _deliveryFee = fee);
    } catch (_) {
      if (mounted) setState(() => _deliveryFee = 60);
    }
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return 'Enter $label';
    return null;
  }

  String? _phoneValidator(String? value) {
    final base = _required(value, 'phone number');
    if (base != null) return base;
    final cleaned = value!.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (!_slPhoneRegex.hasMatch(cleaned)) {
      return 'Use Sri Lankan format (+94XXXXXXXXX or 0XXXXXXXXX)';
    }
    return null;
  }

  static String _normalizeSlPhone(String raw) {
    final cleaned = raw.trim().replaceAll(RegExp(r'[\s-]'), '');
    if (cleaned.startsWith('0') && cleaned.length == 10) {
      return '+94${cleaned.substring(1)}';
    }
    return cleaned;
  }

  Future<void> _placeOrder() async {
    final store = MarketplaceStore.instance;
    if (store.cartItems.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Your cart is empty.')));
      return;
    }

    final cartStoreIds = store.cartItems
        .map((item) => item.sellerStoreId?.trim())
        .whereType<String>()
        .where((id) => id.isNotEmpty)
        .toSet();
    if (cartStoreIds.length > 1) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Your cart has items from multiple stores. Checkout one store at a time.',
          ),
        ),
      );
      return;
    }

    if (_fulfillment == FulfillmentType.delivery) {
      final ok = _formKey.currentState?.validate() ?? false;
      if (!ok) return;
      if (_deliveryLat == null || _deliveryLng == null) {
        await _captureDeliveryLocation();
        if (!mounted) return;
      }
      if (_deliveryLat == null || _deliveryLng == null) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please capture your delivery location.'),
          ),
        );
        return;
      }
      if (_loadingProfile || _profileCity == null || _profileCity!.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Please complete your profile city before delivery.'),
          ),
        );
        return;
      }
    } else if (_phone.text.trim().isNotEmpty) {
      final ok = _formKey.currentState?.validate() ?? false;
      if (!ok) return;
    }

    final unavailable = store.cartItems.where((item) {
      final stock = item.stockQuantity;
      return stock != null &&
          (stock <= 0 || store.cartQuantity(item.id) > stock.floor());
    }).toList();
    if (unavailable.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Some cart quantities exceed current stock.'),
        ),
      );
      return;
    }

    final normalizedPhone = _phone.text.trim().isEmpty
        ? null
        : _normalizeSlPhone(_phone.text);

    final currentSubtotal = store.cartItems.fold<double>(
      0,
      (sum, item) => sum + (item.effectivePrice * store.cartQuantity(item.id)),
    );
    final codCapExceeded =
        _fulfillment == FulfillmentType.delivery &&
        currentSubtotal > _codDeliveryCapLkr;
    final effectivePaymentMethod = codCapExceeded
        ? PaymentMethodOption.onlinePayHere
        : _paymentMethod;

    setState(() => _placing = true);
    try {
      final orderId = await _repository.placeOrderFromCart(
        fulfillmentType: _fulfillment.index,
        paymentMethod: effectivePaymentMethod.apiValue,
        deliveryStreet: _fulfillment == FulfillmentType.delivery
            ? _street.text.trim()
            : null,
        deliveryCity: _fulfillment == FulfillmentType.delivery
            ? _profileCity
            : null,
        deliveryDistrict: _fulfillment == FulfillmentType.delivery
            ? _profileCity
            : null,
        contactPhone: normalizedPhone,
        deliveryLat: _fulfillment == FulfillmentType.delivery
            ? _deliveryLat
            : null,
        deliveryLng: _fulfillment == FulfillmentType.delivery
            ? _deliveryLng
            : null,
      );
      store.clearCart();
      unawaited(store.refreshProducts());
      if (!mounted) return;

      if (effectivePaymentMethod == PaymentMethodOption.onlinePayHere &&
          orderId.isNotEmpty) {
        final paid = await showPayHerePaymentModal(context, orderId: orderId);
        if (!mounted) return;
        final shortCode = _shortOrderCode(orderId);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              paid
                  ? 'Payment confirmed via PayHere. Ref: $shortCode'
                  : 'Order created ($shortCode). You can finish PayHere payment from My Orders.',
            ),
          ),
        );
        context.go('/dashboard/buyer');
        return;
      }

      final shortCode = _shortOrderCode(orderId);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            orderId.isNotEmpty
                ? 'Order placed successfully. Ref: $shortCode'
                : 'Order placed successfully.',
          ),
        ),
      );
      context.go('/dashboard/buyer');
    } catch (e) {
      if (!mounted) return;
      final message = ApiErrorFormatter.format(
        e,
        fallback: 'Failed to place order. Please try again.',
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(message)),
      );
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  Future<void> _captureDeliveryLocation() async {
    if (_capturingGps) return;
    setState(() => _capturingGps = true);

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (_fallbackToStoreLocation()) return;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Location services are disabled. Please enable GPS and try again.',
            ),
          ),
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (_fallbackToStoreLocation()) return;
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location permission is required for delivery.'),
          ),
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      ).timeout(const Duration(seconds: 10));

      if (!mounted) return;
      setState(() {
        _deliveryLat = position.latitude;
        _deliveryLng = position.longitude;
      });
      await _refreshDeliveryFee();
    } catch (_) {
      if (_fallbackToStoreLocation()) return;
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Could not lock GPS signal indoors. Move near a window or select a pin on the Shop map first.',
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _capturingGps = false);
    }
  }

  bool _fallbackToStoreLocation() {
    final store = MarketplaceStore.instance;
    if (store.hasUserLocation && mounted) {
      setState(() {
        _deliveryLat = store.userLatitude;
        _deliveryLng = store.userLongitude;
      });
      unawaited(_refreshDeliveryFee());
      return true;
    }
    return false;
  }

  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail = clean.isEmpty
        ? '0000'
        : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
  }

  @override
  Widget build(BuildContext context) {
    final store = MarketplaceStore.instance;

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/buyer'),
        ),
        title: const Text('Checkout'),
      ),
      bottomNavigationBar: const MarketplaceBottomNav(selectedIndex: 2),
      body: AnimatedBuilder(
        animation: store,
        builder: (context, _) {
          final items = store.cartItems;
          final originalSubtotal = store.cartOriginalSubtotal;
          final effectiveSubtotal = store.cartEffectiveSubtotal;
          final discountSavings = store.cartTotalDiscountSaved;
          final double deliveryFee = _fulfillment == FulfillmentType.delivery
              ? _deliveryFee
              : 0.0;
          final double grandTotal = effectiveSubtotal + deliveryFee;

          return Form(
            key: _formKey,
            child: ListView(
              padding: pagePadding(context),
              children: [
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Order Summary',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                        ),
                      ),
                      const SizedBox(height: 12),
                      if (items.isEmpty)
                        Center(
                          child: Padding(
                            padding: const EdgeInsets.symmetric(vertical: 24),
                            child: Column(
                              children: [
                                Icon(Icons.remove_shopping_cart_outlined, size: 48, color: Colors.grey.shade400),
                                const SizedBox(height: 8),
                                const Text('Your cart is empty', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                                const SizedBox(height: 12),
                                OutlinedButton(
                                  onPressed: () => context.go('/marketplace/shop'),
                                  child: const Text('Browse Marketplace'),
                                ),
                              ],
                            ),
                          ),
                        )
                      else
                        ...items.map((p) {
                          final qty = store.cartQuantity(p.id);
                          final line = p.effectivePrice * qty;
                          final stockMax = (p.stockQuantity != null && p.stockQuantity! > 0)
                              ? p.stockQuantity!.floor()
                              : 999;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 12),
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8FAFC),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFFE2E8F0)),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            p.title,
                                            maxLines: 2,
                                            overflow: TextOverflow.ellipsis,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w800,
                                              fontSize: 14,
                                              color: Color(0xFF0F172A),
                                            ),
                                          ),
                                          const SizedBox(height: 2),
                                          Row(
                                            children: [
                                              Text(
                                                '${CurrencyFormatter.lkr(p.effectivePrice, decimals: 2)} / ${p.unit}',
                                                style: const TextStyle(
                                                  color: Color(0xFF1F7A4D),
                                                  fontWeight: FontWeight.w700,
                                                  fontSize: 12,
                                                ),
                                              ),
                                              if (p.hasDiscount) ...[
                                                const SizedBox(width: 6),
                                                Text(
                                                  CurrencyFormatter.lkr(p.price, decimals: 2),
                                                  style: const TextStyle(
                                                    fontSize: 11,
                                                    color: Color(0xFF94A3B8),
                                                    decoration: TextDecoration.lineThrough,
                                                  ),
                                                ),
                                              ],
                                            ],
                                          ),
                                        ],
                                      ),
                                    ),
                                    Column(
                                      crossAxisAlignment: CrossAxisAlignment.end,
                                      children: [
                                        Text(
                                          CurrencyFormatter.lkr(line, decimals: 2),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 15,
                                            color: Color(0xFF0F172A),
                                          ),
                                        ),
                                        if (p.hasDiscount)
                                          Text(
                                            CurrencyFormatter.lkr(p.price * qty, decimals: 2),
                                            style: const TextStyle(
                                              fontSize: 11,
                                              color: Color(0xFF94A3B8),
                                              decoration: TextDecoration.lineThrough,
                                            ),
                                          ),
                                      ],
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                Row(
                                  children: [
                                    if (p.hasDiscount)
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFFEF2F2),
                                          borderRadius: BorderRadius.circular(6),
                                          border: Border.all(color: const Color(0xFFFECACA)),
                                        ),
                                        child: Text(
                                          'Rescue Deal -${p.discountPercent}%',
                                          style: const TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w800,
                                            color: Color(0xFFB91C1C),
                                          ),
                                        ),
                                      ),
                                    const Spacer(),
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: const Color(0xFFCBD5E1)),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          InkWell(
                                            borderRadius: const BorderRadius.horizontal(left: Radius.circular(7)),
                                            onTap: () {
                                              if (qty <= 1) {
                                                store.removeFromCart(p.id);
                                              } else {
                                                store.setCartQuantity(p.id, qty - 1);
                                              }
                                            },
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              child: Icon(
                                                qty <= 1 ? Icons.delete_outline : Icons.remove,
                                                size: 16,
                                                color: qty <= 1 ? Colors.red.shade400 : const Color(0xFF475569),
                                              ),
                                            ),
                                          ),
                                          Container(
                                            constraints: const BoxConstraints(minWidth: 32),
                                            alignment: Alignment.center,
                                            padding: const EdgeInsets.symmetric(horizontal: 4),
                                            child: Text(
                                              '$qty ${p.unit}',
                                              style: const TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ),
                                          InkWell(
                                            borderRadius: const BorderRadius.horizontal(right: Radius.circular(7)),
                                            onTap: qty >= stockMax
                                                ? null
                                                : () => store.setCartQuantity(p.id, qty + 1),
                                            child: Padding(
                                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                                              child: Icon(
                                                Icons.add,
                                                size: 16,
                                                color: qty >= stockMax ? const Color(0xFFCBD5E1) : const Color(0xFF475569),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          );
                        }),
                      const Divider(height: 18),
                      if (discountSavings > 0) ...[
                        Row(
                          children: [
                            const Text(
                              'Original Price',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              CurrencyFormatter.lkr(
                                originalSubtotal,
                                decimals: 2,
                              ),
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                color: Color(0xFF64748B),
                                decoration: TextDecoration.lineThrough,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Row(
                          children: [
                            const Icon(
                              Icons.eco_outlined,
                              size: 15,
                              color: Color(0xFF16A34A),
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Rescue Discount Savings',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF16A34A),
                                ),
                              ),
                            ),
                            Text(
                              '-${CurrencyFormatter.lkr(discountSavings, decimals: 2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF16A34A),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                      ],
                      Row(
                        children: [
                          const Text(
                            'Subtotal',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: Color(0xFF475569),
                            ),
                          ),
                          const Spacer(),
                          Text(
                            CurrencyFormatter.lkr(
                              effectiveSubtotal,
                              decimals: 2,
                            ),
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                        ],
                      ),
                      if (_fulfillment == FulfillmentType.delivery) ...[
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            const Icon(
                              Icons.local_shipping_outlined,
                              size: 15,
                              color: Color(0xFF0EA5E9),
                            ),
                            const SizedBox(width: 6),
                            const Expanded(
                              child: Text(
                                'Delivery fee (est.)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: Color(0xFF0EA5E9),
                                ),
                              ),
                            ),
                            Text(
                              CurrencyFormatter.lkr(deliveryFee, decimals: 2),
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0EA5E9),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Estimated from your delivery location and distance',
                          style: TextStyle(
                            fontSize: 11,
                            color: Color(0xFF94A3B8),
                          ),
                        ),
                      ],
                      const Divider(height: 18),
                      Row(
                        children: [
                          const Text(
                            'Total Payable',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 15,
                            ),
                          ),
                          const Spacer(),
                          Text(
                            CurrencyFormatter.lkr(grandTotal, decimals: 2),
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: Color(0xFF1F7A4D),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),

                // Payment Method Selector (COD Method 1 + Online PayHere Method 2)
                Builder(
                  builder: (_) {
                    final codCapExceeded =
                        _fulfillment == FulfillmentType.delivery &&
                        effectiveSubtotal > _codDeliveryCapLkr;
                    final selectedMethod = codCapExceeded
                        ? PaymentMethodOption.onlinePayHere
                        : _paymentMethod;

                    Widget buildMethodOption({
                      required PaymentMethodOption option,
                      required IconData icon,
                      required String title,
                      required String subtitle,
                      required String badgeText,
                      required bool disabled,
                    }) {
                      final isSelected = selectedMethod == option && !disabled;
                      final borderColor = disabled
                          ? const Color(0xFFE2E8F0)
                          : isSelected
                              ? const Color(0xFF1F7A4D)
                              : const Color(0xFFDCE7DF);
                      final bgColor = disabled
                          ? const Color(0xFFF8FAFC)
                          : isSelected
                              ? const Color(0xFFF0FDF4)
                              : Colors.white;

                      return InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: disabled
                            ? null
                            : () => setState(() => _paymentMethod = option),
                        child: Opacity(
                          opacity: disabled ? 0.6 : 1.0,
                          child: Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: bgColor,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: borderColor,
                                width: isSelected ? 1.6 : 1.0,
                              ),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(8),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFFDCFCE7)
                                        : const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(10),
                                  ),
                                  child: Icon(
                                    icon,
                                    size: 20,
                                    color: isSelected
                                        ? const Color(0xFF166534)
                                        : const Color(0xFF475569),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              title,
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.w800,
                                                color: Color(0xFF0F172A),
                                              ),
                                            ),
                                          ),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 3,
                                            ),
                                            decoration: BoxDecoration(
                                              color: disabled
                                                  ? const Color(0xFFFEF2F2)
                                                  : const Color(0xFFEAF6EE),
                                              borderRadius:
                                                  BorderRadius.circular(999),
                                            ),
                                            child: Text(
                                              badgeText,
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w700,
                                                color: disabled
                                                    ? const Color(0xFFB91C1C)
                                                    : const Color(0xFF166534),
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                      const SizedBox(height: 3),
                                      Text(
                                        subtitle,
                                        style: const TextStyle(
                                          fontSize: 12,
                                          color: Color(0xFF475569),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Icon(
                                  isSelected
                                      ? Icons.radio_button_checked_rounded
                                      : Icons.radio_button_off_rounded,
                                  size: 20,
                                  color: isSelected
                                      ? const Color(0xFF1F7A4D)
                                      : const Color(0xFF94A3B8),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }

                    return PremiumSurfaceCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Payment Method',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 10),
                          buildMethodOption(
                            option: PaymentMethodOption.cashOnDelivery,
                            icon: Icons.payments_outlined,
                            title: 'Cash on Delivery (COD)',
                            subtitle: codCapExceeded
                                ? 'COD delivery is capped at LKR 5,000. Use Online Payment or Self-Pickup.'
                                : _fulfillment == FulfillmentType.pickup
                                    ? 'Pay cash directly to the seller when collecting your order.'
                                    : 'Pay total cash (produce + delivery fee) to the driver at your doorstep.',
                            badgeText: codCapExceeded ? 'Cap LKR 5,000' : 'Cash',
                            disabled: codCapExceeded,
                          ),
                          const SizedBox(height: 10),
                          buildMethodOption(
                            option: PaymentMethodOption.onlinePayHere,
                            icon: Icons.credit_card_outlined,
                            title: 'Pay Online (PayHere)',
                            subtitle:
                                'Visa, Mastercard, LankaQR, FriMi · Zero cash needed at pickup or doorstep.',
                            badgeText: 'Instant',
                            disabled: false,
                          ),
                        ],
                      ),
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),

                // Fulfillment Card
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Fulfillment & Contact',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<FulfillmentType>(
                        key: ValueKey(_fulfillment),
                        initialValue: _fulfillment,
                        decoration: const InputDecoration(
                          labelText: 'Fulfillment type',
                          prefixIcon: Icon(Icons.local_shipping_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: FulfillmentType.delivery,
                            child: Text('Home Delivery'),
                          ),
                          DropdownMenuItem(
                            value: FulfillmentType.pickup,
                            child: Text('Store Pickup (No Delivery Fee)'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _fulfillment = v);
                        },
                      ),
                      const SizedBox(height: 10),
                      if (_fulfillment == FulfillmentType.pickup)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: Text(
                            'Pickup at the seller store address shown on your order confirmation.',
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                        ),
                      TextFormField(
                        controller: _street,
                        decoration: InputDecoration(
                          labelText: _fulfillment == FulfillmentType.pickup
                              ? 'Street address (Optional)'
                              : 'Street address',
                          prefixIcon: const Icon(Icons.home_outlined),
                        ),
                        validator: (v) => _fulfillment == FulfillmentType.pickup
                            ? null
                            : _required(v, 'street address'),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      TextFormField(
                        controller: _phone,
                        keyboardType: TextInputType.phone,
                        decoration: InputDecoration(
                          labelText: _fulfillment == FulfillmentType.pickup
                              ? 'Phone number (Optional)'
                              : 'Phone number (+94XXXXXXXXX or 07XXXXXXXX)',
                          prefixIcon: const Icon(Icons.phone_outlined),
                        ),
                        validator: (v) => _fulfillment == FulfillmentType.pickup
                            ? (v == null || v.trim().isEmpty
                                  ? null
                                  : _phoneValidator(v))
                            : _phoneValidator(v),
                      ),
                      const SizedBox(height: AppSpacing.sm),
                      if (_fulfillment == FulfillmentType.delivery)
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                _deliveryLat == null || _deliveryLng == null
                                    ? 'Delivery location not captured yet'
                                    : 'Location: ${_deliveryLat!.toStringAsFixed(5)}, ${_deliveryLng!.toStringAsFixed(5)}',
                                style: TextStyle(color: Colors.grey.shade700),
                              ),
                            ),
                            TextButton.icon(
                              onPressed: _capturingGps
                                  ? null
                                  : _captureDeliveryLocation,
                              icon: _capturingGps
                                  ? const SizedBox(
                                      width: 14,
                                      height: 14,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                      ),
                                    )
                                  : const Icon(Icons.my_location_outlined),
                              label: Text(
                                _capturingGps ? 'Locating...' : 'Use GPS',
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                Builder(
                  builder: (_) {
                    final isOnline =
                        (_fulfillment == FulfillmentType.delivery &&
                            effectiveSubtotal > _codDeliveryCapLkr) ||
                        _paymentMethod == PaymentMethodOption.onlinePayHere;
                    return PremiumPrimaryButton(
                      label: isOnline
                          ? 'Pay via PayHere (${CurrencyFormatter.lkr(grandTotal, decimals: 0)})'
                          : 'Place COD Order (${CurrencyFormatter.lkr(grandTotal, decimals: 0)})',
                      isLoading: _placing,
                      leading: Icon(
                        isOnline
                            ? Icons.credit_card_outlined
                            : Icons.payments_outlined,
                        size: 18,
                      ),
                      onPressed:
                          (_placing || items.isEmpty) ? null : _placeOrder,
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.md),
              ],
            ),
          );
        },
      ),
    );
  }
}
