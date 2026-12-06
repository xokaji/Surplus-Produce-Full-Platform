import 'dart:async';
import 'dart:math';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/services/auth_session_service.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/dashboard_mode_switcher.dart';
import '../../../core/ui/order_qr_widgets.dart';
import '../../../core/ui/premium_widgets.dart';
import '../application/driver_controller.dart';
import '../data/driver_route_service.dart';
import '../domain/driver_models.dart';
import 'widgets/driver_active_trip_map.dart';

class DriverHubPage extends ConsumerStatefulWidget {
  const DriverHubPage({super.key, this.initialTabIndex = 0});

  final int initialTabIndex;

  @override
  ConsumerState<DriverHubPage> createState() => _DriverHubPageState();
}

class _DriverHubPageState extends ConsumerState<DriverHubPage> {
  final _formKey = GlobalKey<FormState>();
  final _vehicleType = ValueNotifier<DriverVehicleType>(DriverVehicleType.bike);
  final _vehicleYear = TextEditingController(text: '2020');
  final _licenseNumber = TextEditingController();
  final _vehicleRegistration = TextEditingController();
  final _radiusKm = TextEditingController(text: '5');
  final _imagePicker = ImagePicker();
  final _imageUploadService = BackendImageUploadService();
  Timer? _pollTimer;
  StreamSubscription<Position>? _positionStreamSub;
  DateTime? _lastBackendLocationSyncAt;

  double? _currentLat;
  double? _currentLng;
  String? _vehicleImageUrl;
  String? _nicFrontImageUrl;
  String? _nicBackImageUrl;
  bool _uploadingVehicleImage = false;
  bool _uploadingNicFront = false;
  bool _uploadingNicBack = false;
  bool _isResubmittingMode = false;
  int _driverTabIndex = 0;
  static const List<DriverVehicleType> _vehicleTypeOptions =
      DriverVehicleType.values;

  @override
  void initState() {
    super.initState();
    _driverTabIndex = widget.initialTabIndex.clamp(0, 2);
    _pollTimer = Timer.periodic(const Duration(seconds: 12), (_) {
      if (!mounted) return;
      ref.read(driverControllerProvider.notifier).refreshOrders();
    });
    unawaited(_startLiveTracking());
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    _positionStreamSub?.cancel();
    _vehicleType.dispose();
    _vehicleYear.dispose();
    _licenseNumber.dispose();
    _vehicleRegistration.dispose();
    _radiusKm.dispose();
    super.dispose();
  }

