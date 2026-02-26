// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';
import 'package:go_router/go_router.dart';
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
  final _storeLogoUrlController = TextEditingController();
  final _storeBannerImageUrlController = TextEditingController();
  final _phoneNumberController = TextEditingController();
  final _userRepository = UserRepository();
  final _sellerRepository = SellerRepository();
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

  String? _required(String? value, String field) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter $field';
    }
    return null;
  }

  String? _optionalUrl(String? value, String field) {
    if (value == null || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !uri.hasAbsolutePath || uri.scheme.isEmpty) {
      return 'Enter a valid $field URL';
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
      storeLogoUrl: _storeLogoUrlController.text.trim().isEmpty
          ? null
          : _storeLogoUrlController.text.trim(),
      storeBannerImageUrl: _storeBannerImageUrlController.text.trim().isEmpty
          ? null
          : _storeBannerImageUrlController.text.trim(),
      businessType: _selectedBusinessType!,
      phoneNumber: _phoneNumberController.text.trim(),
    );

    context.push('/seller/create-store/details', extra: stepOneData);
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _storeDescriptionController.dispose();
    _storeLogoUrlController.dispose();
    _storeBannerImageUrlController.dispose();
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
              _buildField(
                controller: _storeLogoUrlController,
                label: 'Store Logo URL',
                icon: Icons.image_outlined,
                keyboardType: TextInputType.url,
                validator: (value) => _optionalUrl(value, 'store logo'),
              ),
              const SizedBox(height: AppSpacing.md),
              _buildField(
                controller: _storeBannerImageUrlController,
                label: 'Store Banner Image URL',
                icon: Icons.photo_outlined,
                keyboardType: TextInputType.url,
                validator: (value) => _optionalUrl(value, 'banner image'),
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

  bool _foodSafetyAgreementAccepted = false;
  bool _creating = false;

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

  String? _optionalUrl(String? value, String field) {
    if (value == null || value.trim().isEmpty) return null;
    final uri = Uri.tryParse(value.trim());
    if (uri == null || !uri.hasAbsolutePath || uri.scheme.isEmpty) {
      return 'Enter a valid $field URL';
    }
    return null;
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
                keyboardType: TextInputType.url,
                validator: (value) => _optionalUrl(value, 'Google Maps pin'),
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
