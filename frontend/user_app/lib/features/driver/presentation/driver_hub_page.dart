import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../application/driver_controller.dart';
import '../domain/driver_models.dart';

class DriverHubPage extends ConsumerStatefulWidget {
  const DriverHubPage({super.key});

  @override
  ConsumerState<DriverHubPage> createState() => _DriverHubPageState();
}

class _DriverHubPageState extends ConsumerState<DriverHubPage> {
  final _formKey = GlobalKey<FormState>();
  final _vehicleType = TextEditingController();
  final _licenseNumber = TextEditingController();
  final _nic = TextEditingController();
  final _vehicleRegistration = TextEditingController();
  final _radiusKm = TextEditingController(text: '5');
  Timer? _pollTimer;

  double? _currentLat;
  double? _currentLng;

  @override
  void initState() {
    super.initState();
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!mounted) return;
      ref.read(driverControllerProvider.notifier).refreshOrders();
    });
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _vehicleType.dispose();
    _licenseNumber.dispose();
    _nic.dispose();
    _vehicleRegistration.dispose();
    _radiusKm.dispose();
    super.dispose();
  }

  Future<void> _captureCurrentLocation() async {
    final hasPermission = await _ensureLocationPermission();
    if (!hasPermission) return;

    final position = await Geolocator.getCurrentPosition();
    if (!mounted) return;
    setState(() {
      _currentLat = position.latitude;
      _currentLng = position.longitude;
    });
  }

  Future<bool> _ensureLocationPermission() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      _showSnack('Location services are disabled.');
      return false;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      _showSnack('Location permission is required.');
      return false;
    }

    return true;
  }

  void _showSnack(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(message)));
  }

  String _errorMessage(Object error) {
    if (error is DioException) {
      final data = error.response?.data;
      if (data is Map && data['message'] != null) {
        return data['message'].toString();
      }
      return error.message ?? 'Request failed';
    }
    return error.toString();
  }

  Future<void> _submitApply() async {
    if (!_formKey.currentState!.validate()) return;

    if (_currentLat == null || _currentLng == null) {
      await _captureCurrentLocation();
      if (_currentLat == null || _currentLng == null) return;
    }

    final radius = double.tryParse(_radiusKm.text.trim()) ?? 5;
    if (radius < 2 || radius > 5) {
      _showSnack('Delivery radius must be between 2 and 5 km.');
      return;
    }

    try {
      await ref
          .read(driverControllerProvider.notifier)
          .apply(
            vehicleType: _vehicleType.text.trim(),
            licenseNumber: _licenseNumber.text.trim(),
            nic: _nic.text.trim(),
            vehicleRegistrationNumber: _vehicleRegistration.text.trim(),
            latitude: _currentLat!,
            longitude: _currentLng!,
            maxDeliveryRadiusKm: radius,
          );
      _showSnack('Application submitted. Pending approval.');
    } catch (e) {
      _showSnack(_errorMessage(e));
    }
  }

  Future<void> _refreshLocation() async {
    final hasPermission = await _ensureLocationPermission();
    if (!hasPermission) return;
    final position = await Geolocator.getCurrentPosition();
    setState(() {
      _currentLat = position.latitude;
      _currentLng = position.longitude;
    });
    try {
      await ref
          .read(driverControllerProvider.notifier)
          .updateLocation(
            latitude: position.latitude,
            longitude: position.longitude,
          );
      _showSnack('Location updated.');
    } catch (e) {
      _showSnack(_errorMessage(e));
    }
  }

  Future<void> _updateAvailability(bool value) async {
    try {
      await ref
          .read(driverControllerProvider.notifier)
          .updateAvailability(value);
      _showSnack(value ? 'You are now available.' : 'You are now unavailable.');
    } catch (e) {
      _showSnack(_errorMessage(e));
    }
  }

  Future<void> _setOrderStatus(
    String orderId,
    DriverDeliveryStatus status,
  ) async {
    final label = status.label;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Confirm $label'),
        content: Text('Are you sure you want to mark this order as "$label"?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref
          .read(driverControllerProvider.notifier)
          .updateOrderStatus(orderId: orderId, statusValue: status);
      _showSnack('Order status updated to $label.');
    } catch (e) {
      _showSnack(_errorMessage(e));
    }
  }

  Future<void> _acceptRequest(String requestId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Accept Delivery Request'),
        content: const Text('Do you want to accept this delivery request?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Accept'),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await ref
          .read(driverControllerProvider.notifier)
          .acceptRequest(requestId);
      _showSnack('Delivery request accepted.');
    } catch (e) {
      _showSnack(_errorMessage(e));
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(driverControllerProvider);

    return DefaultTabController(
      length: 3,
      child: Scaffold(
        backgroundColor: const Color(0xFFF6FAF7),
        appBar: AppBar(
          title: const Text('Driver Hub'),
          bottom: const TabBar(
            indicatorColor: Color(0xFF1F7A4D),
            labelColor: Color(0xFF0F172A),
            unselectedLabelColor: Color(0xFF64748B),
            tabs: [
              Tab(text: 'Overview'),
              Tab(text: 'Orders'),
              Tab(text: 'Profile'),
            ],
          ),
        ),
        body: RefreshIndicator(
          onRefresh: () =>
              ref.read(driverControllerProvider.notifier).refreshAll(),
          child: state.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (error, _) => ListView(
              padding: pagePadding(context),
              children: [
                PremiumSurfaceCard(
                  child: Text(
                    'Failed to load driver data: ${_errorMessage(error)}',
                  ),
                ),
              ],
            ),
            data: (data) {
              if (data.profile == null) {
                return _buildApplyView(context);
              }
              return TabBarView(
                children: [
                  _buildOverviewTab(context, data),
                  _buildOrdersTab(context, data),
                  _buildProfileTab(context, data),
                ],
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _buildApplyView(BuildContext context) {
    return ListView(
      padding: pagePadding(context),
      children: [
        const PremiumSectionTitle(
          title: 'Become a Driver',
          subtitle: 'Apply for community delivery within 2-5 km',
        ),
        const SizedBox(height: AppSpacing.md),
        PremiumSurfaceCard(
          child: Form(
            key: _formKey,
            child: Column(
              children: [
                TextFormField(
                  controller: _vehicleType,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle Type',
                    prefixIcon: Icon(Icons.two_wheeler_outlined),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Vehicle type is required'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _licenseNumber,
                  decoration: const InputDecoration(
                    labelText: 'License Number',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'License number is required'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _nic,
                  decoration: const InputDecoration(
                    labelText: 'NIC',
                    prefixIcon: Icon(Icons.credit_card_outlined),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'NIC is required'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _vehicleRegistration,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle Registration Number',
                    prefixIcon: Icon(Icons.directions_car_outlined),
                  ),
                  validator: (v) => (v == null || v.trim().isEmpty)
                      ? 'Vehicle registration number is required'
                      : null,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _radiusKm,
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                  decoration: const InputDecoration(
                    labelText: 'Max Delivery Radius (2-5 km)',
                    prefixIcon: Icon(Icons.radar_outlined),
                  ),
                  validator: (v) {
                    final parsed = double.tryParse(v ?? '');
                    if (parsed == null) return 'Radius is required';
                    if (parsed < 2 || parsed > 5) {
                      return 'Radius must be between 2 and 5 km';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        _currentLat == null || _currentLng == null
                            ? 'Location not captured'
                            : 'Lat: ${_currentLat!.toStringAsFixed(5)} | Lng: ${_currentLng!.toStringAsFixed(5)}',
                        style: TextStyle(color: Colors.grey.shade700),
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _captureCurrentLocation,
                      icon: const Icon(Icons.my_location_outlined),
                      label: const Text('Use GPS'),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.sm),
                PremiumPrimaryButton(
                  label: 'Submit Driver Application',
                  onPressed: _submitApply,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOverviewTab(BuildContext context, DriverState data) {
    final profile = data.profile!;
    final pendingCount = data.orders
        .where((o) => o.deliveryStatus == DriverDeliveryStatus.assigned)
        .length;

    final pickedUpCount = data.orders
        .where((o) => o.deliveryStatus == DriverDeliveryStatus.pickedUp)
        .length;

    final canToggleAvailability = profile.isApproved;

    return ListView(
      padding: pagePadding(context),
      children: [
        _statusBanner(profile),
        const SizedBox(height: AppSpacing.md),
        PremiumSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Driver Stats',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 12),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  _metricChip(
                    'Completed',
                    '${profile.completedDeliveriesCount}',
                  ),
                  _metricChip('Assigned', '$pendingCount'),
                  _metricChip('Picked Up', '$pickedUpCount'),
                  _metricChip('Pending Requests', '${data.requests.length}'),
                  _metricChip(
                    'Radius',
                    '${profile.maxDeliveryRadiusKm.toStringAsFixed(1)} km',
                  ),
                  _metricChip(
                    'Uptime',
                    profile.isAvailable ? 'Active' : 'Standby',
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
                'Live Location Control',
                style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16),
              ),
              const SizedBox(height: 10),
              Text(
                'Current: ${profile.currentLatitude.toStringAsFixed(5)}, ${profile.currentLongitude.toStringAsFixed(5)}',
                style: TextStyle(color: Colors.grey.shade700),
              ),
              const SizedBox(height: AppSpacing.sm),
              PremiumPrimaryButton(
                label: 'Update GPS Location',
                onPressed: _refreshLocation,
                leading: const Icon(Icons.gps_fixed),
              ),
              const SizedBox(height: AppSpacing.sm),
              SwitchListTile(
                value: profile.isAvailable,
                onChanged: canToggleAvailability ? _updateAvailability : null,
                title: const Text('Availability'),
                subtitle: Text(
                  canToggleAvailability
                      ? 'Toggle if you can accept deliveries'
                      : 'You can go online after admin approval',
                ),
                contentPadding: EdgeInsets.zero,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildOrdersTab(BuildContext context, DriverState data) {
    return ListView(
      padding: pagePadding(context),
      children: [
        if (data.requests.isNotEmpty) ...[
          const PremiumSectionTitle(
            title: 'Pending Delivery Requests',
            subtitle: 'Broadcast requests waiting for your acceptance',
          ),
          const SizedBox(height: AppSpacing.sm),
          ...data.requests.map((request) {
            final secondsLeft = request.expiresAt
                .difference(DateTime.now())
                .inSeconds
                .clamp(0, 999);

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: PremiumSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            request.sellerStoreName,
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(
                              0xFF0EA5E9,
                            ).withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '${secondsLeft}s',
                            style: const TextStyle(
                              color: Color(0xFF0EA5E9),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('Order: ${request.orderId}'),
                    Text(
                      'Total: LKR ${request.totalAmount.toStringAsFixed(2)}',
                    ),
                    if (request.contactPhone != null)
                      Text('Phone: ${request.contactPhone}'),
                    Text(
                      'Address: ${request.deliveryStreet ?? '-'}, ${request.deliveryCity ?? '-'}, ${request.deliveryDistrict ?? '-'}',
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    PremiumPrimaryButton(
                      label: 'Accept Delivery',
                      leading: const Icon(Icons.check_circle_outline),
                      onPressed: () => _acceptRequest(request.id),
                    ),
                  ],
                ),
              ),
            );
          }),
          const SizedBox(height: AppSpacing.md),
        ],
        Row(
          children: [
            const Expanded(
              child: PremiumSectionTitle(
                title: 'Assigned Orders',
                subtitle: 'Quick action cards for delivery operations',
              ),
            ),
            TextButton(
              onPressed: () =>
                  ref.read(driverControllerProvider.notifier).refreshOrders(),
              child: const Text('Refresh'),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        if (data.orders.isEmpty)
          const PremiumSurfaceCard(
            child: Text(
              'No assigned orders yet. New assignments will appear here.',
            ),
          )
        else
          ...data.orders.map((order) {
            final canPickUp =
                order.deliveryStatus == DriverDeliveryStatus.assigned;
            final statusColor = _statusColor(order.deliveryStatus);
            final address = [
              order.deliveryDistrict,
              order.deliveryStreet,
            ].where((e) => (e ?? '').trim().isNotEmpty).join(' - ');

            return Padding(
              padding: const EdgeInsets.only(bottom: AppSpacing.sm),
              child: PremiumSurfaceCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          _shortOrderCode(order.id),
                          style: const TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 8),
                        _StatusChip(
                          label: order.deliveryStatus.label,
                          color: statusColor,
                        ),
                        const SizedBox(width: 8),
                        const _StatusChip(
                          label: 'Paid',
                          color: Color(0xFF16A34A),
                        ),
                        const Spacer(),
                        Text(
                          _timeAgo(order.createdAt),
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        const Icon(Icons.storefront_outlined, size: 16),
                        const SizedBox(width: 6),
                        Expanded(child: Text(order.sellerStoreName)),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.phone_outlined, size: 16),
                        const SizedBox(width: 6),
                        Expanded(child: Text(order.contactPhone ?? '-')),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.location_on_outlined, size: 16),
                        const SizedBox(width: 6),
                        Expanded(child: Text(address.isEmpty ? '-' : address)),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: const [
                        Icon(Icons.shopping_cart_outlined, size: 16),
                        SizedBox(width: 6),
                        Text('Items: '),
                        _ItemPill(label: 'Item x1'),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'TOTAL: LKR ${order.totalAmount.toStringAsFixed(0)}',
                      style: const TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.tonal(
                            onPressed: canPickUp
                                ? () => _setOrderStatus(
                                    order.id,
                                    DriverDeliveryStatus.pickedUp,
                                  )
                                : null,
                            child: const Text('Accept'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: canPickUp
                                ? () => _setOrderStatus(
                                    order.id,
                                    DriverDeliveryStatus.cancelled,
                                  )
                                : null,
                            child: const Text('Reject'),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => _showDriverOrderDetails(order),
                            child: const Text('View'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }

  Widget _buildProfileTab(BuildContext context, DriverState data) {
    final profile = data.profile!;
    return ListView(
      padding: pagePadding(context),
      children: [
        const PremiumSectionTitle(
          title: 'Driver Profile',
          subtitle: 'Identity and vehicle details',
        ),
        const SizedBox(height: AppSpacing.md),
        PremiumSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _profileRow('Vehicle Type', profile.vehicleType),
              _profileRow(
                'Vehicle Registration',
                profile.vehicleRegistrationNumber,
              ),
              _profileRow('License Number', profile.licenseNumber),
              _profileRow('NIC', profile.nic),
              _profileRow('Rating', profile.rating.toStringAsFixed(1)),
              _profileRow(
                'Completed Deliveries',
                '${profile.completedDeliveriesCount}',
              ),
              _profileRow('Created', profile.createdAt.toLocal().toString()),
            ],
          ),
        ),
      ],
    );
  }

  Widget _statusBanner(DriverProfile profile) {
    if (profile.isApproved) {
      return PremiumSurfaceCard(
        child: Row(
          children: [
            const Icon(Icons.verified, color: Color(0xFF16A34A)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                profile.isAvailable
                    ? 'Approved and online. You are visible for assignments.'
                    : 'Approved. Go online to receive assignments.',
                style: const TextStyle(fontWeight: FontWeight.w600),
              ),
            ),
          ],
        ),
      );
    }

    return PremiumSurfaceCard(
      child: const Row(
        children: [
          Icon(Icons.pending_actions, color: Color(0xFFF59E0B)),
          SizedBox(width: 8),
          Expanded(
            child: Text(
              'Application pending admin approval. You cannot go online yet.',
              style: TextStyle(fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _metricChip(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: const TextStyle(fontSize: 11, color: Color(0xFF475569)),
          ),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w800)),
        ],
      ),
    );
  }

  Widget _profileRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        children: [
          SizedBox(
            width: 160,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF475569),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail = clean.isEmpty
        ? '0000'
        : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
  }

  String _timeAgo(DateTime date) {
    final diff = DateTime.now().difference(date);
    if (diff.inMinutes < 1) return 'now';
    if (diff.inHours < 1) return '${diff.inMinutes}m ago';
    if (diff.inDays < 1) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  void _showDriverOrderDetails(DriverOrder order) {
    showDialog<void>(
      context: context,
      builder: (_) => AlertDialog(
        title: Text('Order ${_shortOrderCode(order.id)}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Store: ${order.sellerStoreName}'),
            Text('Status: ${order.deliveryStatus.label}'),
            Text('Phone: ${order.contactPhone ?? '-'}'),
            Text(
              'Address: ${[order.deliveryStreet, order.deliveryCity, order.deliveryDistrict].where((e) => (e ?? '').trim().isNotEmpty).join(', ')}',
            ),
            Text('Total: LKR ${order.totalAmount.toStringAsFixed(0)}'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }

  Color _statusColor(DriverDeliveryStatus status) {
    switch (status) {
      case DriverDeliveryStatus.assigned:
        return const Color(0xFF0EA5E9);
      case DriverDeliveryStatus.pickedUp:
        return const Color(0xFFEA580C);
      case DriverDeliveryStatus.delivered:
        return const Color(0xFF16A34A);
      case DriverDeliveryStatus.cancelled:
        return const Color(0xFFDC2626);
      case DriverDeliveryStatus.pendingAssignment:
        return const Color(0xFFF59E0B);
      case DriverDeliveryStatus.none:
        return const Color(0xFF475569);
    }
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({required this.label, required this.color});

  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        label,
        style: TextStyle(color: color, fontWeight: FontWeight.w600),
      ),
    );
  }
}

class _ItemPill extends StatelessWidget {
  const _ItemPill({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(right: 6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label),
      ),
    );
  }
}
