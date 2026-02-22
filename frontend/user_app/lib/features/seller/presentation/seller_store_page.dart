// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../../auth/presentation/widgets/auth_layout.dart';
import '../data/seller_repository.dart';

class SellerStorePage extends StatefulWidget {
  const SellerStorePage({super.key});

  @override
  State<SellerStorePage> createState() => _SellerStorePageState();
}

class _SellerStorePageState extends State<SellerStorePage> {
  final _formKey = GlobalKey<FormState>();
  final _storeNameController = TextEditingController();
  final _storeDescriptionController = TextEditingController();
  final _businessPhoneController = TextEditingController();
  final _businessAddressController = TextEditingController();
  final _cityController = TextEditingController();
  final _countryController = TextEditingController();
  final _sellerRepository = SellerRepository();

  bool _creating = false;

  Future<void> _createStore() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _creating = true);

    try {
      await _sellerRepository.createStore(
        storeName: _storeNameController.text.trim(),
        storeDescription: _storeDescriptionController.text.trim(),
        businessPhone: _businessPhoneController.text.trim(),
        businessAddress: _businessAddressController.text.trim(),
        city: _cityController.text.trim(),
        country: _countryController.text.trim(),
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Store created with pending status. Wait for admin approval.',
          ),
        ),
      );
      context.go('/dashboard/buyer');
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
    _storeNameController.dispose();
    _storeDescriptionController.dispose();
    _businessPhoneController.dispose();
    _businessAddressController.dispose();
    _cityController.dispose();
    _countryController.dispose();
    super.dispose();
  }

  String? _required(String? value, String field) {
    if (value == null || value.trim().isEmpty) {
      return 'Enter $field';
    }
    return null;
  }

  Widget _buildField({
    required TextEditingController controller,
    required String label,
    required IconData icon,
    int maxLines = 1,
    TextInputType? keyboardType,
  }) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      decoration: InputDecoration(labelText: label, prefixIcon: Icon(icon)),
      validator: (value) => _required(value, label.toLowerCase()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return AuthLayout(
      icon: Icons.storefront_outlined,
      title: 'Create Seller Store',
      subtitle: 'Set up your storefront with clear business details.',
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
                'This helps buyers trust your listings and improves discovery.',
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
                controller: _businessPhoneController,
                label: 'Business Phone',
                icon: Icons.phone_outlined,
                keyboardType: TextInputType.phone,
              ),
              const SizedBox(height: AppSpacing.md),
              _buildField(
                controller: _businessAddressController,
                label: 'Business Address',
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
                      controller: _countryController,
                      label: 'Country',
                      icon: Icons.public_outlined,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpacing.lg),
              PremiumPrimaryButton(
                label: 'Create Store',
                isLoading: _creating,
                onPressed: _createStore,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
