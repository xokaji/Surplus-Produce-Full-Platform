// ignore_for_file: use_build_context_synchronously

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../../../core/ui/app_back_button.dart';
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

  String? _selectedDistrict;
  DateTime? _memberSince;
  bool _loading = true;
  bool _isSaving = false;
  bool _uploadingPhoto = false;
  bool _isEditing = false;
  bool _wasIncompleteOnLoad = false;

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

      final isComplete =
          _nameController.text.trim().isNotEmpty &&
          _phoneController.text.trim().isNotEmpty &&
          _addressLine1Controller.text.trim().isNotEmpty &&
          _cityController.text.trim().isNotEmpty &&
          _postalCodeController.text.trim().isNotEmpty;

      _wasIncompleteOnLoad = !isComplete;
      _isEditing = !isComplete;
    } catch (e) {
      var message = 'Failed to load buyer profile.';
      if (e is DioException) {
        final status = e.response?.statusCode;

        if (status == 401) {
          context.go('/login');
          return;
        }

        if (status == 404) {
          try {
            final me = await _userRepository.getCurrentUser();
            _nameController.text = _value(me, const [
              'name',
              'displayName',
              'fullName',
            ]);
            _emailController.text = _value(me, const ['email']);
          } catch (_) {}
          if (mounted) {
            setState(() {
              _wasIncompleteOnLoad = true;
              _isEditing = true;
              _loading = false;
            });
          }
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
        const SnackBar(content: Text('Buyer profile updated successfully.')),
      );
      if (_wasIncompleteOnLoad) {
        context.go('/dashboard/buyer');
      } else {
        setState(() => _isEditing = false);
      }
    } catch (e) {
      if (!mounted) return;
      final msg = ApiErrorFormatter.format(
        e,
        fallback: 'Profile update failed.',
      );
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(msg)));
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  Future<ImageSource?> _pickImageSource() async {
    if (kIsWeb) {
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
      final msg = ApiErrorFormatter.format(
        e,
        fallback: 'Profile image upload failed.',
      );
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

    final resolvedPhotoUrl = BackendImageUploadService.resolveMediaUrl(
      _photoUrlController.text.trim(),
    );
    final isProfileReady =
        _addressLine1Controller.text.trim().isNotEmpty &&
        _cityController.text.trim().isNotEmpty &&
        _postalCodeController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/buyer'),
        ),
        title: const Text(
          'Buyer Profile',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: _isEditing
                ? TextButton.icon(
                    onPressed: _isSaving
                        ? null
                        : () {
                            setState(() => _isEditing = false);
                            _loadProfile();
                          },
                    icon: const Icon(Icons.close, size: 18),
                    label: const Text('Cancel'),
                  )
                : FilledButton.tonalIcon(
                    onPressed: () => setState(() => _isEditing = true),
                    icon: const Icon(Icons.edit_outlined, size: 17),
                    label: const Text('Edit Profile'),
                  ),
          ),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          onRefresh: _loadProfile,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 1. Botanical Mint Hero Card
                Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFEAF6EE), Color(0xFFDDF4E6)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: const Color(0xFFB7E4C7),
                      width: 1.2,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Color(0x141F7A4D),
                        blurRadius: 16,
                        offset: Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          Stack(
                            children: [
                              CircleAvatar(
                                radius: 34,
                                backgroundColor: Colors.white,
                                backgroundImage: resolvedPhotoUrl.isEmpty
                                    ? null
                                    : NetworkImage(resolvedPhotoUrl),
                                child: resolvedPhotoUrl.isEmpty
                                    ? Text(
                                        _initials(
                                          _nameController.text,
                                          fallback: 'B',
                                        ),
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w800,
                                          fontSize: 20,
                                          color: Color(0xFF1F7A4D),
                                        ),
                                      )
                                    : null,
                              ),
                              Positioned(
                                right: 0,
                                bottom: 0,
                                child: InkWell(
                                  onTap: (_uploadingPhoto || _isSaving)
                                      ? null
                                      : _pickAndUploadProfilePhoto,
                                  child: Container(
                                    padding: const EdgeInsets.all(5),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFF1F7A4D),
                                      shape: BoxShape.circle,
                                      border: Border.all(
                                        color: Colors.white,
                                        width: 2,
                                      ),
                                    ),
                                    child: const Icon(
                                      Icons.camera_alt_outlined,
                                      size: 13,
                                      color: Colors.white,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _nameController.text.trim().isEmpty
                                      ? 'Buyer Account'
                                      : _nameController.text.trim(),
                                  style: const TextStyle(
                                    fontSize: 20,
                                    fontWeight: FontWeight.w800,
                                    color: Color(0xFF0F172A),
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    _BadgePill(
                                      icon: isProfileReady
                                          ? Icons.verified_rounded
                                          : Icons.pending_outlined,
                                      label: isProfileReady
                                          ? 'Verified Buyer Profile'
                                          : 'Address Setup Needed',
                                      color: isProfileReady
                                          ? const Color(0xFF16A34A)
                                          : const Color(0xFFD97706),
                                    ),
                                    if (_selectedDistrict != null &&
                                        _selectedDistrict!.isNotEmpty)
                                      _BadgePill(
                                        icon: Icons.location_on_outlined,
                                        label: _selectedDistrict!,
                                        color: const Color(0xFF0284C7),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Text(
                                  _memberSince == null
                                      ? 'Surplify Community Member'
                                      : 'Member since ${_memberSince!.year}',
                                  style: const TextStyle(
                                    fontSize: 12,
                                    color: Color(0xFF475569),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      if (_isEditing) ...[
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
                                  ? 'Uploading Photo...'
                                  : 'Change Profile Photo',
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),

                const SizedBox(height: 14),

                // 2. KPI Summary Row
                Row(
                  children: [
                    Expanded(
                      child: _MiniStatCard(
                        icon: Icons.location_city_outlined,
                        iconColor: const Color(0xFF1F7A4D),
                        label: 'District',
                        value: (_selectedDistrict ?? '').isEmpty
                            ? 'Not Set'
                            : _selectedDistrict!,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MiniStatCard(
                        icon: Icons.markunread_mailbox_outlined,
                        iconColor: const Color(0xFF0284C7),
                        label: 'Postal Code',
                        value: _postalCodeController.text.trim().isEmpty
                            ? '-'
                            : _postalCodeController.text.trim(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _MiniStatCard(
                        icon: Icons.check_circle_outline,
                        iconColor: const Color(0xFF16A34A),
                        label: 'Checkout',
                        value: isProfileReady ? 'Ready' : 'Incomplete',
                      ),
                    ),
                  ],
                ),

                const SizedBox(height: 14),

                // 3. View Mode vs Edit Mode
                if (!_isEditing) ...[
                  _SectionCard(
                    title: 'Contact & Identity Information',
                    icon: Icons.person_outline_rounded,
                    trailing: TextButton.icon(
                      onPressed: () => setState(() => _isEditing = true),
                      icon: const Icon(Icons.edit_outlined, size: 15),
                      label: const Text('Edit'),
                    ),
                    child: Column(
                      children: [
                        _DetailRow(
                          icon: Icons.badge_outlined,
                          label: 'Full Name',
                          value: _nameController.text.trim().isEmpty
                              ? '-'
                              : _nameController.text.trim(),
                        ),
                        _DetailRow(
                          icon: Icons.mail_outline_rounded,
                          label: 'Email Address',
                          value: _emailController.text.trim().isEmpty
                              ? '-'
                              : _emailController.text.trim(),
                        ),
                        _DetailRow(
                          icon: Icons.phone_outlined,
                          label: 'Phone Number',
                          value: _phoneController.text.trim().isEmpty
                              ? '-'
                              : _phoneController.text.trim(),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  _SectionCard(
                    title: 'Default Delivery Address',
                    icon: Icons.home_outlined,
                    child: Column(
                      children: [
                        _DetailRow(
                          icon: Icons.place_outlined,
                          label: 'Street Address',
                          value: _addressLine1Controller.text.trim().isEmpty
                              ? 'Not provided'
                              : _addressLine1Controller.text.trim(),
                        ),
                        _DetailRow(
                          icon: Icons.map_outlined,
                          label: 'District & Postal',
                          value: [
                            if ((_selectedDistrict ?? '').isNotEmpty)
                              _selectedDistrict!,
                            if (_postalCodeController.text.trim().isNotEmpty)
                              _postalCodeController.text.trim(),
                            'Sri Lanka',
                          ].join(', '),
                        ),
                      ],
                    ),
                  ),
                ] else ...[
                  Form(
                    key: _formKey,
                    autovalidateMode: AutovalidateMode.onUserInteraction,
                    child: _SectionCard(
                      title: 'Edit Personal & Delivery Details',
                      icon: Icons.edit_note_rounded,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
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
                              labelText: 'Email (Locked to Account)',
                              prefixIcon: const Icon(Icons.mail_outline),
                              suffixIcon: const Icon(
                                Icons.lock_outline,
                                size: 16,
                              ),
                              border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          _field(
                            _phoneController,
                            'Phone Number (+94 or 07XXXXXXXX)',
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
                            'Street Address',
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
                              prefixIcon:
                                  const Icon(Icons.location_city_outlined),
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
                          Row(
                            children: [
                              Expanded(
                                child: _field(
                                  _postalCodeController,
                                  'Postal Code',
                                  Icons.markunread_mailbox_outlined,
                                  validator: (value) {
                                    final text = (value ?? '').trim();
                                    if (!RegExp(r'^\d{5}$').hasMatch(text)) {
                                      return 'Enter 5-digit code';
                                    }
                                    return null;
                                  },
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: TextFormField(
                                  initialValue: 'Sri Lanka',
                                  readOnly: true,
                                  decoration: InputDecoration(
                                    labelText: 'Country',
                                    prefixIcon:
                                        const Icon(Icons.public_outlined),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          Row(
                            children: [
                              if (!_wasIncompleteOnLoad) ...[
                                Expanded(
                                  child: OutlinedButton(
                                    onPressed: _isSaving
                                        ? null
                                        : () {
                                            setState(() => _isEditing = false);
                                            _loadProfile();
                                          },
                                    child: const Text('Discard'),
                                  ),
                                ),
                                const SizedBox(width: 10),
                              ],
                              Expanded(
                                flex: 2,
                                child: ElevatedButton.icon(
                                  onPressed: (_isSaving || _uploadingPhoto)
                                      ? null
                                      : _saveProfile,
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: const Color(0xFF1F7A4D),
                                    foregroundColor: Colors.white,
                                    minimumSize: const Size.fromHeight(48),
                                  ),
                                  icon: _isSaving
                                      ? const SizedBox(
                                          width: 18,
                                          height: 18,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            color: Colors.white,
                                          ),
                                        )
                                      : const Icon(
                                          Icons.check_circle_outline,
                                          size: 18,
                                        ),
                                  label: Text(
                                    _isSaving
                                        ? 'Saving...'
                                        : 'Save Profile Changes',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],

                const SizedBox(height: 24),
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

  String _initials(String name, {String fallback = 'U'}) {
    final cleaned = name.trim();
    if (cleaned.isEmpty) return fallback;
    final parts = cleaned
        .split(RegExp(r'\s+'))
        .where((p) => p.isNotEmpty)
        .toList();
    if (parts.isEmpty) return fallback;
    if (parts.length == 1) return parts.first.substring(0, 1).toUpperCase();
    return '${parts.first.substring(0, 1)}${parts.last.substring(0, 1)}'
        .toUpperCase();
  }
}

class _BadgePill extends StatelessWidget {
  const _BadgePill({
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
        color: Colors.white.withValues(alpha: 0.9),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11,
              fontWeight: FontWeight.w800,
            ),
          ),
        ],
      ),
    );
  }
}

class _MiniStatCard extends StatelessWidget {
  const _MiniStatCard({
    required this.icon,
    required this.iconColor,
    required this.label,
    required this.value,
  });

  final IconData icon;
  final Color iconColor;
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 15, color: iconColor),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: 11.5,
                    color: Color(0xFF64748B),
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              fontWeight: FontWeight.w800,
              color: Color(0xFF0F172A),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({
    required this.title,
    required this.icon,
    required this.child,
    this.trailing,
  });

  final String title;
  final IconData icon;
  final Widget child;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE2E8F0)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x080F172A),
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
              Icon(icon, size: 18, color: const Color(0xFF1F7A4D)),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  title,
                  style: const TextStyle(
                    fontSize: 14.5,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
              ?trailing,
            ],
          ),
          const SizedBox(height: 12),
          child,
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
      padding: const EdgeInsets.only(bottom: 10),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: const Color(0xFF64748B)),
          const SizedBox(width: 8),
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                color: Color(0xFF64748B),
                fontWeight: FontWeight.w600,
                fontSize: 13,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Color(0xFF0F172A),
                fontWeight: FontWeight.w700,
                fontSize: 13,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
