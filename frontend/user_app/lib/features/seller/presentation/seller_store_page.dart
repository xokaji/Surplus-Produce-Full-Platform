// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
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
          content: Text('Store created with pending status. Wait for admin approval.'),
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

 @override
Widget build(BuildContext context) {
  return Scaffold(
    body: SafeArea(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 28),
        child: Center(
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [

                  /// 🌿 Branding Header
                  Center(
                    child: Column(
                      children: [
                        Container(
                          height: 90,
                          width: 90,
                          decoration: BoxDecoration(
                            color: const Color(0xFF1B5E20),
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: const Icon(
                            Icons.storefront_outlined,
                            color: Colors.white,
                            size: 50,
                          ),
                        ),
                        const SizedBox(height: 16),
                        const Text(
                          'Create Your Store',
                          style: TextStyle(
                            fontSize: 22,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Start selling surplus sustainably',
                          style: TextStyle(
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 50),

                  /// 🏪 Section Title
                  const Text(
                    'Store Information',
                    style: TextStyle(
                      fontSize: 26,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Provide your business details to continue',
                    style: TextStyle(color: Colors.grey.shade600),
                  ),

                  const SizedBox(height: 32),

                  /// 🏷 Store Name
                  TextFormField(
                    controller: _storeNameController,
                    decoration: InputDecoration(
                      labelText: 'Store Name',
                      prefixIcon: const Icon(Icons.store_mall_directory_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 18),
                    ),
                    validator: (value) =>
                        value == null || value.isEmpty
                            ? 'Enter store name'
                            : null,
                  ),

                  const SizedBox(height: 20),

                  /// 📝 Store Description
                  TextFormField(
                    controller: _storeDescriptionController,
                    maxLines: 3,
                    decoration: InputDecoration(
                      labelText: 'Store Description',
                      prefixIcon: const Icon(Icons.description_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 18),
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Enter store description'
                            : null,
                  ),

                  const SizedBox(height: 20),

                  /// 📞 Business Phone
                  TextFormField(
                    controller: _businessPhoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Business Phone',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 18),
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Enter business phone'
                            : null,
                  ),

                  const SizedBox(height: 20),

                  /// 📍 Business Address
                  TextFormField(
                    controller: _businessAddressController,
                    decoration: InputDecoration(
                      labelText: 'Business Address',
                      prefixIcon: const Icon(Icons.home_work_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 18),
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Enter business address'
                            : null,
                  ),

                  const SizedBox(height: 20),

                  /// 🏙 City
                  TextFormField(
                    controller: _cityController,
                    decoration: InputDecoration(
                      labelText: 'City',
                      prefixIcon: const Icon(Icons.location_city_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 18),
                    ),
                    validator: (value) =>
                        value == null || value.trim().isEmpty
                            ? 'Enter city'
                            : null,
                  ),

                  const SizedBox(height: 20),

                  /// 🌍 Country
                  TextFormField(
                    controller: _countryController,
                    decoration: InputDecoration(
                      labelText: 'Country',
                      prefixIcon: const Icon(Icons.public_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      contentPadding:
                          const EdgeInsets.symmetric(vertical: 18),
                    ),
                    validator: (value) =>
                        value == null || value.isEmpty
                            ? 'Enter country'
                            : null,
                  ),

                  const SizedBox(height: 30),

                  /// 🚀 Create Store Button
                  SizedBox(
                    width: double.infinity,
                    height: 55,
                    child: ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1B5E20),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                        elevation: 4,
                      ),
                      onPressed: _creating ? null : _createStore,
                      child: _creating
                          ? const CircularProgressIndicator(
                              color: Colors.white,
                            )
                          : const Text(
                              'Create Store',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),

                  const SizedBox(height: 20),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
}
