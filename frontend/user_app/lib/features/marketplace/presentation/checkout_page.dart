import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:geolocator/geolocator.dart';
import 'dart:math';

import 'dart:async';

import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../application/marketplace_store.dart';
import '../data/marketplace_repository.dart';
import 'widgets/marketplace_bottom_nav.dart';

enum FulfillmentType { delivery, pickup }

enum PaymentMethod { cash, card }

class CheckoutPage extends StatefulWidget {
  const CheckoutPage({super.key});

  @override
  State<CheckoutPage> createState() => _CheckoutPageState();
}

class _CheckoutPageState extends State<CheckoutPage> {
  final _formKey = GlobalKey<FormState>();

  final _repository = MarketplaceRepository();

  FulfillmentType _fulfillment = FulfillmentType.delivery;
  PaymentMethod _payment = PaymentMethod.cash;

  final _street = TextEditingController();
  String? _selectedCity;
  final _phone = TextEditingController();
  double? _deliveryLat;
  double? _deliveryLng;

  static const List<String> _cities = [
    'Colombo',
    'Kandy',
    'Galle',
    'Jaffna',
    'Negombo',
    'Kurunegala',
    'Anuradhapura',
    'Ratnapura',
    'Matara',
    'Batticaloa',
    'Trincomalee',
    'Badulla',
    'Nuwara Eliya',
    'Kalutara',
    'Polonnaruwa',
  ];

  bool _placing = false;

  @override
  void dispose() {
    _street.dispose();
    _phone.dispose();
    super.dispose();
  }

  String? _required(String? value, String label) {
    if (value == null || value.trim().isEmpty) return 'Enter $label';
    return null;
  }

  String? _phoneValidator(String? value) {
    final base = _required(value, 'phone number');
    if (base != null) return base;
    final cleaned = value!.replaceAll(RegExp(r'[\s-]'), '');
    final pattern = RegExp(r'^\+?\d{7,15}$');
    if (!pattern.hasMatch(cleaned)) return 'Enter a valid phone number';
    return null;
  }

