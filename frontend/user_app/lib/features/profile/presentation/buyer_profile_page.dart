// ignore_for_file: use_build_context_synchronously

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:dio/dio.dart';
import 'package:image_picker/image_picker.dart';
import '../../../core/ui/app_back_button.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../../user/data/user_repository.dart';

class BuyerProfilePage extends StatefulWidget {
  const BuyerProfilePage({super.key});

  @override
  State<BuyerProfilePage> createState() => _BuyerProfilePageState();
}

class _BuyerProfilePageState extends State<BuyerProfilePage> {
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

  static final RegExp _slPhoneRegex = RegExp(r'^(?:\+94|0)\d{9}$');

  final _userRepository = UserRepository();
  final _imagePicker = ImagePicker();
  final _imageUploadService = BackendImageUploadService();

  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _phoneController = TextEditingController();
  final _addressLine1Controller = TextEditingController();
  final _cityController = TextEditingController();
  final _postalCodeController = TextEditingController();
  final _photoUrlController = TextEditingController();

  // Track selected district separately to avoid DropdownButtonFormField value mismatch
  String? _selectedDistrict;

  DateTime? _memberSince;
  bool _loading = true;
  bool _isSaving = false;
  bool _uploadingPhoto = false;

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

      final currentCity = _value(profile, const ['city']);
      if (_districts.contains(currentCity)) {
        _selectedDistrict = currentCity;
        _cityController.text = currentCity;
      } else {
        _selectedDistrict = null;
        _cityController.text = '';
      }

