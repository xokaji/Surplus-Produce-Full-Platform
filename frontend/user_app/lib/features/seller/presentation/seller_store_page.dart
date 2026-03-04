// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../../../core/services/token_service.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../../auth/presentation/widgets/auth_layout.dart';
import '../data/seller_repository.dart';
import '../../user/data/user_repository.dart';

enum SellerBusinessType {
  homeFarmer(0, 'Home Farmer'),
  homeBaker(1, 'Home Baker'),
  dairySupplier(2, 'Dairy Supplier'),
  groceryReseller(3, 'Grocery Reseller');

  const SellerBusinessType(this.value, this.label);

  final int value;
  final String label;
}

class SellerStorePageOneData {
  const SellerStorePageOneData({
    required this.storeName,
    required this.storeDescription,
    this.storeLogoUrl,
    this.storeBannerImageUrl,
    required this.businessType,
    required this.phoneNumber,
  });

  final String storeName;
  final String storeDescription;
  final String? storeLogoUrl;
  final String? storeBannerImageUrl;
  final SellerBusinessType businessType;
  final String phoneNumber;
}

class SellerStorePage extends StatefulWidget {
  const SellerStorePage({super.key});

  @override
  State<SellerStorePage> createState() => _SellerStorePageState();
}

class _SellerStorePageState extends State<SellerStorePage> {
  final _formKey = GlobalKey<FormState>();
  final _storeNameController = TextEditingController();
  final _storeDescriptionController = TextEditingController();
  final _phoneNumberController = TextEditingController();
  final _imagePicker = ImagePicker();
  final _imageUploadService = BackendImageUploadService();
  final _userRepository = UserRepository();
  final _sellerRepository = SellerRepository();
  String? _storeLogoUrl;
  String? _storeBannerImageUrl;
  bool _uploadingStoreLogo = false;
  bool _uploadingStoreBanner = false;
  SellerBusinessType? _selectedBusinessType;
  bool _checkingExistingStore = true;

  @override
  void initState() {
    super.initState();
    _guardExistingSellerStore();
  }

  Future<void> _guardExistingSellerStore() async {
    try {
      final user = await _userRepository.getCurrentUser();
      final userKey =
          UserRepository.extractUserStorageKey(user) ??
          FirebaseAuth.instance.currentUser?.uid;
      final hasSellerStoreFromApi = UserRepository.extractHasSellerStore(user);
      final localHasSellerStore = await TokenService.getHasSellerStoreCreated(
        userKey: userKey,
      );
      final hasSellerStore = hasSellerStoreFromApi || localHasSellerStore;

      if (hasSellerStoreFromApi && !localHasSellerStore) {
        await TokenService.saveHasSellerStoreCreated(true, userKey: userKey);
      }

      if (!mounted) return;
      if (hasSellerStore) {
        try {
          final store = await _sellerRepository.getMyStore();
          final isApproved = SellerRepository.extractIsApproved(store);
          if (!mounted) return;
          context.go(
            isApproved ? '/dashboard/seller' : '/seller/pending-approval',
          );
        } catch (e) {
          if (!mounted) return;
          if (e is DioException && e.response?.statusCode == 404) {
            // No store exists; keep form accessible.
          } else {
            // If we can't verify approval status, default to pending screen.
            context.go('/seller/pending-approval');
          }
        }
        return;
      }
    } catch (_) {
      // Keep form accessible if seller status check fails.
    } finally {
      if (mounted) {
        setState(() => _checkingExistingStore = false);
      }
    }
  }

  void _goBackOrDashboard() {
    if (Navigator.of(context).canPop()) {
      context.pop();
      return;
    }
    context.go('/dashboard/buyer');
  }