  Future<void> _placeOrder() async {
    final store = MarketplaceStore.instance;
    if (store.cartItems.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Your cart is empty.')));
      return;
    }

    if (_payment == PaymentMethod.card) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Card payment is not available yet.')),
      );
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
      if ((_selectedCity ?? '').trim().isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Please select your city.')),
        );
        return;
      }
      if (_deliveryLat == null || _deliveryLng == null) {
        await _captureDeliveryLocation();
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
    }

    setState(() => _placing = true);
    try {
      final orderId = await _repository.placeOrderFromCart(
        fulfillmentType: _fulfillment.index,
        deliveryStreet: _fulfillment == FulfillmentType.delivery
            ? _street.text.trim()
            : null,
        deliveryCity: _fulfillment == FulfillmentType.delivery
            ? (_selectedCity ?? '').trim()
            : null,
        contactPhone: _fulfillment == FulfillmentType.delivery
            ? _phone.text.trim()
            : null,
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
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(_errorMessage(e) ?? 'Failed to place order.')),
      );
    } finally {
      if (mounted) setState(() => _placing = false);
    }
  }

  Future<void> _captureDeliveryLocation() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location services are disabled.')),
      );
      return;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Location permission is required for delivery.'),
        ),
      );
      return;
    }

    final position = await Geolocator.getCurrentPosition();
    if (!mounted) return;
    setState(() {
      _deliveryLat = position.latitude;
      _deliveryLng = position.longitude;
    });
  }

  String? _errorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map) {
        final message = data['message'] ?? data['title'];
        if (message != null) {
          return message.toString();
        }
      }
      return error.message;
    }
    return null;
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
          final subtotal = items.fold<double>(
            0,
            (sum, item) => sum + item.price * store.cartQuantity(item.id),
          );
          // Mirrors backend DeliveryFeeConfig (appsettings.json)
          // BaseFee=40, MinimumFee=60, MaximumFee=500, PerKmRate=30
          const double _minimumFee = 60.0;
          final double deliveryFee =
              _fulfillment == FulfillmentType.delivery ? _minimumFee : 0.0;
          final double grandTotal = subtotal + deliveryFee;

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
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 12),
                      if (items.isEmpty)
                        const Text('No items in cart.')
                      else
                        ...items.map((p) {
                          final qty = store.cartQuantity(p.id);
                          final line = p.price * qty;
                          return Padding(
                            padding: const EdgeInsets.only(bottom: 10),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    '${p.title} × $qty',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                                Text(
                                  'LKR ${line.toStringAsFixed(2)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      const Divider(height: 18),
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
                            'LKR ${subtotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                            ),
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
                              'LKR ${deliveryFee.toStringAsFixed(2)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: Color(0xFF0EA5E9),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        const Text(
                          'Min. LKR 60 · Final fee based on distance (LKR 30/km)',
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
                            'Total',
                            style: TextStyle(fontWeight: FontWeight.w800),
                          ),
                          const Spacer(),
                          Text(
                            'LKR ${grandTotal.toStringAsFixed(2)}',
                            style: const TextStyle(
                              fontSize: 16,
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
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Fulfillment',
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
                            child: Text('Delivery'),
                          ),
                          DropdownMenuItem(
                            value: FulfillmentType.pickup,
                            child: Text('Pickup'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _fulfillment = v);
                        },
                      ),
                      if (_fulfillment == FulfillmentType.delivery) ...[
                        const SizedBox(height: 6),
                        TextFormField(
                          controller: _street,
                          decoration: const InputDecoration(
                            labelText: 'Street address',
                            prefixIcon: Icon(Icons.home_outlined),
                          ),
                          validator: (v) => _required(v, 'street address'),
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        DropdownButtonFormField<String>(
                          initialValue: _selectedCity,
                          decoration: const InputDecoration(
                            labelText: 'City',
                            prefixIcon: Icon(Icons.location_city_outlined),
                          ),
                          items: _cities
                              .map(
                                (city) => DropdownMenuItem<String>(
                                  value: city,
                                  child: Text(city),
                                ),
                              )
                              .toList(),
                          validator: (v) => _required(v, 'city'),
                          onChanged: (value) {
                            setState(() => _selectedCity = value);
                          },
                        ),
                        const SizedBox(height: AppSpacing.sm),
                        TextFormField(
                          controller: _phone,
                          keyboardType: TextInputType.phone,
                          decoration: const InputDecoration(
                            labelText: 'Phone number',
                            prefixIcon: Icon(Icons.phone_outlined),
                          ),
                          validator: _phoneValidator,
                        ),
                        const SizedBox(height: AppSpacing.sm),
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
                              onPressed: _captureDeliveryLocation,
                              icon: const Icon(Icons.my_location_outlined),
                              label: const Text('Use GPS'),
                            ),
                          ],
                        ),
                      ] else ...[
                        const SizedBox(height: 6),
                        Text(
                          'Pickup at the seller location shown on the product.',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                PremiumSurfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Payment',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                      const SizedBox(height: 10),
                      DropdownButtonFormField<PaymentMethod>(
                        key: ValueKey('${_payment.name}-${_fulfillment.name}'),
                        initialValue: _payment,
                        decoration: const InputDecoration(
                          labelText: 'Payment method',
                          prefixIcon: Icon(Icons.payments_outlined),
                        ),
                        items: [
                          DropdownMenuItem(
                            value: PaymentMethod.cash,
                            child: Text(
                              _fulfillment == FulfillmentType.delivery
                                  ? 'Cash on delivery'
                                  : 'Cash on pickup',
                            ),
                          ),
                          const DropdownMenuItem(
                            value: PaymentMethod.card,
                            child: Text('Card (coming soon)'),
                          ),
                        ],
                        onChanged: (v) {
                          if (v == null) return;
                          setState(() => _payment = v);
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppSpacing.lg),
                PremiumPrimaryButton(
                  label: 'Place Order',
                  isLoading: _placing,
                  leading: const Icon(Icons.check_circle_outline, size: 18),
                  onPressed: _placing ? null : _placeOrder,
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