  Future<void> _startLiveTracking() async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) return;

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }
    if (permission == LocationPermission.denied ||
        permission == LocationPermission.deniedForever) {
      return;
    }

    _positionStreamSub?.cancel();
    _positionStreamSub =
        Geolocator.getPositionStream(
          locationSettings: const LocationSettings(
            accuracy: LocationAccuracy.bestForNavigation,
            distanceFilter: 10,
          ),
        ).listen((position) {
          if (!mounted) return;
          setState(() {
            _currentLat = position.latitude;
            _currentLng = position.longitude;
          });

          // Silently sync live GPS to backend at most once every 20 seconds so
          // active-delivery distance/ETA and buyer tracking remain fresh.
          final now = DateTime.now();
          final shouldSync = _lastBackendLocationSyncAt == null ||
              now.difference(_lastBackendLocationSyncAt!) >=
                  const Duration(seconds: 20);
          if (shouldSync) {
            _lastBackendLocationSyncAt = now;
            unawaited(
              ref
                  .read(driverControllerProvider.notifier)
                  .syncLiveLocationSilently(
                    latitude: position.latitude,
                    longitude: position.longitude,
                  ),
            );
          }
        });
  }

  Future<void> _openFullScreenTripMap() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        fullscreenDialog: true,
        builder: (_) => DriverFullScreenTripMapPage(
          liveLat: _currentLat,
          liveLng: _currentLng,
          onRefreshGps: _refreshLocation,
          onConfirmStatusChange: _setOrderStatus,
        ),
      ),
    );
  }

  Future<void> _launchNavigationForOrder(DriverOrder order) async {
    if (!order.hasActiveTargetCoords) {
      _showSnack('Coordinates are not available for this location.');
      return;
    }
    final ok = await DriverRouteService.openExternalNavigation(
      lat: order.activeTargetLat,
      lng: order.activeTargetLng,
      label: order.activeTargetName,
    );
    if (!ok && mounted) {
      _showSnack('Could not open Google Maps on this device.');
    }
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

  void _openResubmitForm(DriverProfile profile) {
    setState(() {
      _isResubmittingMode = true;
      _vehicleType.value = profile.vehicleType;
      _vehicleYear.text = profile.vehicleYear.toString();
      _licenseNumber.text = profile.licenseNumber;
      _vehicleRegistration.text = profile.vehicleRegistrationNumber;
      _radiusKm.text = profile.maxDeliveryRadiusKm > 0
          ? profile.maxDeliveryRadiusKm.toStringAsFixed(0)
          : '5';
      _vehicleImageUrl = profile.vehicleImageUrl;
      _nicFrontImageUrl = profile.nicFrontImageUrl;
      _nicBackImageUrl = profile.nicBackImageUrl;
      _currentLat = profile.currentLatitude;
      _currentLng = profile.currentLongitude;
    });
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

  Future<ImageSource?> _askImageSource() async {
    return showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_library_outlined),
                title: const Text('Choose from gallery'),
                onTap: () => Navigator.of(context).pop(ImageSource.gallery),
              ),
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined),
                title: const Text('Take a photo'),
                onTap: () => Navigator.of(context).pop(ImageSource.camera),
              ),
            ],
          ),
        );
      },
    );
  }

  Future<void> _pickAndUploadDriverImage({
    required String purpose,
    required void Function(String url) onDone,
    required void Function(bool uploading) setLoading,
  }) async {
    final source = await _askImageSource();
    if (source == null) return;

    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (picked == null) return;

    setLoading(true);
    try {
      final url = await _imageUploadService.uploadImage(
        file: picked,
        purpose: purpose,
      );
      if (!mounted) return;
      onDone(url);
    } catch (e) {
      if (!mounted) return;
      _showSnack('Image upload failed: ${_errorMessage(e)}');
    } finally {
      if (mounted) setLoading(false);
    }
  }

  Future<void> _submitApply() async {
    if (!_formKey.currentState!.validate()) return;
    if (_uploadingVehicleImage || _uploadingNicFront || _uploadingNicBack) {
      _showSnack('Please wait for image uploads to complete.');
      return;
    }
    if (_vehicleImageUrl == null ||
        _nicFrontImageUrl == null ||
        _nicBackImageUrl == null) {
      _showSnack('Vehicle image, NIC front, and NIC back images are required.');
      return;
    }

    if (_currentLat == null || _currentLng == null) {
      await _captureCurrentLocation();
      if (_currentLat == null || _currentLng == null) return;
    }

    final radius = double.tryParse(_radiusKm.text.trim()) ?? 5;
    final year = int.tryParse(_vehicleYear.text.trim()) ?? 0;
    if (radius < 2 || radius > 5) {
      _showSnack('Delivery radius must be between 2 and 5 km.');
      return;
    }
    if (year < 1990 || year > DateTime.now().year) {
      _showSnack(
        'Vehicle year must be between 1990 and ${DateTime.now().year}.',
      );
      return;
    }

    try {
      if (_isResubmittingMode) {
        await ref
            .read(driverControllerProvider.notifier)
            .resubmit(
              vehicleType: _vehicleType.value,
              vehicleYear: year,
              vehicleImageUrl: _vehicleImageUrl!,
              licenseNumber: _licenseNumber.text.trim(),
              nicFrontImageUrl: _nicFrontImageUrl!,
              nicBackImageUrl: _nicBackImageUrl!,
              vehicleRegistrationNumber: _vehicleRegistration.text.trim(),
              latitude: _currentLat!,
              longitude: _currentLng!,
              maxDeliveryRadiusKm: radius,
            );
        setState(() => _isResubmittingMode = false);
        _showSnack('Application resubmitted successfully. Pending review.');
      } else {
        await ref
            .read(driverControllerProvider.notifier)
            .apply(
              vehicleType: _vehicleType.value,
              vehicleYear: year,
              vehicleImageUrl: _vehicleImageUrl!,
              licenseNumber: _licenseNumber.text.trim(),
              nicFrontImageUrl: _nicFrontImageUrl!,
              nicBackImageUrl: _nicBackImageUrl!,
              vehicleRegistrationNumber: _vehicleRegistration.text.trim(),
              latitude: _currentLat!,
              longitude: _currentLng!,
              maxDeliveryRadiusKm: radius,
            );
        _showSnack('Application submitted. Pending approval.');
      }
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
      if (status == DriverDeliveryStatus.pickedUp) {
        _showSnack('Order picked up — map switched to Buyer Drop-off!');
      } else if (status == DriverDeliveryStatus.delivered) {
        _showSnack('Delivery completed successfully!');
      } else {
        _showSnack('Order status updated to $label.');
      }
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
      if (mounted && _driverTabIndex != 0) {
        setState(() => _driverTabIndex = 0);
      }
      _showSnack('Delivery accepted — follow the live map to Seller Pickup.');
    } catch (e) {
      _showSnack(_errorMessage(e));
    }
  }

  Future<void> _logout() async {
    await AuthSessionService.logoutAndRedirect(context, mode: 'driver');
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(driverControllerProvider);

    return Scaffold(
      backgroundColor: const Color(0xFFF2F5F3),
      appBar: AppBar(
        backgroundColor: Colors.white,
        surfaceTintColor: Colors.white,
        title: const Padding(
          padding: EdgeInsets.only(left: 12),
          child: Text(
            'Surplify',
            style: TextStyle(
              fontSize: 26,
              fontWeight: FontWeight.w800,
              color: Color(0xFF1F7A4D),
            ),
          ),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  onPressed: () => setState(() => _driverTabIndex = 1),
                  tooltip: 'Orders',
                  icon: const Icon(Icons.receipt_long_outlined),
                ),
              ],
            ),
          ),
        ],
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
            if (data.profile == null || _isResubmittingMode) {
              return _buildApplyView(context);
            }

            switch (_driverTabIndex) {
              case 0:
                return _buildOverviewTab(context, data);
              case 1:
                return _buildOrdersTab(context, data);
              case 2:
                return _buildProfileTab(context, data);
              default:
                return _buildOverviewTab(context, data);
            }
          },
        ),
      ),
      bottomNavigationBar: (state.valueOrNull?.profile == null || _isResubmittingMode)
          ? null
          : NavigationBar(
        selectedIndex: _driverTabIndex,
        onDestinationSelected: (index) =>
            setState(() => _driverTabIndex = index),
        backgroundColor: const Color(0xFFFCFDFC),
        indicatorColor: const Color(0xFFDCE7DF),
        surfaceTintColor: Colors.transparent,
        height: 74,
        destinations: [
          const NavigationDestination(
            icon: Icon(Icons.dashboard_outlined),
            label: 'Overview',
          ),
          const NavigationDestination(
            icon: Icon(Icons.receipt_long_outlined),
            label: 'Orders',
          ),
          DashboardModeSwitcher.profileDestination(
            context,
            currentMode: DashboardMode.driver,
          ),
        ],
      ),
    );
  }

  Widget _buildApplyView(BuildContext context) {
    return ListView(
      padding: pagePadding(context),
      children: [
        Row(
          children: [
            IconButton.filledTonal(
              onPressed: () {
                if (_isResubmittingMode) {
                  setState(() => _isResubmittingMode = false);
                  return;
                }
                if (context.canPop()) {
                  context.pop();
                } else {
                  context.go('/dashboard/buyer');
                }
              },
              icon: const Icon(Icons.arrow_back_rounded, size: 18),
              tooltip: 'Back',
              visualDensity: VisualDensity.compact,
              style: IconButton.styleFrom(
                minimumSize: const Size(36, 36),
                padding: const EdgeInsets.all(8),
              ),
            ),
            const SizedBox(width: 10),
            Text(
              _isResubmittingMode ? 'Update Application' : 'Driver Registration',
              style: GoogleFonts.inter(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: const Color(0xFF0F172A),
              ),
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.sm),
        PremiumSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEAF6EE),
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.delivery_dining_outlined,
                      color: Color(0xFF166534),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Become a Driver',
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Apply with your vehicle, identity and location details to start delivering within your area.',
                          style: TextStyle(
                            color: Color(0xFF475569),
                            height: 1.35,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        PremiumSurfaceCard(
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Vehicle details',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                ValueListenableBuilder<DriverVehicleType>(
                  valueListenable: _vehicleType,
                  builder: (context, value, _) {
                    return DropdownButtonFormField<DriverVehicleType>(
                      initialValue: value,
                      decoration: const InputDecoration(
                        labelText: 'Vehicle Type',
                        prefixIcon: Icon(Icons.two_wheeler_outlined),
                      ),
                      items: _vehicleTypeOptions
                          .map(
                            (v) => DropdownMenuItem<DriverVehicleType>(
                              value: v,
                              child: Text(v.label),
                            ),
                          )
                          .toList(),
                      onChanged: (next) {
                        if (next != null) _vehicleType.value = next;
                      },
                    );
                  },
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _vehicleYear,
                  keyboardType: TextInputType.number,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle Year',
                    prefixIcon: Icon(Icons.calendar_today_outlined),
                  ),
                  validator: _vehicleYearValidator,
                ),
                const SizedBox(height: AppSpacing.sm),
                TextFormField(
                  controller: _licenseNumber,
                  decoration: const InputDecoration(
                    labelText: 'License Number',
                    prefixIcon: Icon(Icons.badge_outlined),
                  ),
                  validator: _licenseNumberValidator,
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Identity documents',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Upload clear NIC and vehicle images. These are required for approval.',
                  style: TextStyle(color: Colors.grey.shade700, height: 1.3),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ImageUploadField(
                  label: 'Vehicle Image',
                  imageUrl: _vehicleImageUrl,
                  loading: _uploadingVehicleImage,
                  onPick: () => _pickAndUploadDriverImage(
                    purpose: BackendUploadPurpose.driverVehicle,
                    onDone: (url) => setState(() => _vehicleImageUrl = url),
                    setLoading: (loading) =>
                        setState(() => _uploadingVehicleImage = loading),
                  ),
                  onRemove: _vehicleImageUrl == null
                      ? null
                      : () => setState(() => _vehicleImageUrl = null),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ImageUploadField(
                  label: 'NIC Front Image',
                  imageUrl: _nicFrontImageUrl,
                  loading: _uploadingNicFront,
                  onPick: () => _pickAndUploadDriverImage(
                    purpose: BackendUploadPurpose.driverNicFront,
                    onDone: (url) => setState(() => _nicFrontImageUrl = url),
                    setLoading: (loading) =>
                        setState(() => _uploadingNicFront = loading),
                  ),
                  onRemove: _nicFrontImageUrl == null
                      ? null
                      : () => setState(() => _nicFrontImageUrl = null),
                ),
                const SizedBox(height: AppSpacing.sm),
                _ImageUploadField(
                  label: 'NIC Back Image',
                  imageUrl: _nicBackImageUrl,
                  loading: _uploadingNicBack,
                  onPick: () => _pickAndUploadDriverImage(
                    purpose: BackendUploadPurpose.driverNicBack,
                    onDone: (url) => setState(() => _nicBackImageUrl = url),
                    setLoading: (loading) =>
                        setState(() => _uploadingNicBack = loading),
                  ),
                  onRemove: _nicBackImageUrl == null
                      ? null
                      : () => setState(() => _nicBackImageUrl = null),
                ),
                const SizedBox(height: AppSpacing.sm),
                Text(
                  'Service area',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w700,
                    fontSize: 16,
                    letterSpacing: -0.2,
                  ),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _vehicleRegistration,
                  decoration: const InputDecoration(
                    labelText: 'Vehicle Registration Number',
                    prefixIcon: Icon(Icons.directions_car_outlined),
                  ),
                  validator: _vehicleRegistrationValidator,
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
                  validator: _radiusValidator,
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
                  label: _isResubmittingMode
                      ? 'Resubmit Driver Application'
                      : 'Submit Driver Application',
                  onPressed: _submitApply,
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  String? _vehicleYearValidator(String? v) {
    final parsed = int.tryParse((v ?? '').trim());
    if (parsed == null) return 'Vehicle year is required';
    if (parsed < 1990 || parsed > DateTime.now().year) {
      return 'Enter a year between 1990 and ${DateTime.now().year}';
    }
    return null;
  }

  String? _licenseNumberValidator(String? v) {
    if (v == null || v.trim().isEmpty) return 'License number is required';
    return null;
  }

  String? _vehicleRegistrationValidator(String? v) {
    if (v == null || v.trim().isEmpty) {
      return 'Vehicle registration number is required';
    }
    return null;
  }

  String? _radiusValidator(String? v) {
    final parsed = double.tryParse(v ?? '');
    if (parsed == null) return 'Radius is required';
    if (parsed < 2 || parsed > 5) {
      return 'Radius must be between 2 and 5 km';
    }
    return null;
  }

  IconData _getVehicleIcon(DriverVehicleType type) {
    switch (type) {
      case DriverVehicleType.bicycle:
        return Icons.pedal_bike_rounded;
      case DriverVehicleType.bike:
        return Icons.two_wheeler_rounded;
      case DriverVehicleType.car:
        return Icons.directions_car_rounded;
      case DriverVehicleType.van:
        return Icons.local_shipping_rounded;
    }
  }

  String _getDriverInitials(String name) {
    final parts = name.trim().split(RegExp(r'\s+'));
    if (parts.isEmpty || parts.first.isEmpty) return 'D';
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return (parts.first.substring(0, 1) + parts.last.substring(0, 1)).toUpperCase();
  }

  Widget _buildOverviewTab(BuildContext context, DriverState data) {
    final profile = data.profile!;
    final pendingCount = data.orders
        .where((o) => o.deliveryStatus == DriverDeliveryStatus.assigned)
        .length;
    final pickedUpCount = data.orders
        .where((o) => o.deliveryStatus == DriverDeliveryStatus.pickedUp)
        .length;
    final activeOrders = data.orders
        .where(
          (o) =>
              o.deliveryStatus == DriverDeliveryStatus.assigned ||
              o.deliveryStatus == DriverDeliveryStatus.pickedUp,
        )
        .toList();

    final isRejected = profile.status == DriverApprovalStatus.rejected;
    final isSuspended = profile.status == DriverApprovalStatus.suspended;
    final canToggleAvailability = profile.isApproved;

    return ListView(
      padding: pagePadding(context),
      children: [
        const SizedBox(height: AppSpacing.xs),
        if (isRejected) ...[
          Container(
            padding: const EdgeInsets.all(AppSpacing.md),
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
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
                      size: 24,
                    ),
                    SizedBox(width: AppSpacing.sm),
                    Expanded(
                      child: Text(
                        'Application Requires Resubmission',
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
                  profile.rejectionReason != null &&
                          profile.rejectionReason!.trim().isNotEmpty
                      ? 'Admin Feedback: "${profile.rejectionReason!.trim()}"'
                      : 'Your driver application or KYC documents were not approved by the admin team.',
                  style: const TextStyle(
                    fontSize: 14,
                    color: Color(0xFF7F1D1D),
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: AppSpacing.md),
                FilledButton.icon(
                  onPressed: () => _openResubmitForm(profile),
                  icon: const Icon(Icons.edit_document),
                  label: const Text('Update & Resubmit Application'),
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
            margin: const EdgeInsets.only(bottom: AppSpacing.sm),
            decoration: BoxDecoration(
              color: const Color(0xFFFFFBEB),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFFCD34D)),
            ),
            child: const Row(
              children: [
                Icon(
                  Icons.warning_amber_rounded,
                  color: Color(0xFFD97706),
                  size: 24,
                ),
                SizedBox(width: AppSpacing.sm),
                Expanded(
                  child: Text(
                    'Your driver account has been suspended. Please contact platform support.',
                    style: TextStyle(
                      color: Color(0xFF92400E),
                      fontWeight: FontWeight.w600,
                      fontSize: 14,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        // 1. AVATAR & DRIVER IDENTITY BAR
        _buildDriverIdentityBar(profile),
        const SizedBox(height: AppSpacing.md),

        // 2. LIVE COVERAGE & ACTIVE TRIP ROUTE MAP (Seller Pickup -> Buyer Drop-off)
        DriverActiveTripMap(
          profile: profile,
          activeOrder: data.activeOrder,
          driverLat: _currentLat,
          driverLng: _currentLng,
          onRefreshGps: _refreshLocation,
          onExpandFullScreen: _openFullScreenTripMap,
          onNavigationFailed: _showSnack,
        ),
        const SizedBox(height: AppSpacing.md),

        // 3. SHIFT GLANCE STRIP
        _buildShiftGlanceStrip(
          completedCount: profile.completedDeliveriesCount,
          activeCount: pendingCount + pickedUpCount,
          requestsCount: data.requests.length,
        ),
        const SizedBox(height: AppSpacing.md),
        // 4. ACTIVE DELIVERY IN PROGRESS (Contextual)
        if (activeOrders.isNotEmpty) ...[
          _buildActiveDeliveryCard(activeOrders.first),
          const SizedBox(height: AppSpacing.md),
        ],

        // 5. DISPATCH REQUESTS (Contextual)
        if (data.requests.isNotEmpty) ...[
          _buildDispatchRequestsSection(data.requests),
          const SizedBox(height: AppSpacing.md),
        ],

        // 6. HERO SHIFT CONTROLLER
        _buildHeroShiftController(profile, canToggleAvailability),
        const SizedBox(height: AppSpacing.lg),

      ],
    );
  }

  Widget _buildDriverIdentityBar(DriverProfile profile) {
    final initials = _getDriverInitials(profile.applicantName);
    final isRejected = profile.status == DriverApprovalStatus.rejected;
    final isSuspended = profile.status == DriverApprovalStatus.suspended;

    final Color statusBg;
    final Color statusTextColor;
    final Color statusBorderColor;
    final String statusLabel;

    if (profile.isApproved) {
      statusBg = const Color(0xFFDCFCE7);
      statusTextColor = const Color(0xFF166534);
      statusBorderColor = const Color(0xFF86EFAC);
      statusLabel = 'Verified';
    } else if (isRejected) {
      statusBg = const Color(0xFFFEF2F2);
      statusTextColor = const Color(0xFF991B1B);
      statusBorderColor = const Color(0xFFFCA5A5);
      statusLabel = 'Rejected';
    } else if (isSuspended) {
      statusBg = const Color(0xFFFFFBEB);
      statusTextColor = const Color(0xFF92400E);
      statusBorderColor = const Color(0xFFFDE68A);
      statusLabel = 'Suspended';
    } else {
      statusBg = const Color(0xFFFEF3C7);
      statusTextColor = const Color(0xFF92400E);
      statusBorderColor = const Color(0xFFFDE68A);
      statusLabel = 'Pending';
    }

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: const Color(0xFF1E5E3A),
            backgroundImage: (profile.applicantProfileImageUrl != null &&
                    profile.applicantProfileImageUrl!.trim().isNotEmpty)
                ? NetworkImage(profile.applicantProfileImageUrl!)
                : null,
            child: (profile.applicantProfileImageUrl == null ||
                    profile.applicantProfileImageUrl!.trim().isEmpty)
                ? Text(
                    initials,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                      fontSize: 16,
                    ),
                  )
                : null,
          ),
          const SizedBox(width: AppSpacing.sm + 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  profile.applicantName.isNotEmpty
                      ? profile.applicantName
                      : 'Driver Partner',
                  style: GoogleFonts.inter(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    letterSpacing: -0.2,
                    color: const Color(0xFF0F172A),
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Icon(
                      _getVehicleIcon(profile.vehicleType),
                      size: 14,
                      color: const Color(0xFF64748B),
                    ),
                    const SizedBox(width: 4),
                    Text(
                      '${profile.vehicleType.label} • ${profile.vehicleRegistrationNumber.isNotEmpty ? profile.vehicleRegistrationNumber : "Registered"}',
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF64748B),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(
                            Icons.star_rounded,
                            size: 13,
                            color: Color(0xFFD97706),
                          ),
                          const SizedBox(width: 2),
                          Text(
                            profile.rating > 0
                                ? profile.rating.toStringAsFixed(1)
                                : 'New',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF92400E),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: statusBg,
              borderRadius: BorderRadius.circular(999),
              border: Border.all(color: statusBorderColor),
            ),
            child: Text(
              statusLabel,
              style: TextStyle(
                color: statusTextColor,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShiftGlanceStrip({
    required int completedCount,
    required int activeCount,
    required int requestsCount,
  }) {
    return Row(
      children: [
        Expanded(
          child: _buildGlanceCard(
            label: 'Completed',
            value: '$completedCount',
            icon: Icons.task_alt_rounded,
            iconColor: const Color(0xFF16A34A),
            iconBg: const Color(0xFFDCFCE7),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _buildGlanceCard(
            label: 'In Progress',
            value: '$activeCount',
            icon: Icons.route_rounded,
            iconColor: const Color(0xFF0284C7),
            iconBg: const Color(0xFFE0F2FE),
          ),
        ),
        const SizedBox(width: AppSpacing.sm),
        Expanded(
          child: _buildGlanceCard(
            label: 'Requests',
            value: '$requestsCount',
            icon: Icons.notifications_active_outlined,
            iconColor: const Color(0xFFD97706),
            iconBg: const Color(0xFFFEF3C7),
          ),
        ),
      ],
    );
  }

  Widget _buildGlanceCard({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x06000000),
            blurRadius: 6,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: iconBg,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Icon(icon, size: 16, color: iconColor),
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: GoogleFonts.inter(
              fontSize: 20,
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 12,
              fontWeight: FontWeight.w500,
              color: Color(0xFF64748B),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveDeliveryCard(DriverOrder order) {
    final isAssigned = order.deliveryStatus == DriverDeliveryStatus.assigned;
    final phaseColor = isAssigned
        ? const Color(0xFF16A34A)
        : const Color(0xFFEA580C);
    final phaseSoft = isAssigned
        ? const Color(0xFFDCFCE7)
        : const Color(0xFFFFEDD5);
    final phaseDark = isAssigned
        ? const Color(0xFF166534)
        : const Color(0xFF9A3412);

    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: phaseColor.withValues(alpha: 0.45)),
        boxShadow: [
          BoxShadow(
            color: phaseColor.withValues(alpha: 0.08),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: phaseColor,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  isAssigned
                      ? Icons.storefront_rounded
                      : Icons.local_shipping_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Active Delivery • ${_shortOrderCode(order.id)}',
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 14.5,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      order.isPrepaidOnline ||
                              order.paymentMethod.toLowerCase().contains(
                                'online',
                              )
                          ? 'Prepaid Online · LKR 0 cash · Earn LKR ${order.deliveryFee.toStringAsFixed(0)} to Wallet'
                          : isAssigned
                              ? 'COD · Pay Seller LKR ${(order.produceSubtotal > 0 ? order.produceSubtotal : (order.totalAmount - order.deliveryFee)).toStringAsFixed(0)} at pickup'
                              : 'COD · Collect LKR ${order.totalAmount.toStringAsFixed(0)} (Keep LKR ${order.deliveryFee.toStringAsFixed(0)})',
                      style: TextStyle(
                        fontSize: 11.5,
                        fontWeight: FontWeight.w700,
                        color: order.isPrepaidOnline
                            ? const Color(0xFF1D4ED8)
                            : const Color(0xFF15803D),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
                decoration: BoxDecoration(
                  color: phaseSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  isAssigned ? 'Step 1 • Pickup' : 'Step 2 • Drop-off',
                  style: TextStyle(
                    color: phaseDark,
                    fontWeight: FontWeight.w800,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // Seller Pickup Stop
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: isAssigned
                  ? const Color(0xFFF0FDF4)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: isAssigned
                    ? const Color(0xFF86EFAC)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  isAssigned
                      ? Icons.storefront_rounded
                      : Icons.check_circle_rounded,
                  size: 18,
                  color: const Color(0xFF16A34A),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            isAssigned
                                ? 'STEP 1 • SELLER PICKUP (ACTIVE)'
                                : 'STEP 1 • PICKED UP FROM SELLER',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: isAssigned
                                  ? const Color(0xFF15803D)
                                  : const Color(0xFF64748B),
                              letterSpacing: 0.4,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        order.sellerStoreName.isNotEmpty
                            ? order.sellerStoreName
                            : 'Partner Store',
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13.5,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        order.formattedSellerAddress,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 8),
          // Buyer Drop-off Stop
          Container(
            padding: const EdgeInsets.all(11),
            decoration: BoxDecoration(
              color: !isAssigned
                  ? const Color(0xFFFFF7ED)
                  : const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: !isAssigned
                    ? const Color(0xFFFDBA74)
                    : const Color(0xFFE2E8F0),
              ),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(
                  Icons.home_rounded,
                  size: 18,
                  color: !isAssigned
                      ? const Color(0xFFEA580C)
                      : const Color(0xFF94A3B8),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        !isAssigned
                            ? 'STEP 2 • BUYER DROP-OFF (ACTIVE)'
                            : 'STEP 2 • NEXT: BUYER DROP-OFF',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w800,
                          color: !isAssigned
                              ? const Color(0xFFC2410C)
                              : const Color(0xFF64748B),
                          letterSpacing: 0.4,
                        ),
                      ),
                      const SizedBox(height: 2),
                      if ((order.buyerName ?? '').trim().isNotEmpty)
                        Text(
                          order.buyerName!.trim(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 13.5,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      Text(
                        order.formattedDeliveryAddress,
                        style: const TextStyle(
                          fontWeight: FontWeight.w500,
                          fontSize: 12,
                          color: Color(0xFF475569),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: phaseColor,
                padding: const EdgeInsets.symmetric(vertical: 12),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.qr_code_scanner_rounded, size: 19),
              label: Text(
                isAssigned
                    ? 'Scan Store Handover QR'
                    : 'Scan Buyer Delivery QR',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                ),
              ),
              onPressed: () async {
                final ok = await OrderQrScannerSheet.show(
                  context,
                  stage: isAssigned
                      ? OrderQrStage.driverPickup
                      : OrderQrStage.buyerDelivery,
                  orderId: order.id,
                  orderCodeHint: _shortOrderCode(order.id),
                );
                if (ok && mounted) {
                  await ref
                      .read(driverControllerProvider.notifier)
                      .refreshOrders();
                  if (isAssigned) {
                    _showSnack(
                      'Order picked up — live map switched to Buyer Drop-off!',
                    );
                  } else {
                    _showSnack('Delivery verified & completed!');
                  }
                }
              },
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              style: OutlinedButton.styleFrom(
                foregroundColor: phaseColor,
                side: BorderSide(color: phaseColor.withValues(alpha: 0.45)),
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: Icon(
                isAssigned
                    ? Icons.inventory_2_outlined
                    : Icons.check_circle_outline,
                size: 18,
              ),
              label: Text(
                isAssigned
                    ? 'Confirm Picked Up from Store'
                    : 'Complete Delivery to Buyer',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
              onPressed: () => _setOrderStatus(
                order.id,
                isAssigned
                    ? DriverDeliveryStatus.pickedUp
                    : DriverDeliveryStatus.delivered,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDispatchRequestsSection(List<DeliveryRequestModel> requests) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFEFF6FF), Color(0xFFDBEAFE)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFF93C5FD)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x141E40AF),
            blurRadius: 10,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.bolt_rounded,
                  color: Colors.white,
                  size: 18,
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Text(
                  '${requests.length} Delivery Request${requests.length > 1 ? "s" : ""} Received',
                  style: const TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 16,
                    color: Color(0xFF1E3A8A),
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 8,
                  vertical: 3,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF2563EB),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: const Text(
                  'New Dispatch',
                  style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ...requests.take(2).map((request) {
            final destination = [
              request.deliveryStreet,
              request.deliveryCity,
              request.deliveryDistrict,
            ].where((e) => (e ?? '').trim().isNotEmpty).join(', ');

            final secondsLeft = request.expiresAt
                .difference(DateTime.now())
                .inSeconds
                .clamp(0, 999);

            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFBFDBFE)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(
                        Icons.storefront_outlined,
                        size: 16,
                        color: Color(0xFF2563EB),
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          request.sellerStoreName.isNotEmpty
                              ? request.sellerStoreName
                              : 'Partner Store',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ),
                      Text(
                        'LKR ${request.totalAmount.toStringAsFixed(0)}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: Color(0xFF16A34A),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 6),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 9,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: request.isPrepaidOnline
                          ? const Color(0xFFEFF6FF)
                          : const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: request.isPrepaidOnline
                            ? const Color(0xFFBFDBFE)
                            : const Color(0xFFFDE68A),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          request.isPrepaidOnline
                              ? Icons.verified_rounded
                              : Icons.payments_outlined,
                          size: 14,
                          color: request.isPrepaidOnline
                              ? const Color(0xFF1D4ED8)
                              : const Color(0xFFB45309),
                        ),
                        const SizedBox(width: 6),
                        Expanded(
                          child: Text(
                            request.isPrepaidOnline
                                ? 'PREPAID ONLINE · LKR 0 cash float · +LKR ${request.deliveryFee.toStringAsFixed(0)} to Wallet'
                                : 'COD · Pay Seller LKR ${(request.cashRequiredAtPickupLkr > 0 ? request.cashRequiredAtPickupLkr : (request.totalAmount - request.deliveryFee)).toStringAsFixed(0)} · Keep LKR ${request.deliveryFee.toStringAsFixed(0)} Cash',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w700,
                              color: request.isPrepaidOnline
                                  ? const Color(0xFF1D4ED8)
                                  : const Color(0xFFB45309),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  if (destination.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(
                          Icons.location_on_outlined,
                          size: 14,
                          color: Color(0xFF64748B),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            destination,
                            style: const TextStyle(
                              color: Color(0xFF64748B),
                              fontSize: 12,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                  const SizedBox(height: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                    decoration: BoxDecoration(
                      color: const Color(0xFFEFF6FF),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(
                          Icons.timer_outlined,
                          size: 13,
                          color: Color(0xFF2563EB),
                        ),
                        const SizedBox(width: 4),
                        Text(
                          'Expires in ${secondsLeft}s',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF1E40AF),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF16A34A),
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      icon: const Icon(Icons.check_circle_outline, size: 16),
                      label: const Text(
                        'Accept Delivery',
                        style: TextStyle(fontWeight: FontWeight.w700),
                      ),
                      onPressed: () => _acceptRequest(request.id),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildHeroShiftController(DriverProfile profile, bool canToggleAvailability) {
    return Container(
      padding: const EdgeInsets.all(AppSpacing.md),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x08000000),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(6),
                decoration: BoxDecoration(
                  color: const Color(0xFFEAF6EE),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(
                  Icons.tune_rounded,
                  size: 18,
                  color: Color(0xFF1E5E3A),
                ),
              ),
              const SizedBox(width: AppSpacing.sm),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Shift Command & Availability',
                      style: GoogleFonts.inter(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                        color: const Color(0xFF0F172A),
                      ),
                    ),
                    Text(
                      profile.isAvailable
                          ? 'Online • Actively receiving delivery dispatches'
                          : (canToggleAvailability
                              ? 'Offline • Tap below to start your shift'
                              : 'Offline • Awaiting admin verification'),
                      style: const TextStyle(
                        fontSize: 12,
                        color: Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Material(
            color: profile.isAvailable
                ? const Color(0xFFDCFCE7)
                : const Color(0xFFF1F5F9),
            borderRadius: BorderRadius.circular(14),
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: canToggleAvailability
                  ? () => _updateAvailability(!profile.isAvailable)
                  : () => _showSnack('Available after admin approval'),
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 14),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: profile.isAvailable
                        ? const Color(0xFF86EFAC)
                        : const Color(0xFFCBD5E1),
                    width: 1.5,
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.power_settings_new_rounded,
                      color: profile.isAvailable
                          ? const Color(0xFF16A34A)
                          : const Color(0xFF64748B),
                      size: 20,
                    ),
                    const SizedBox(width: 8),
                    Text(
                      profile.isAvailable
                          ? 'ON DUTY — TAP TO GO OFFLINE'
                          : 'OFF DUTY — TAP TO GO ONLINE',
                      style: TextStyle(
                        color: profile.isAvailable
                            ? const Color(0xFF166534)
                            : const Color(0xFF334155),
                        fontWeight: FontWeight.w800,
                        fontSize: 13,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFFF8FAFC),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: const Color(0xFFF1F5F9)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.badge_outlined,
                  size: 14,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    profile.licenseNumber.isNotEmpty
                        ? 'License: ${profile.licenseNumber}'
                        : 'Verified Driver',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 11,
                      color: Color(0xFF475569),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                const Icon(
                  Icons.radar_outlined,
                  size: 14,
                  color: Color(0xFF64748B),
                ),
                const SizedBox(width: 4),
                Text(
                  '${profile.maxDeliveryRadiusKm.toStringAsFixed(1)} km radius',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Color(0xFF475569),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildOrdersTab(BuildContext context, DriverState data) {
    return Stack(
      children: [
        ListView(
          padding: pagePadding(context),
          children: [
            const SizedBox(height: AppSpacing.xs),
            if (data.requests.isNotEmpty) ...[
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
                            Container(
                              width: 36,
                              height: 36,
                              decoration: BoxDecoration(
                                color: const Color(0xFFECFEFF),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: const Icon(
                                Icons.delivery_dining_outlined,
                                color: Color(0xFF0369A1),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    request.sellerStoreName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF0F172A),
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    'Order ${_shortOrderCode(request.orderId)}',
                                    style: const TextStyle(
                                      color: Color(0xFF64748B),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(
                                  0xFF2563EB,
                                ).withValues(alpha: 0.12),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: const Text(
                                'New',
                                style: TextStyle(
                                  color: Color(0xFF2563EB),
                                  fontWeight: FontWeight.w700,
                                  fontSize: 12,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 8,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.timer_outlined,
                                size: 16,
                                color: Color(0xFF2563EB),
                              ),
                              const SizedBox(width: 6),
                              Text(
                                'Respond within ${secondsLeft}s',
                                style: const TextStyle(
                                  color: Color(0xFF1E3A8A),
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'LKR ${request.totalAmount.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  color: Color(0xFF0F172A),
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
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
                final canDeliver =
                    order.deliveryStatus == DriverDeliveryStatus.pickedUp;
                final canCancel =
                    order.deliveryStatus == DriverDeliveryStatus.assigned;
                final statusColor = _statusColor(order.deliveryStatus);
                final address = [
                  order.deliveryDistrict,
                  order.deliveryStreet,
                ].where((e) => (e ?? '').trim().isNotEmpty).join(' - ');

                return Padding(
                  padding: const EdgeInsets.only(bottom: AppSpacing.sm),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x120F172A),
                          blurRadius: 10,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
                          decoration: BoxDecoration(
                            color: statusColor.withValues(alpha: 0.08),
                            borderRadius: const BorderRadius.vertical(
                              top: Radius.circular(16),
                            ),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                _statusIconForDriver(order.deliveryStatus),
                                size: 18,
                                color: statusColor,
                              ),
                              const SizedBox(width: 6),
                              Text(
                                _shortOrderCode(order.id),
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const SizedBox(width: 8),
                              _StatusChip(
                                label: order.deliveryStatus.label,
                                color: statusColor,
                              ),
                              const Spacer(),
                              Text(
                                'LKR ${order.totalAmount.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.storefront_outlined,
                                    size: 16,
                                    color: Color(0xFF475569),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      order.sellerStoreName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        color: Color(0xFF0F172A),
                                      ),
                                    ),
                                  ),
                                  Text(
                                    _timeAgo(order.createdAt),
                                    style: const TextStyle(
                                      color: Color(0xFF64748B),
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  _MetaChip(
                                    icon: order.isPrepaidOnline ||
                                            order.paymentMethod
                                                .toLowerCase()
                                                .contains('online')
                                        ? Icons.credit_card_outlined
                                        : Icons.payments_outlined,
                                    label: order.isPrepaidOnline ||
                                            order.paymentMethod
                                                .toLowerCase()
                                                .contains('online')
                                        ? 'Prepaid Online'
                                        : 'COD Cash',
                                    color: order.isPrepaidOnline
                                        ? const Color(0xFF1D4ED8)
                                        : const Color(0xFF16A34A),
                                  ),
                                  const SizedBox(width: 6),
                                  _MetaChip(
                                    icon: Icons.local_shipping_outlined,
                                    label:
                                        'Fee: LKR ${order.deliveryFee.toStringAsFixed(0)}',
                                    color: const Color(0xFF0EA5E9),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.phone_outlined,
                                    size: 16,
                                    color: Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      order.contactPhone ?? '-',
                                      style: const TextStyle(
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 6),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.location_on_outlined,
                                    size: 16,
                                    color: Color(0xFF64748B),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Text(
                                      address.isEmpty ? '-' : address,
                                      style: const TextStyle(
                                        color: Color(0xFF334155),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  const Icon(
                                    Icons.shopping_cart_outlined,
                                    size: 16,
                                    color: Color(0xFF475569),
                                  ),
                                  const SizedBox(width: 6),
                                  Expanded(
                                    child: Wrap(
                                      spacing: 6,
                                      runSpacing: 6,
                                      children: order.items.isEmpty
                                          ? const [_ItemPill(label: 'Produce order')]
                                          : order.items
                                                .map(
                                                  (item) => _ItemPill(
                                                    label:
                                                        '${item.title.isNotEmpty ? item.title : "Item"} x${item.quantityLabel}',
                                                  ),
                                                )
                                                .toList(),
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: AppSpacing.sm),
                              if (canPickUp || canDeliver) ...[
                                Row(
                                  children: [
                                    Expanded(
                                      child: FilledButton.icon(
                                        style: FilledButton.styleFrom(
                                          backgroundColor: canPickUp
                                              ? const Color(0xFF16A34A)
                                              : const Color(0xFFEA580C),
                                        ),
                                        onPressed: order.hasActiveTargetCoords
                                            ? () => _launchNavigationForOrder(
                                                  order,
                                                )
                                            : null,
                                        icon: const Icon(
                                          Icons.directions_rounded,
                                          size: 18,
                                        ),
                                        label: Text(
                                          canPickUp
                                              ? 'Navigate Seller'
                                              : 'Navigate Buyer',
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    OutlinedButton.icon(
                                      onPressed: _openFullScreenTripMap,
                                      icon: const Icon(
                                        Icons.map_outlined,
                                        size: 18,
                                      ),
                                      label: const Text('Live Map'),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 8),
                                SizedBox(
                                  width: double.infinity,
                                  child: FilledButton.icon(
                                    style: FilledButton.styleFrom(
                                      backgroundColor: const Color(0xFF0F172A),
                                    ),
                                    onPressed: () async {
                                      final ok = await OrderQrScannerSheet.show(
                                        context,
                                        stage: canPickUp
                                            ? OrderQrStage.driverPickup
                                            : OrderQrStage.buyerDelivery,
                                        orderId: order.id,
                                        orderCodeHint: _shortOrderCode(
                                          order.id,
                                        ),
                                      );
                                      if (ok && mounted) {
                                        await ref
                                            .read(
                                              driverControllerProvider.notifier,
                                            )
                                            .refreshOrders();
                                        if (canPickUp) {
                                          _showSnack(
                                            'Order picked up — live map switched to Buyer Drop-off!',
                                          );
                                        } else {
                                          _showSnack(
                                            'Delivery verified & completed!',
                                          );
                                        }
                                      }
                                    },
                                    icon: const Icon(
                                      Icons.qr_code_scanner_rounded,
                                      size: 18,
                                    ),
                                    label: Text(
                                      canPickUp
                                          ? 'Scan Store Handover QR'
                                          : 'Scan Buyer Delivery QR',
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              Row(
                                children: [
                                  Expanded(
                                    child: FilledButton.tonal(
                                      onPressed: canPickUp
                                          ? () => _setOrderStatus(
                                              order.id,
                                              DriverDeliveryStatus.pickedUp,
                                            )
                                          : canDeliver
                                          ? () => _setOrderStatus(
                                              order.id,
                                              DriverDeliveryStatus.delivered,
                                            )
                                          : null,
                                      child: Text(
                                        canPickUp
                                            ? 'Picked Up'
                                            : canDeliver
                                            ? 'Delivered'
                                            : 'Update',
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: canCancel
                                          ? () => _setOrderStatus(
                                              order.id,
                                              DriverDeliveryStatus.cancelled,
                                            )
                                          : null,
                                      child: const Text('Unable'),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: () =>
                                          _showDriverOrderDetails(order),
                                      child: const Text('View'),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 84),
          ],
        ),
        Positioned(
          right: AppSpacing.lg,
          bottom: AppSpacing.lg,
          child: FloatingActionButton(
            heroTag: 'driver-orders-refresh',
            tooltip: 'Refresh orders',
            onPressed: () =>
                ref.read(driverControllerProvider.notifier).refreshOrders(),
            backgroundColor: const Color(0xFF0F766E),
            foregroundColor: Colors.white,
            child: const Icon(Icons.autorenew_rounded),
          ),
        ),
      ],
    );
  }

  Widget _buildProfileTab(BuildContext context, DriverState data) {
    final profile = data.profile!;
    return ListView(
      padding: pagePadding(context).copyWith(top: 6, bottom: 8),
      children: [
        const DashboardModeSwitcher(currentMode: DashboardMode.driver),
        const SizedBox(height: AppSpacing.sm),
        PremiumSurfaceCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 28,
                    backgroundColor: const Color(0xFFDDEEE2),
                    backgroundImage:
                        (profile.applicantProfileImageUrl ?? '').trim().isEmpty
                        ? null
                        : NetworkImage(
                            profile.applicantProfileImageUrl!.trim(),
                          ),
                    child:
                        (profile.applicantProfileImageUrl ?? '')
                            .trim()
                            .isNotEmpty
                        ? null
                        : Text(
                            _initials(profile.applicantName, fallback: 'D'),
                            style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: Color(0xFF1F7A4D),
                            ),
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          profile.applicantName.trim().isEmpty
                              ? 'Driver ${profile.id.substring(0, profile.id.length > 6 ? 6 : profile.id.length)}'
                              : profile.applicantName.trim(),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 18,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          profile.isApproved
                              ? 'Approved Driver'
                              : 'Pending Approval',
                          style: TextStyle(color: Colors.grey.shade700),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              _profileLine(
                icon: Icons.two_wheeler_outlined,
                label: 'Vehicle Type',
                value: profile.vehicleType.label,
              ),
              const SizedBox(height: 8),
              _profileLine(
                icon: Icons.calendar_today_outlined,
                label: 'Vehicle Year',
                value: '${profile.vehicleYear}',
              ),
              const SizedBox(height: 8),
              _profileLine(
                icon: Icons.directions_car_outlined,
                label: 'Registration Number',
                value: profile.vehicleRegistrationNumber,
              ),
              const SizedBox(height: 8),
              _profileLine(
                icon: Icons.badge_outlined,
                label: 'License Number',
                value: profile.licenseNumber,
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        Wrap(
          spacing: 10,
          runSpacing: 10,
          children: [
            _driverMetricCard(
              'Completed Deliveries',
              '${profile.completedDeliveriesCount}',
              Icons.task_alt_outlined,
            ),
            _driverMetricCard(
              'Rating',
              profile.rating.toStringAsFixed(1),
              Icons.star_outline,
            ),
            _driverMetricCard(
              'Service Radius',
              '${profile.maxDeliveryRadiusKm.toStringAsFixed(1)} km',
              Icons.radar_outlined,
            ),
            _driverMetricCard(
              'Status',
              profile.isAvailable ? 'Online' : 'Offline',
              Icons.wifi_tethering_outlined,
            ),
            _driverMetricCard(
              'Member Since',
              '${profile.createdAt.year}',
              Icons.calendar_today_outlined,
            ),
            _driverMetricCard(
              'Location',
              '${profile.currentLatitude.toStringAsFixed(4)}, ${profile.currentLongitude.toStringAsFixed(4)}',
              Icons.my_location_outlined,
            ),
          ],
        ),
        const SizedBox(height: AppSpacing.md),
        _actionTile(
          icon: Icons.account_balance_wallet_outlined,
          title: 'Earnings & Payout Wallet',
          subtitle: 'View online wallet balance, COD stats & bank withdrawals',
          onTap: () => context.push('/driver/wallet'),
        ),
        const SizedBox(height: AppSpacing.sm),
        _actionTile(
          icon: Icons.person_outline,
          title: 'Open Driver Profile',
          subtitle: 'View driver stats and account information',
          onTap: () => context.push('/profile/driver'),
        ),
        const SizedBox(height: AppSpacing.sm),
        _actionTile(
          icon: Icons.support_agent_outlined,
          title: 'Help & Support',
          subtitle: 'Submit a support ticket or view My Tickets',
          onTap: () => context.push('/support/report?role=driver'),
        ),
        const SizedBox(height: AppSpacing.md),
        OutlinedButton.icon(
          onPressed: _logout,
          icon: const Icon(Icons.logout, color: Color(0xFFB91C1C)),
          label: const Text('Logout'),
          style: OutlinedButton.styleFrom(
            foregroundColor: const Color(0xFFB91C1C),
            side: const BorderSide(color: Color(0xFFFCA5A5)),
            minimumSize: const Size.fromHeight(44),
          ),
        ),
      ],
    );
  }

  Widget _actionTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Ink(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFEAF6EE),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, size: 18, color: const Color(0xFF1F7A4D)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFF64748B),
                    ),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right_rounded, color: Color(0xFF94A3B8)),
          ],
        ),
      ),
    );
  }

  Widget _driverMetricCard(String label, String value, IconData icon) {
    return SizedBox(
      width:
          (MediaQuery.of(context).size.width -
              pagePadding(context).horizontal -
              10) /
          2,
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: const Color(0xFF1F7A4D)),
            const SizedBox(height: 8),
            Text(
              value,
              style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(color: Color(0xFF64748B), fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }

  Widget _profileLine({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 16, color: const Color(0xFF64748B)),
        const SizedBox(width: 8),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(
                    fontSize: 13,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w700,
                  ),
                ),
                TextSpan(
                  text: value,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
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
      builder: (_) {
        final address = [
          order.deliveryStreet,
          order.deliveryCity,
          order.deliveryDistrict,
        ].where((e) => (e ?? '').trim().isNotEmpty).join(', ');
        final statusColor = _statusColor(order.deliveryStatus);

        return Dialog(
          insetPadding: const EdgeInsets.symmetric(
            horizontal: 16,
            vertical: 24,
          ),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
          ),
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520, maxHeight: 620),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.fromLTRB(14, 12, 10, 12),
                  decoration: BoxDecoration(
                    color: statusColor.withValues(alpha: 0.1),
                    borderRadius: const BorderRadius.vertical(
                      top: Radius.circular(18),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: statusColor.withValues(alpha: 0.3),
                          ),
                        ),
                        child: Icon(
                          _statusIconForDriver(order.deliveryStatus),
                          color: statusColor,
                          size: 18,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Order ${_shortOrderCode(order.id)}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 16,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              order.deliveryStatus.label,
                              style: const TextStyle(
                                color: Color(0xFF475569),
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.of(context).pop(),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _DetailRow(
                          icon: Icons.storefront_outlined,
                          label: 'Seller Store',
                          value: order.sellerStoreName,
                        ),
                        _DetailRow(
                          icon: Icons.location_city_outlined,
                          label: 'Pickup Address',
                          value: order.formattedSellerAddress,
                        ),
                        if ((order.sellerPhone ?? '').trim().isNotEmpty)
                          _DetailRow(
                            icon: Icons.call_outlined,
                            label: 'Seller Phone',
                            value: order.sellerPhone!.trim(),
                          ),
                        if ((order.buyerName ?? '').trim().isNotEmpty)
                          _DetailRow(
                            icon: Icons.person_outline,
                            label: 'Buyer',
                            value: order.buyerName!.trim(),
                          ),
                        _DetailRow(
                          icon: Icons.phone_outlined,
                          label: 'Buyer Phone',
                          value: order.buyerDisplayPhone ?? '-',
                        ),
                        _DetailRow(
                          icon: Icons.location_on_outlined,
                          label: 'Drop-off Address',
                          value: address.isEmpty ? '-' : address,
                        ),
                        _DetailRow(
                          icon: Icons.shopping_cart_outlined,
                          label: 'Items',
                          value: order.items.isEmpty
                              ? 'Produce order'
                              : order.items
                                    .map(
                                      (i) =>
                                          '${i.title.isNotEmpty ? i.title : "Item"} x${i.quantityLabel}',
                                    )
                                    .join(', '),
                        ),
                        if (order.deliveryFee > 0)
                          _DetailRow(
                            icon: Icons.local_shipping_outlined,
                            label: 'Delivery Fee',
                            value: 'LKR ${order.deliveryFee.toStringAsFixed(0)}',
                          ),
                        const SizedBox(height: 12),
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8FAFC),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: const Color(0xFFE2E8F0)),
                          ),
                          child: Row(
                            children: [
                              const Text(
                                'Order Total',
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'LKR ${order.totalAmount.toStringAsFixed(0)}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w800,
                                  fontSize: 16,
                                  color: Color(0xFF0F172A),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 0, 14, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton.tonal(
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Close'),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Color _statusColor(DriverDeliveryStatus status) {
    switch (status) {
      case DriverDeliveryStatus.assigned:
        return const Color(0xFF16A34A);
      case DriverDeliveryStatus.pickedUp:
        return const Color(0xFFEA580C);
      case DriverDeliveryStatus.delivered:
        return const Color(0xFF15803D);
      case DriverDeliveryStatus.cancelled:
        return const Color(0xFFDC2626);
      case DriverDeliveryStatus.pendingAssignment:
      case DriverDeliveryStatus.searchingDriver:
        return const Color(0xFFF59E0B);
      case DriverDeliveryStatus.driverNotAvailable:
        return const Color(0xFF64748B);
      case DriverDeliveryStatus.none:
        return const Color(0xFF475569);
    }
  }

  IconData _statusIconForDriver(DriverDeliveryStatus status) {
    switch (status) {
      case DriverDeliveryStatus.assigned:
        return Icons.storefront_rounded;
      case DriverDeliveryStatus.pendingAssignment:
      case DriverDeliveryStatus.searchingDriver:
        return Icons.schedule_rounded;
      case DriverDeliveryStatus.pickedUp:
        return Icons.local_shipping_outlined;
      case DriverDeliveryStatus.delivered:
        return Icons.verified_rounded;
      case DriverDeliveryStatus.cancelled:
      case DriverDeliveryStatus.driverNotAvailable:
        return Icons.cancel_outlined;
      case DriverDeliveryStatus.none:
        return Icons.help_outline;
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

class _MetaChip extends StatelessWidget {
  const _MetaChip({
    required this.icon,
    required this.label,
    required this.color,
  });

  final IconData icon;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.12),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w700,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF64748B)),
          const SizedBox(width: 8),
          Expanded(
            child: RichText(
              text: TextSpan(
                style: const TextStyle(color: Color(0xFF0F172A), fontSize: 13),
                children: [
                  TextSpan(
                    text: '$label: ',
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                  TextSpan(text: value),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ImageUploadField extends StatelessWidget {
  const _ImageUploadField({
    required this.label,
    required this.imageUrl,
    required this.loading,
    required this.onPick,
    this.onRemove,
  });

  final String label;
  final String? imageUrl;
  final bool loading;
  final VoidCallback onPick;
  final VoidCallback? onRemove;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        InkWell(
          onTap: loading ? null : onPick,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            height: 110,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFD7E3D9)),
              color: const Color(0xFFF8FCF9),
            ),
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : imageUrl == null
                ? const Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.cloud_upload_outlined,
                          color: Color(0xFF1F7A4D),
                        ),
                        SizedBox(height: 6),
                        Text(
                          'Tap to upload',
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                        SizedBox(height: 4),
                        Text(
                          'Clear image preferred',
                          style: TextStyle(
                            fontSize: 12,
                            color: Color(0xFF64748B),
                          ),
                        ),
                      ],
                    ),
                  )
                : Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(imageUrl!, fit: BoxFit.cover),
                      ),
                      if (onRemove != null)
                        Positioned(
                          top: 8,
                          right: 8,
                          child: IconButton.filledTonal(
                            onPressed: onRemove,
                            icon: const Icon(Icons.delete_outline),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

String _initials(String name, {required String fallback}) {
  final trimmed = name.trim();
  if (trimmed.isEmpty) return fallback;
  final parts = trimmed
      .split(RegExp(r'\s+'))
      .where((p) => p.isNotEmpty)
      .toList();
  if (parts.isEmpty) return fallback;
  if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
  return (parts[0][0] + parts[1][0]).toUpperCase();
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
