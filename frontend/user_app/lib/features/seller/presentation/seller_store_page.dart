// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import '../../../core/config/map_tile_config.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../../../core/services/token_service.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../../auth/presentation/widgets/auth_layout.dart';
import '../data/seller_repository.dart';
import '../../user/data/user_repository.dart';

enum SellerBusinessType {
  homeFarmer(0, 'Home Farmer'),
  groceryReseller(1, 'Grocery Reseller');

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
  static final RegExp _slPhoneRegex = RegExp(r'^(?:\+94|0)\d{9}$');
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

  Widget _stepPill({
    required int step,
    required String label,
    required bool active,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFDCE7DF) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? const Color(0xFF94A3B8) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? const Color(0xFF1F7A4D)
                    : const Color(0xFFCBD5E1),
                shape: BoxShape.circle,
              ),
              child: Text(
                '$step',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: active
                      ? const Color(0xFF0F172A)
                      : const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    String? subtitle,
    required List<Widget> children,
  }) {
    return PremiumSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: const Color(0xFF64748B)),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }

  String? _required(String? value, String field) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter $field';
    }
    return null;
  }

  String? _phone(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Enter phone number';
    if (!_slPhoneRegex.hasMatch(text)) {
      return 'Use Sri Lankan format +94 XX XXXX XXX';
    }
    return null;
  }

  String? _storeNameValidator(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Enter store name';
    if (text.length < 3) return 'Store name must be at least 3 characters';
    if (text.length > 60) return 'Store name must be 60 characters or less';
    return null;
  }

  String? _storeDescriptionValidator(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Enter store description';
    if (text.length < 10) return 'Description must be at least 10 characters';
    if (text.length > 300) return 'Description must be 300 characters or less';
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
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Select a business type')));
      return;
    }

    if (_storeLogoUrl == null || _storeBannerImageUrl == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Upload both store logo and banner to continue'),
        ),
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
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final theme = Theme.of(context);
    return AuthLayout(
      icon: Icons.storefront_outlined,
      title: 'Create Seller Store',
      subtitle: 'Step 1 of 2: Store details',
      child: AuthSurfaceCard(
        child: Theme(
          data: theme.copyWith(
            inputDecorationTheme: theme.inputDecorationTheme.copyWith(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              labelStyle: const TextStyle(fontSize: 13),
              floatingLabelStyle: const TextStyle(fontSize: 13),
              hintStyle: const TextStyle(fontSize: 12),
            ),
          ),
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
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    _stepPill(step: 1, label: 'Store Info', active: true),
                    const SizedBox(width: AppSpacing.sm),
                    _stepPill(step: 2, label: 'Address', active: false),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _sectionCard(
                  title: 'Basic Details',
                  subtitle: 'Start with the identity of your store.',
                  children: [
                    _buildField(
                      controller: _storeNameController,
                      label: 'Store Name',
                      icon: Icons.store_mall_directory_outlined,
                      validator: _storeNameValidator,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _buildField(
                      controller: _storeDescriptionController,
                      label: 'Store Description',
                      icon: Icons.description_outlined,
                      maxLines: 3,
                      validator: _storeDescriptionValidator,
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _sectionCard(
                  title: 'Branding',
                  subtitle: 'Upload clean and clear images for better trust.',
                  children: [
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
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _sectionCard(
                  title: 'Business Setup',
                  subtitle: 'Choose your store model and contact.',
                  children: [
                    Text(
                      'Business Type',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: SellerBusinessType.values.map((type) {
                        final selected = _selectedBusinessType == type;
                        return ChoiceChip(
                          label: Text(type.label),
                          selected: selected,
                          onSelected: (_) =>
                              setState(() => _selectedBusinessType = type),
                        );
                      }).toList(),
                    ),
                    if (_selectedBusinessType == null) ...[
                      const SizedBox(height: 6),
                      Text(
                        'Select business type to continue.',
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: const Color(0xFFDC2626),
                        ),
                      ),
                    ],
                    const SizedBox(height: AppSpacing.md),
                    _buildField(
                      controller: _phoneNumberController,
                      label: 'Phone Number',
                      icon: Icons.phone_outlined,
                      keyboardType: TextInputType.phone,
                      validator: _phone,
                    ),
                  ],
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
          style: Theme.of(
            context,
          ).textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w600),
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
  static final RegExp _slNicRegex = RegExp(r'^(\d{9}[VvXx]|\d{12})$');
  static const List<String> _districts = [
    'Ampara',
    'Anuradhapura',
    'Badulla',
    'Batticaloa',
    'Colombo',
    'Galle',
    'Gampaha',
    'Hambantota',
    'Jaffna',
    'Kalutara',
    'Kandy',
    'Kegalle',
    'Kilinochchi',
    'Kurunegala',
    'Mannar',
    'Matale',
    'Matara',
    'Monaragala',
    'Mullaitivu',
    'Nuwara Eliya',
    'Polonnaruwa',
    'Puttalam',
    'Ratnapura',
    'Trincomalee',
    'Vavuniya',
  ];

  final _formKey = GlobalKey<FormState>();
  final _streetAddressController = TextEditingController();
  final _cityController = TextEditingController();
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
    _countryController.text = 'Sri Lanka';
    _storeMapController = MapController();
  }

  bool get _requiresNic =>
      widget.stepOneData.businessType == SellerBusinessType.homeFarmer;

  String? _required(String? value, String field) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter $field';
    }
    return null;
  }

  String? _streetValidator(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Enter street address';
    if (text.length < 5) return 'Street address is too short';
    if (text.length > 120) return 'Street address is too long';
    return null;
  }

  String? _cityValidator(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return 'Select district';
    if (!_districts.contains(text)) return 'Select a valid district';
    return null;
  }

  String? _requiredStoreLocation(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) {
      return 'Pick store location from map or use GPS';
    }
    return _optionalStoreLocation(text);
  }

  String? _nicValidator(String? value) {
    final text = (value ?? '').trim();
    if (_requiresNic && text.isEmpty) return 'Enter NIC number';
    if (text.isEmpty) return null;
    if (!_slNicRegex.hasMatch(text)) {
      return 'Enter a valid NIC number';
    }
    return null;
  }

  String? _businessRegValidator(String? value) {
    final text = (value ?? '').trim();
    if (text.isEmpty) return null;
    if (text.length < 5) return 'Business registration is too short';
    if (text.length > 40) return 'Business registration is too long';
    return null;
  }

  LatLng? _tryParseLatLng(String? text) {
    if (text == null) return null;
    final trimmed = text.trim();
    if (trimmed.isEmpty) return null;

    final match = RegExp(
      r'(-?\d{1,2}(?:\.\d+)?)[,\s]+(-?\d{1,3}(?:\.\d+)?)',
    ).firstMatch(trimmed);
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
            content: Text(
              'Location services are off. Turn on GPS and try again.',
            ),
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
        district: _cityController.text.trim(),
        country: 'Sri Lanka',
        googleMapsPin: _googleMapsPinController.text.trim().isEmpty
            ? null
            : _googleMapsPinController.text.trim(),
        businessType: widget.stepOneData.businessType.value,
        nicNumber: _nicNumberController.text.trim().isEmpty
            ? null
            : _nicNumberController.text.trim(),
        businessRegistration:
            _businessRegistrationController.text.trim().isEmpty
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

  Widget _stepPill({
    required int step,
    required String label,
    required bool active,
  }) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 10),
        decoration: BoxDecoration(
          color: active ? const Color(0xFFDCE7DF) : const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: active ? const Color(0xFF94A3B8) : const Color(0xFFE2E8F0),
          ),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              width: 22,
              height: 22,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: active
                    ? const Color(0xFF1F7A4D)
                    : const Color(0xFFCBD5E1),
                shape: BoxShape.circle,
              ),
              child: Text(
                '$step',
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Text(
                label,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  color: active
                      ? const Color(0xFF0F172A)
                      : const Color(0xFF64748B),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _sectionCard({
    required String title,
    String? subtitle,
    required List<Widget> children,
  }) {
    return PremiumSurfaceCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: Theme.of(context).textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w800,
              color: const Color(0xFF0F172A),
            ),
          ),
          if (subtitle != null) ...[
            const SizedBox(height: AppSpacing.xs),
            Text(
              subtitle,
              style: Theme.of(
                context,
              ).textTheme.bodySmall?.copyWith(color: const Color(0xFF64748B)),
            ),
          ],
          const SizedBox(height: AppSpacing.md),
          ...children,
        ],
      ),
    );
  }

  @override
  void dispose() {
    _streetAddressController.dispose();
    _cityController.dispose();
    _countryController.dispose();
    _googleMapsPinController.dispose();
    _nicNumberController.dispose();
    _businessRegistrationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final fallbackCenter =
        _tryParseLatLng(_googleMapsPinController.text) ??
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
        child: Theme(
          data: theme.copyWith(
            inputDecorationTheme: theme.inputDecorationTheme.copyWith(
              isDense: true,
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              labelStyle: const TextStyle(fontSize: 13),
              floatingLabelStyle: const TextStyle(fontSize: 13),
              hintStyle: const TextStyle(fontSize: 12),
            ),
          ),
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
                const SizedBox(height: AppSpacing.md),
                Row(
                  children: [
                    _stepPill(step: 1, label: 'Store Info', active: false),
                    const SizedBox(width: AppSpacing.sm),
                    _stepPill(step: 2, label: 'Address', active: true),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _sectionCard(
                  title: 'Address Details',
                  subtitle:
                      'This helps buyers and delivery drivers find your store.',
                  children: [
                    _buildField(
                      controller: _streetAddressController,
                      label: 'Street Address',
                      icon: Icons.home_work_outlined,
                      validator: _streetValidator,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    DropdownButtonFormField<String>(
                      initialValue:
                          _districts.contains(_cityController.text.trim())
                          ? _cityController.text.trim()
                          : null,
                      decoration: const InputDecoration(
                        labelText: 'District',
                        prefixIcon: Icon(Icons.location_city_outlined),
                      ),
                      items: _districts
                          .map(
                            (d) => DropdownMenuItem<String>(
                              value: d,
                              child: Text(d),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        _cityController.text = (value ?? '').trim();
                      },
                      validator: _cityValidator,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    TextFormField(
                      initialValue: 'Sri Lanka',
                      readOnly: true,
                      decoration: const InputDecoration(
                        labelText: 'Country',
                        prefixIcon: Icon(Icons.public_outlined),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _sectionCard(
                  title: 'Store Location Pin',
                  subtitle:
                      'Long-press on map or use GPS to auto-fill coordinates.',
                  children: [
                    _buildField(
                      controller: _googleMapsPinController,
                      label: 'Google Maps Pin',
                      icon: Icons.pin_drop_outlined,
                      keyboardType: TextInputType.text,
                      validator: _requiredStoreLocation,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Coordinates format: 6.927100,79.861200',
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: const Color(0xFF64748B),
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        FilledButton.tonalIcon(
                          onPressed: _useDeviceLocation,
                          icon: const Icon(Icons.my_location),
                          label: const Text('Use GPS'),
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
                              urlTemplate: MapTileConfig.primaryTileUrl,
                              fallbackUrl: MapTileConfig.fallbackTileUrl,
                              userAgentPackageName:
                                  MapTileConfig.userAgentPackageName,
                              maxNativeZoom: MapTileConfig.maxNativeZoom,
                            ),
                            MarkerLayer(markers: markers),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: AppSpacing.xs),
                    Text(
                      selected != null
                          ? 'Selected: ${_formatLatLng(selected)}'
                          : 'No location selected yet.',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: selected != null
                            ? const Color(0xFF0F172A)
                            : const Color(0xFF64748B),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpacing.md),
                _sectionCard(
                  title: 'Compliance',
                  subtitle: _requiresNic
                      ? 'NIC is required for Home Farmer.'
                      : 'Provide compliance details if applicable.',
                  children: [
                    _buildField(
                      controller: _nicNumberController,
                      label: _requiresNic ? 'NIC Number *' : 'NIC Number',
                      icon: Icons.badge_outlined,
                      validator: _nicValidator,
                    ),
                    const SizedBox(height: AppSpacing.md),
                    _buildField(
                      controller: _businessRegistrationController,
                      label: 'Business Registration (Optional)',
                      icon: Icons.approval_outlined,
                      validator: _businessRegValidator,
                    ),
                    const SizedBox(height: AppSpacing.sm),
                    Container(
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8FAFC),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: const Color(0xFFE2E8F0)),
                      ),
                      child: CheckboxListTile(
                        value: _foodSafetyAgreementAccepted,
                        onChanged: (checked) {
                          setState(
                            () =>
                                _foodSafetyAgreementAccepted = checked == true,
                          );
                        },
                        contentPadding: const EdgeInsets.symmetric(
                          horizontal: 10,
                        ),
                        controlAffinity: ListTileControlAffinity.leading,
                        title: const Text('I accept the food safety agreement'),
                      ),
                    ),
                  ],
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
      ),
    );
  }
}
