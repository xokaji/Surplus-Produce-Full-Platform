// ignore_for_file: use_build_context_synchronously

import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../user/data/user_repository.dart';

class BuyerProfilePage extends StatefulWidget {
  const BuyerProfilePage({super.key});

  @override
  State<BuyerProfilePage> createState() => _BuyerProfilePageState();
}

class _BuyerProfilePageState extends State<BuyerProfilePage> {
  final _userRepository = UserRepository();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressLine1Controller = TextEditingController();
  final _cityController = TextEditingController();
  final _districtController = TextEditingController();
  final _countryController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _photoUrlController = TextEditingController();

  DateTime? _memberSince;
  bool _loading = true;
  bool _isSaving = false;

  final _formKey = GlobalKey<FormState>();

  @override
  void initState() {
    super.initState();
    _loadProfile();
  }

  Future<void> _loadProfile() async {
    setState(() => _loading = true);
    try {
      final profile = await _userRepository.getProfile();
      _nameController.text = _value(profile, const ['name', 'fullName']);
      _emailController.text = _value(profile, const ['email']);
      _phoneController.text = _value(profile, const ['phone', 'phoneNumber']);
      _addressLine1Controller.text = _value(profile, const [
        'addressLine1',
        'address',
      ]);
      _cityController.text = _value(profile, const ['city']);
      _districtController.text = _value(profile, const ['district']);
      _countryController.text = _value(profile, const ['country']);
      _postalCodeController.text = _value(profile, const ['postalCode']);
      _photoUrlController.text = _value(profile, const [
        'photoUrl',
        'profileImageUrl',
        'avatarUrl',
      ]);
      final createdAt = _value(profile, const ['createdAt']);
      _memberSince = DateTime.tryParse(createdAt);
    } catch (_) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Failed to load buyer profile.')),
      );
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  String _value(Map<String, dynamic> map, List<String> keys) {
    for (final key in keys) {
      final exact = map[key];
      if (exact != null && exact.toString().trim().isNotEmpty) {
        return exact.toString().trim();
      }
      final found = map.keys.firstWhere(
        (k) => k.toLowerCase() == key.toLowerCase(),
        orElse: () => '',
      );
      if (found.isNotEmpty) {
        final v = map[found];
        if (v != null && v.toString().trim().isNotEmpty) {
          return v.toString().trim();
        }
      }
    }
    return '';
  }

  Future<void> _saveProfile() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);
    try {
      await _userRepository.updateProfile(
        name: _nameController.text.trim(),
        email: _emailController.text.trim(),
        phone: _phoneController.text.trim(),
        addressLine1: _addressLine1Controller.text.trim(),
        city: _cityController.text.trim(),
        country: _countryController.text.trim(),
        postalCode: _postalCodeController.text.trim(),
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile updated successfully.')),
      );
      context.go('/dashboard/buyer');
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Profile update failed: $e')));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressLine1Controller.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _countryController.dispose();
    _postalCodeController.dispose();
    _photoUrlController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: SafeArea(child: Center(child: CircularProgressIndicator())),
      );
    }

    return Scaffold(
      appBar: AppBar(title: const Text('Buyer Detailed Profile')),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    CircleAvatar(
                      radius: 30,
                      backgroundColor: const Color(0xFFDDEEE2),
                      backgroundImage: _photoUrlController.text.trim().isEmpty
                          ? null
                          : NetworkImage(_photoUrlController.text.trim()),
                      child: _photoUrlController.text.trim().isEmpty
                          ? const Icon(
                              Icons.person_outline,
                              color: Color(0xFF1F7A4D),
                            )
                          : null,
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            _nameController.text.trim().isEmpty
                                ? 'Buyer'
                                : _nameController.text.trim(),
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                          Text(
                            _memberSince == null
                                ? 'Member since -'
                                : 'Member since ${_memberSince!.year}',
                            style: TextStyle(color: Colors.grey.shade700),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _field(_nameController, 'Full Name', Icons.person_outline),
                const SizedBox(height: 12),
                _field(_emailController, 'Email', Icons.email_outlined),
                const SizedBox(height: 12),
                _field(_phoneController, 'Phone', Icons.phone_outlined),
                const SizedBox(height: 12),
                _field(
                  _photoUrlController,
                  'Profile Photo URL',
                  Icons.link_outlined,
                  required: false,
                ),
                const SizedBox(height: 12),
                _field(
                  _addressLine1Controller,
                  'Address Line 1',
                  Icons.home_outlined,
                ),
                const SizedBox(height: 12),
                _field(_cityController, 'City', Icons.location_city_outlined),
                const SizedBox(height: 12),
                _field(
                  _districtController,
                  'District',
                  Icons.map_outlined,
                  required: false,
                ),
                const SizedBox(height: 12),
                _field(_countryController, 'Country', Icons.public_outlined),
                const SizedBox(height: 12),
                _field(
                  _postalCodeController,
                  'Postal Code',
                  Icons.local_post_office_outlined,
                ),
                const SizedBox(height: 20),
                SizedBox(
                  width: double.infinity,
                  height: 52,
                  child: ElevatedButton(
                    onPressed: _isSaving ? null : _saveProfile,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF1F7A4D),
                      foregroundColor: Colors.white,
                    ),
                    child: _isSaving
                        ? const SizedBox(
                            width: 20,
                            height: 20,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text('Save / Update Profile'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    bool required = true,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator: (value) {
        if (!required) return null;
        if (value == null || value.trim().isEmpty) {
          return 'Required';
        }
        return null;
      },
    );
  }
}