  String? _required(String? value, String field) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter $field';
    }
    return null;
  }

  String? _phone(String? value) {
    final baseError = _required(value, 'phone number');
    if (baseError != null) return baseError;
    final cleaned = value!.replaceAll(RegExp(r'[\s-]'), '');
    final pattern = RegExp(r'^\+?\d{7,15}$');
    if (!pattern.hasMatch(cleaned)) {
      return 'Enter a valid phone number';
    }
    return null;
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      validator: validator ?? (value) => _required(value, label.toLowerCase()),
    );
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

  Future<void> _pickAndUploadStoreImage({required bool logo}) async {
    final source = await _askImageSource();
    if (source == null) return;

    final picked = await _imagePicker.pickImage(
      source: source,
      imageQuality: 85,
      maxWidth: 1800,
    );
    if (picked == null) return;

    setState(() {
      if (logo) {
        _uploadingStoreLogo = true;
      } else {
        _uploadingStoreBanner = true;
      }
    });

    try {
      final url = await _imageUploadService.uploadImage(
        file: picked,
        purpose: logo
            ? BackendUploadPurpose.sellerLogo
            : BackendUploadPurpose.sellerBanner,
      );

      if (!mounted) return;
      setState(() {
        if (logo) {
          _storeLogoUrl = url;
        } else {
          _storeBannerImageUrl = url;
        }
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Image upload failed: $e')));
    } finally {
      if (mounted) {
        setState(() {
          if (logo) {
            _uploadingStoreLogo = false;
          } else {
            _uploadingStoreBanner = false;
          }
        });
      }
    }
  }

  void _goNext() {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    if (_selectedBusinessType == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a business type')),
      );
      return;
    }

    final stepOneData = SellerStorePageOneData(
      storeName: _storeNameController.text.trim(),
      storeDescription: _storeDescriptionController.text.trim(),
      storeLogoUrl: _storeLogoUrl,
      storeBannerImageUrl: _storeBannerImageUrl,
      businessType: _selectedBusinessType!,
      phoneNumber: _phoneNumberController.text.trim(),
    );

    context.push('/seller/create-store/details', extra: stepOneData);
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _storeDescriptionController.dispose();
    _phoneNumberController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_checkingExistingStore) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final theme = Theme.of(context);
    return AuthLayout(
      icon: Icons.storefront_outlined,
      title: 'Create Seller Store',
      subtitle: 'Step 1 of 2: Store details',
      child: AuthSurfaceCard(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton.filledTonal(
                  onPressed: _goBackOrDashboard,
                  icon: const Icon(Icons.arrow_back_outlined),
                  tooltip: 'Back',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Store Information',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Add your storefront profile details before location and compliance.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _buildField(
                controller: _storeNameController,
                label: 'Store Name',
                icon: Icons.store_mall_directory_outlined,
              ),
              const SizedBox(height: AppSpacing.md),
              _buildField(
                controller: _storeDescriptionController,
                label: 'Store Description',
                icon: Icons.description_outlined,
                maxLines: 3,
              ),
              const SizedBox(height: AppSpacing.md),
              _buildImageUploadTile(
                label: 'Store Logo',
                imageUrl: _storeLogoUrl,
                loading: _uploadingStoreLogo,
                onTap: () => _pickAndUploadStoreImage(logo: true),
                onRemove: _storeLogoUrl == null
                    ? null
                    : () => setState(() => _storeLogoUrl = null),
              ),
              const SizedBox(height: AppSpacing.md),
              _buildImageUploadTile(
                label: 'Store Banner',
                imageUrl: _storeBannerImageUrl,
                loading: _uploadingStoreBanner,
                onTap: () => _pickAndUploadStoreImage(logo: false),
                onRemove: _storeBannerImageUrl == null
                    ? null
                    : () => setState(() => _storeBannerImageUrl = null),
              ),
              const SizedBox(height: AppSpacing.md),
              DropdownButtonFormField<SellerBusinessType>(
                initialValue: _selectedBusinessType,
                decoration: const InputDecoration(
                  labelText: 'Business Type',
                  prefixIcon: Icon(Icons.business_center_outlined),
                ),
                items: SellerBusinessType.values
                    .map(
                      (type) => DropdownMenuItem<SellerBusinessType>(
                        value: type,
                        child: Text(type.label),
                      ),
                    )
                    .toList(),
                validator: (value) =>
                    value == null ? 'Select business type' : null,
                onChanged: (value) {
                  setState(() => _selectedBusinessType = value);
                },
              ),
              const SizedBox(height: AppSpacing.md),
              _buildField(
                controller: _phoneNumberController,
                label: 'Phone Number',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
                validator: _phone,
              ),
              const SizedBox(height: AppSpacing.lg),
              PremiumPrimaryButton(
                label: 'Next',
                leading: const Icon(Icons.arrow_forward_outlined, size: 18),
                onPressed: _goNext,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildImageUploadTile({
    required String label,
    required String? imageUrl,
    required bool loading,
    required VoidCallback onTap,
    required VoidCallback? onRemove,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.w600,
              ),
        ),
        const SizedBox(height: AppSpacing.xs),
        InkWell(
          onTap: loading ? null : onTap,
          borderRadius: BorderRadius.circular(12),
          child: Ink(
            height: 124,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: const Color(0xFFCBD5E1)),
              color: const Color(0xFFF8FAFC),
            ),
            child: loading
                ? const Center(child: CircularProgressIndicator())
                : imageUrl == null
                    ? const Center(
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_a_photo_outlined),
                            SizedBox(height: 6),
                            Text('Tap to upload'),
                          ],
                        ),
                      )
                    : Stack(
                        fit: StackFit.expand,
                        children: [
                          ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: Image.network(imageUrl, fit: BoxFit.cover),
                          ),
                          if (onRemove != null)
                            Positioned(
                              right: 8,
                              top: 8,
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

class SellerStoreDetailsPage extends StatefulWidget {
  const SellerStoreDetailsPage({super.key, required this.stepOneData});

  final SellerStorePageOneData stepOneData;

  @override
  State<SellerStoreDetailsPage> createState() => _SellerStoreDetailsPageState();
}

class _SellerStoreDetailsPageState extends State<SellerStoreDetailsPage> {
  final _formKey = GlobalKey<FormState>();
  final _streetAddressController = TextEditingController();
  final _cityController = TextEditingController();
  final _districtController = TextEditingController();
  final _countryController = TextEditingController();
  final _googleMapsPinController = TextEditingController();
  final _nicNumberController = TextEditingController();
  final _businessRegistrationController = TextEditingController();
  final _sellerRepository = SellerRepository();
  final _userRepository = UserRepository();

  late final MapController _storeMapController;

  bool _foodSafetyAgreementAccepted = false;
  bool _creating = false;

  LatLng? _pickedStoreLocation;

  @override
  void initState() {
    super.initState();
    _storeMapController = MapController();
  }

  bool get _requiresNic =>
      widget.stepOneData.businessType == SellerBusinessType.homeFarmer ||
      widget.stepOneData.businessType == SellerBusinessType.homeBaker;

  bool get _requiresBusinessRegistration =>
      widget.stepOneData.businessType == SellerBusinessType.dairySupplier ||
      widget.stepOneData.businessType == SellerBusinessType.groceryReseller;

  String? _required(String? value, String field) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter $field';
    }
    return null;
  }

  LatLng? _tryParseLatLng(String? text) {
    if (text == null) return null;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;

    final match = RegExp(r'(-?\d{1,2}(?:\.\d+)?)[,\s]+(-?\d{1,3}(?:\.\d+)?)')
        .firstMatch(trimmed);
    if (match == null) return null;

    final lat = double.tryParse(match.group(1) ?? '');
    final lng = double.tryParse(match.group(2) ?? '');
    if (lat == null || lng == null) return null;
    if (lat < -90 || lat > 90 || lng < -180 || lng > 180) return null;
    return LatLng(lat, lng);
  }

  String _formatLatLng(LatLng point) {
    final lat = point.latitude.toStringAsFixed(6);
    final lng = point.longitude.toStringAsFixed(6);
    return '$lat,$lng';
  }

  String? _optionalStoreLocation(String? value) {
    if (value == null || value.trim().isEmpty) return null;
    final parsed = _tryParseLatLng(value);
    if (parsed == null) {
      return "Enter coordinates like '6.927100,79.861200' or pick on map";
    }
    return null;
  }

  void _setPickedLocation(LatLng point) {
    setState(() => _pickedStoreLocation = point);
    _googleMapsPinController.text = _formatLatLng(point);

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _storeMapController.move(point, 15.5);
    });
  }

  Future<void> _useDeviceLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Location services are off. Turn on GPS and try again.'),
          ),
        );
        return;
      }

      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }

      if (permission == LocationPermission.denied) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission denied.')),
        );
        return;
      }

      if (permission == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Location permission permanently denied. Enable it in app settings.',
            ),
          ),
        );
        return;
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
        ),
      );

      _setPickedLocation(LatLng(position.latitude, position.longitude));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to get location: $e')));
    }
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    TextInputType? keyboardType,
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      validator: validator ?? (value) => _required(value, label.toLowerCase()),
    );
  }

  Future<void> _createStore() async {
    final isValid = _formKey.currentState?.validate() ?? false;
    if (!isValid) return;

    if (!_foodSafetyAgreementAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('You must accept food safety agreement to continue'),
        ),
      );
      return;
    }

    setState(() => _creating = true);

    try {
      await _sellerRepository.createStore(
        storeName: widget.stepOneData.storeName,
        storeDescription: widget.stepOneData.storeDescription,
        storeLogoUrl: widget.stepOneData.storeLogoUrl,
        storeBannerImageUrl: widget.stepOneData.storeBannerImageUrl,
        phoneNumber: widget.stepOneData.phoneNumber,
        streetAddress: _streetAddressController.text.trim(),
        city: _cityController.text.trim(),
        district: _districtController.text.trim(),
        country: _countryController.text.trim(),
        googleMapsPin: _googleMapsPinController.text.trim().isEmpty
            ? null
            : _googleMapsPinController.text.trim(),
        businessType: widget.stepOneData.businessType.value,
        nicNumber: _nicNumberController.text.trim().isEmpty
            ? null
            : _nicNumberController.text.trim(),
        businessRegistration: _businessRegistrationController.text.trim().isEmpty
            ? null
            : _businessRegistrationController.text.trim(),
        foodSafetyAgreementAccepted: _foodSafetyAgreementAccepted,
      );

      if (!mounted) return;
      try {
        final user = await _userRepository.getCurrentUser();
        final userKey =
            UserRepository.extractUserStorageKey(user) ??
            FirebaseAuth.instance.currentUser?.uid;
        await TokenService.saveHasSellerStoreCreated(true, userKey: userKey);
      } catch (_) {
        await TokenService.saveHasSellerStoreCreated(true);
      }
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Store submitted. Please wait until approved by admin panel.',
          ),
        ),
      );
      context.go('/seller/pending-approval');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Create store failed: $e')));
    } finally {
      if (mounted) {
        setState(() => _creating = false);
      }
    }
  }

  void _goBackOrDashboard() {
    if (Navigator.of(context).canPop()) {
      context.pop();
      return;
    }
    context.go('/dashboard/buyer');
  }

  @override
  void dispose() {
    _streetAddressController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _countryController.dispose();
    _googleMapsPinController.dispose();
    _nicNumberController.dispose();
    _businessRegistrationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fallbackCenter = _tryParseLatLng(_googleMapsPinController.text) ??
        _pickedStoreLocation ??
        const LatLng(6.9271, 79.8612);

    final markers = <Marker>[];
    final selectedFromText = _tryParseLatLng(_googleMapsPinController.text);
    final selected = selectedFromText ?? _pickedStoreLocation;
    if (selected != null) {
      markers.add(
        Marker(
          point: selected,
          width: 46,
          height: 46,
          child: const Icon(
            Icons.location_on,
            color: Color(0xFF1F7A4D),
            size: 30,
          ),
        ),
      );
    }

    return AuthLayout(
      icon: Icons.assignment_turned_in_outlined,
      title: 'Create Seller Store',
      subtitle: 'Step 2 of 2: Address and compliance',
      child: AuthSurfaceCard(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: IconButton.filledTonal(
                  onPressed: _creating ? null : _goBackOrDashboard,
                  icon: const Icon(Icons.arrow_back_outlined),
                  tooltip: 'Back',
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Business Address & Documents',
                style: theme.textTheme.headlineSmall?.copyWith(
                  fontWeight: FontWeight.w700,
                  color: const Color(0xFF0F172A),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              Text(
                'Provide location and verification details to finish onboarding.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: const Color(0xFF64748B),
                ),
              ),
              const SizedBox(height: AppSpacing.lg),
              _buildField(
                controller: _streetAddressController,
                label: 'Street Address',
                icon: Icons.home_work_outlined,
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: _buildField(
                      controller: _cityController,
                      label: 'City',
                      icon: Icons.location_city_outlined,
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: _buildField(
                      controller: _districtController,
                      label: 'District',
                      icon: Icons.map_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.md),
              _buildField(
                controller: _countryController,
                label: 'Country',
                icon: Icons.public_outlined,
              ),
              const SizedBox(height: AppSpacing.md),
              _buildField(
                controller: _googleMapsPinController,
                label: 'Google Maps Pin',
                icon: Icons.pin_drop_outlined,
                keyboardType: TextInputType.text,
                validator: _optionalStoreLocation,
              ),
              const SizedBox(height: AppSpacing.sm),
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Pick location on map (long-press) or use GPS to auto-fill coordinates.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: const Color(0xFF64748B),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  IconButton.filledTonal(
                    onPressed: _useDeviceLocation,
                    icon: const Icon(Icons.my_location),
                    tooltip: 'Use my location',
                    style: IconButton.styleFrom(
                      backgroundColor: const Color(0xFFDCE7DF),
                      foregroundColor: const Color(0xFF0F172A),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.sm),
              ClipRRect(
                borderRadius: BorderRadius.circular(16),
                child: SizedBox(
                  height: 190,
                  child: FlutterMap(
                                mapController: _storeMapController,
                    options: MapOptions(
                      initialCenter: fallbackCenter,
                      initialZoom: 12.5,
                      onLongPress: (tapPosition, point) {
                        _setPickedLocation(point);
                      },
                    ),
                    children: [
                      TileLayer(
                        urlTemplate:
                            'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'com.suru.user_app',
                      ),
                      MarkerLayer(markers: markers),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: AppSpacing.xs),
              if (selected != null)
                Text(
                  'Selected: ${_formatLatLng(selected)}',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF0F172A),
                  ),
                )
              else
                Text(
                  'No location selected yet.',
                  style: theme.textTheme.bodySmall?.copyWith(
                    color: const Color(0xFF64748B),
                  ),
                ),
              const SizedBox(height: AppSpacing.md),
              _buildField(
                controller: _nicNumberController,
                label: 'NIC Number',
                icon: Icons.badge_outlined,
                validator: _requiresNic
                    ? (value) => _required(value, 'NIC number')
                    : null,
              ),
              const SizedBox(height: AppSpacing.md),
              _buildField(
                controller: _businessRegistrationController,
                label: 'Business Registration',
                icon: Icons.approval_outlined,
                validator: _requiresBusinessRegistration
                    ? (value) => _required(value, 'business registration')
                    : null,
              ),
              const SizedBox(height: AppSpacing.sm),
              CheckboxListTile(
                value: _foodSafetyAgreementAccepted,
                onChanged: (checked) {
                  setState(() => _foodSafetyAgreementAccepted = checked == true);
                },
                contentPadding: EdgeInsets.zero,
                controlAffinity: ListTileControlAffinity.leading,
                title: const Text('I accept the food safety agreement'),
              ),
              const SizedBox(height: AppSpacing.md),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: _creating ? null : () => context.pop(),
                      icon: const Icon(Icons.arrow_back_outlined),
                      label: const Text('Back'),
                    ),
                  ),
                  const SizedBox(width: AppSpacing.md),
                  Expanded(
                    child: PremiumPrimaryButton(
                      label: 'Save',
                      isLoading: _creating,
                      leading: const Icon(Icons.save_outlined, size: 18),
                      onPressed: _createStore,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