      _photoUrlController.text = _value(profile, const [
        'photoUrl',
        'profileImageUrl',
        'avatarUrl',
      ]);
      _postalCodeController.text = _value(profile, const ['postalCode']);
      final createdAt = _value(profile, const ['createdAt']);
      _memberSince = DateTime.tryParse(createdAt);
    } catch (e) {
      var message = 'Failed to load buyer profile.';
      if (e is DioException) {
        final status = e.response?.statusCode;

        if (status == 401) {
          context.go('/login');
          return;
        }

        if (status == 404) {
          // New user – show empty form
          try {
            final me = await _userRepository.getCurrentUser();
            _nameController.text = _value(me, const [
              'name',
              'displayName',
              'fullName',
            ]);
            _emailController.text = _value(me, const ['email']);
          } catch (_) {}
          if (mounted) setState(() => _loading = false);
          return;
        }

        if (status == 403) {
          try {
            final me = await _userRepository.getCurrentUser();
            if (me['requiresRegistration'] == true) {
              context.go('/register');
              return;
            }
          } catch (_) {}
        }

        final data = e.response?.data;
        if (data is Map && data['message'] != null) {
          message = data['message'].toString();
        } else if (status != null) {
          message = 'Failed to load buyer profile ($status).';
        }
      }
      if (mounted) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(message)));
      }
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
        country: 'Sri Lanka',
        postalCode: _postalCodeController.text.trim(),
        profileImageUrl: _photoUrlController.text.trim().isEmpty
            ? null
            : _photoUrlController.text.trim(),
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

  /// On Web, camera is not available – only gallery.
  /// On mobile, show both options.
  Future<ImageSource?> _pickImageSource() async {
    if (kIsWeb) {
      // On web, skip the sheet and go straight to gallery
      return ImageSource.gallery;
    }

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

  Future<void> _pickAndUploadProfilePhoto() async {
    if (_uploadingPhoto || _isSaving) return;
    final source = await _pickImageSource();
    if (source == null) return;

    XFile? picked;
    try {
      picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1800,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Could not pick image: $e')));
      return;
    }

    if (picked == null) return;

    setState(() => _uploadingPhoto = true);
    try {
      final url = await _imageUploadService.uploadImage(
        file: picked,
        purpose: BackendUploadPurpose.buyerProfile,
      );
      if (!mounted) return;
      setState(() => _photoUrlController.text = url);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Profile image uploaded successfully.')),
      );
    } catch (e) {
      if (!mounted) return;
      String msg = 'Profile image upload failed.';
      if (e is DioException) {
        if (e.response != null) {
          final data = e.response!.data;
          if (data is Map && data['message'] != null) {
            msg = data['message'].toString();
          } else {
            msg = 'Upload failed (${e.response!.statusCode}).';
          }
        } else {
          // Network-level error (e.g. CORS on web / no connection)
          msg =
              'Upload failed: could not reach the server. '
              'Make sure the backend is running and accessible.';
        }
      }
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _uploadingPhoto = false);
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _phoneController.dispose();
    _addressLine1Controller.dispose();
    _cityController.dispose();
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
      backgroundColor: const Color(0xFFF4F7F5),
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/buyer'),
        ),
        title: const Text('Buyer Detailed Profile'),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
          child: Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _surfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          CircleAvatar(
                            radius: 34,
                            backgroundColor: const Color(0xFFDDEEE2),
                            backgroundImage:
                                _photoUrlController.text.trim().isEmpty
                                ? null
                                : NetworkImage(_photoUrlController.text.trim()),
                            child: _photoUrlController.text.trim().isEmpty
                                ? Text(
                                    _initials(
                                      _nameController.text,
                                      fallback: 'B',
                                    ),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF1F7A4D),
                                    ),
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
                                    fontSize: 19,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  _memberSince == null
                                      ? 'Member since -'
                                      : 'Member since ${_memberSince!.year}',
                                  style: const TextStyle(
                                    color: Color(0xFF64748B),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: FilledButton.tonalIcon(
                          onPressed: (_uploadingPhoto || _isSaving)
                              ? null
                              : _pickAndUploadProfilePhoto,
                          icon: _uploadingPhoto
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.add_a_photo_outlined),
                          label: Text(
                            _uploadingPhoto
                                ? 'Uploading...'
                                : 'Upload Profile Photo',
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _surfaceCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'Personal Information',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _field(
                        _nameController,
                        'Full Name',
                        Icons.person_outline,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _emailController,
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Email',
                          prefixIcon: const Icon(Icons.mail_outline),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _field(
                        _phoneController,
                        'Phone',
                        Icons.phone_outlined,
                        validator: (value) {
                          final text = (value ?? '').trim();
                          if (text.isEmpty) return 'Phone is required';
                          if (!_slPhoneRegex.hasMatch(text)) {
                            return 'Use Sri Lanka format: 0XXXXXXXXX or +94XXXXXXXXX';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      _field(
                        _addressLine1Controller,
                        'Address Line 1',
                        Icons.home_outlined,
                        validator: (value) {
                          final text = (value ?? '').trim();
                          if (text.isEmpty) return 'Address is required';
                          if (text.length < 5) return 'Address is too short';
                          return null;
                        },
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        initialValue: _selectedDistrict,
                        decoration: InputDecoration(
                          labelText: 'District',
                          prefixIcon: const Icon(Icons.location_city_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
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
                          setState(() {
                            _selectedDistrict = value;
                            _cityController.text = value ?? '';
                          });
                        },
                        validator: (value) =>
                            (value == null || value.trim().isEmpty)
                            ? 'Select a district'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        initialValue: 'Sri Lanka',
                        readOnly: true,
                        decoration: InputDecoration(
                          labelText: 'Country',
                          prefixIcon: const Icon(Icons.public_outlined),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      _field(
                        _postalCodeController,
                        'Postal Code',
                        Icons.markunread_mailbox_outlined,
                        validator: (value) {
                          final text = (value ?? '').trim();
                          if (!RegExp(r'^\d{5}$').hasMatch(text)) {
                            return 'Enter a valid 5-digit postal code';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _surfaceCard(
                  child: Column(
                    children: [
                      SizedBox(
                        width: double.infinity,
                        height: 50,
                        child: ElevatedButton(
                          onPressed: (_isSaving || _uploadingPhoto)
                              ? null
                              : _saveProfile,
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
                              : const Text('Update Profile'),
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () => context.push('/support/report'),
                          icon: const Icon(Icons.support_agent_outlined),
                          label: const Text('Report to Support Team'),
                        ),
                      ),
                    ],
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
    String? Function(String?)? validator,
  }) {
    return TextFormField(
      controller: controller,
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      ),
      validator:
          validator ??
          (value) {
            if (!required) return null;
            if (value == null || value.trim().isEmpty) {
              return '$label is required';
            }
            if (label == 'Full Name') {
              final text = value.trim();
              if (text.length < 2) return 'Name is too short';
              if (text.length > 60) return 'Name is too long';
            }
            return null;
          },
    );
  }

  Widget _surfaceCard({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x140F172A),
            blurRadius: 14,
            offset: Offset(0, 6),
          ),
        ],
      ),
      child: child,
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
