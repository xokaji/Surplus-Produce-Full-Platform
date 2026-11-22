// ignore_for_file: use_build_context_synchronously

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../../../core/ui/app_back_button.dart';
import '../../seller/data/seller_repository.dart';
import '../../seller/src/data/seller_dashboard_repository.dart';
import '../../seller/src/domain/seller_models.dart';

class SellerProfilePage extends StatefulWidget {
  const SellerProfilePage({super.key});

  @override
  State<SellerProfilePage> createState() => _SellerProfilePageState();
}

class _SellerProfilePageState extends State<SellerProfilePage> {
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

  final _sellerRepository = SellerRepository();
  final _sellerDashboardRepository = SellerDashboardRepository();
  final _imagePicker = ImagePicker();
  final _imageUploadService = BackendImageUploadService();
  final _formKey = GlobalKey<FormState>();

  final _storeNameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _phoneController = TextEditingController();
  final _streetController = TextEditingController();
  final _regNoController = TextEditingController();
  final _nicController = TextEditingController();
  final _gpsPinController = TextEditingController();

  String? _selectedDistrict;
  int _businessType = 0; // 0 = HomeFarmer, 1 = GroceryReseller
  String? _logoUrl;
  String? _bannerUrl;

  bool _loading = true;
  bool _isEditing = false;
  bool _isSaving = false;
  bool _uploadingLogo = false;
  bool _uploadingBanner = false;
  bool _capturingGps = false;
  String? _error;
  Map<String, dynamic> _store = const {};
  int _fallbackOrdersCount = 0;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _storeNameController.dispose();
    _descriptionController.dispose();
    _phoneController.dispose();
    _streetController.dispose();
    _regNoController.dispose();
    _nicController.dispose();
    _gpsPinController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final storeFuture = _sellerRepository.getMyStore();
      final ordersFuture = _sellerDashboardRepository
          .getMyStoreOrders()
          .catchError((_) => <SellerOrder>[]);
      final results = await Future.wait([storeFuture, ordersFuture]);
      final store = results[0] as Map<String, dynamic>;
      final orders = results[1] as List<SellerOrder>;

      if (!mounted) return;
      setState(() {
        _store = store;
        _fallbackOrdersCount = orders
            .where(
              (o) =>
                  o.status != SellerOrderStatus.rejected &&
                  o.status != SellerOrderStatus.cancelled,
            )
            .length;
        _syncControllersFromStore();
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _error = 'Failed to load seller profile.';
      });
    }
  }

  void _syncControllersFromStore() {
    _storeNameController.text = _value(const ['storeName']);
    _descriptionController.text =
        _value(const ['storeDescription', 'description']);
    _phoneController.text = _value(const ['phoneNumber', 'phone']);
    _streetController.text = _value(const ['streetAddress']);
    _regNoController.text = _value(const ['businessRegistration']);
    _nicController.text = _value(const ['nicNumber']);
    _gpsPinController.text = _value(const ['googleMapsPin']);

    final rawLogo = _value(const ['storeLogoUrl', 'logoUrl', 'imageUrl']);
    _logoUrl = rawLogo.isEmpty || rawLogo == '-' ? null : rawLogo;

    final rawBanner = _value(const ['storeBannerImageUrl', 'bannerUrl']);
    _bannerUrl = rawBanner.isEmpty || rawBanner == '-' ? null : rawBanner;

    final rawDistrict = _value(const ['district', 'city']);
    _selectedDistrict =
        _districts.contains(rawDistrict) ? rawDistrict : 'Kurunegala';

    final rawBType = _store['businessType'] ?? _store['BusinessType'];
    if (rawBType is num) {
      _businessType = rawBType.toInt() == 1 ? 1 : 0;
    } else {
      final bText = '${rawBType ?? ''}'.toLowerCase();
      _businessType = bText.contains('grocery') || bText.contains('1') ? 1 : 0;
    }
  }

  String _value(List<String> keys) {
    for (final key in keys) {
      final exact = _store[key];
      if (exact != null && exact.toString().trim().isNotEmpty) {
        return exact.toString().trim();
      }
      final found = _store.keys.firstWhere(
        (k) => k.toLowerCase() == key.toLowerCase(),
        orElse: () => '',
      );
      if (found.isNotEmpty) {
        final v = _store[found];
        if (v != null && v.toString().trim().isNotEmpty) {
          return v.toString().trim();
        }
      }
    }
    return '';
  }

  String _formatMemberDate(String rawDate) {
    if (rawDate.isEmpty) return '';
    final parsed = DateTime.tryParse(rawDate);
    if (parsed == null) return '';
    const months = [
      'Jan',
      'Feb',
      'Mar',
      'Apr',
      'May',
      'Jun',
      'Jul',
      'Aug',
      'Sep',
      'Oct',
      'Nov',
      'Dec',
    ];
    return 'Member since ${months[parsed.month - 1]} ${parsed.year}';
  }

  String _formatAddress() {
    final parts = [
      _value(const ['streetAddress']),
      _value(const ['city']),
      _value(const ['district']),
      _value(const ['country']),
    ].where((s) => s.isNotEmpty).toList();

    if (parts.isEmpty) return 'Address not provided';

    final seen = <String>{};
    final deduped = <String>[];
    for (final part in parts) {
      final tokens =
          part.split(',').map((t) => t.trim()).where((t) => t.isNotEmpty);
      for (final t in tokens) {
        if (!seen.contains(t.toLowerCase())) {
          seen.add(t.toLowerCase());
          deduped.add(t);
        }
      }
    }
    return deduped.join(', ');
  }

  String _businessTypeLabel() {
    final raw = _value(const ['businessType']);
    if (raw == '0' || raw.toLowerCase().contains('home')) {
      return 'Home Farmer';
    }
    if (raw == '1' || raw.toLowerCase().contains('grocery')) {
      return 'Grocery Reseller';
    }
    return raw.isEmpty ? 'Home Farmer' : raw;
  }

  Future<ImageSource?> _pickImageSource() async {
    if (kIsWeb) return ImageSource.gallery;
    return showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined),
              title: const Text('Choose from gallery'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.photo_camera_outlined),
              title: const Text('Take a photo'),
              onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _uploadStoreImage({required bool isLogo}) async {
    if (_uploadingLogo || _uploadingBanner || _isSaving) return;
    final source = await _pickImageSource();
    if (source == null) return;

    try {
      final picked = await _imagePicker.pickImage(
        source: source,
        imageQuality: 85,
        maxWidth: 1800,
      );
      if (picked == null || !mounted) return;

      setState(() {
        if (isLogo) {
          _uploadingLogo = true;
        } else {
          _uploadingBanner = true;
        }
      });

      final uploaded = await _imageUploadService.uploadImage(
        file: picked,
        purpose: isLogo
            ? BackendUploadPurpose.sellerLogo
            : BackendUploadPurpose.sellerBanner,
      );
      if (!mounted) return;
      setState(() {
        if (isLogo) {
          _logoUrl = uploaded;
        } else {
          _bannerUrl = uploaded;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isLogo
                ? 'Store logo uploaded.'
                : 'Store banner uploaded.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorFormatter.format(
              e,
              fallback: 'Could not upload store image.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _uploadingLogo = false;
          _uploadingBanner = false;
        });
      }
    }
  }

  Future<void> _captureCurrentGpsPin() async {
    if (_capturingGps) return;
    setState(() => _capturingGps = true);
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw Exception('Location permission denied.');
      }
      final pos = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      setState(() {
        _gpsPinController.text =
            '${pos.latitude.toStringAsFixed(5)},${pos.longitude.toStringAsFixed(5)}';
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Store GPS coordinates captured.')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not capture GPS location: $e')),
      );
    } finally {
      if (mounted) setState(() => _capturingGps = false);
    }
  }

  int _storedBusinessType() {
    final rawBType = _store['businessType'] ?? _store['BusinessType'];
    if (rawBType is num) {
      return rawBType.toInt() == 1 ? 1 : 0;
    }
    final bText = '${rawBType ?? ''}'.toLowerCase();
    return bText.contains('grocery') || bText.contains('1') ? 1 : 0;
  }

  List<String> _changedComplianceFields() {
    final changed = <String>[];
    final currentName = _value(const ['storeName']).trim();
    final nextName = _storeNameController.text.trim();
    if (currentName.toLowerCase() != nextName.toLowerCase()) {
      changed.add('Store Name');
    }

    if (_businessType != _storedBusinessType()) {
      changed.add('Business Type');
    }

    final currentReg = _value(const ['businessRegistration']).trim();
    final nextReg = _regNoController.text.trim();
    if (nextReg.isNotEmpty &&
        currentReg.toLowerCase() != nextReg.toLowerCase()) {
      changed.add('Business Registration No.');
    }
    return changed;
  }

  Future<bool> _confirmSellerReverification(List<String> changedFields) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Row(
          children: [
            Icon(Icons.verified_user_outlined, color: Color(0xFFD97706)),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Admin Re-Verification Required',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'You edited compliance-sensitive store details:',
              style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
            ),
            const SizedBox(height: 8),
            for (final field in changedFields)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Row(
                  children: [
                    const Icon(
                      Icons.circle,
                      size: 6,
                      color: Color(0xFFD97706),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        field,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: Color(0xFF0F172A),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 10),
            const Text(
              'Saving these changes will temporarily move your store to Pending Review until Admin re-approves the updated details.',
              style: TextStyle(
                fontSize: 12.5,
                color: Color(0xFF475569),
                height: 1.4,
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            style: FilledButton.styleFrom(
              backgroundColor: const Color(0xFFD97706),
            ),
            child: const Text('Submit for Review'),
          ),
        ],
      ),
    );
    return confirmed == true;
  }

  Future<void> _saveStoreChanges() async {
    if (!_formKey.currentState!.validate()) return;

    final wasApproved = SellerRepository.extractIsApproved(_store);
    final changedCompliance = _changedComplianceFields();
    if (wasApproved && changedCompliance.isNotEmpty) {
      final proceed = await _confirmSellerReverification(changedCompliance);
      if (!proceed || !mounted) return;
    }

    setState(() => _isSaving = true);
    try {
      final district = (_selectedDistrict ?? 'Kurunegala').trim();
      final updated = await _sellerRepository.updateMyStore(
        storeName: _storeNameController.text.trim(),
        storeLogoUrl: _logoUrl,
        storeDescription: _descriptionController.text.trim(),
        storeBannerImageUrl: _bannerUrl,
        phoneNumber: _phoneController.text.trim(),
        streetAddress: _streetController.text.trim(),
        city: district,
        district: district,
        country: 'Sri Lanka',
        googleMapsPin: _gpsPinController.text.trim().isEmpty
            ? null
            : _gpsPinController.text.trim(),
        businessType: _businessType,
        nicNumber: _nicController.text.trim().isEmpty
            ? null
            : _nicController.text.trim(),
        businessRegistration: _regNoController.text.trim().isEmpty
            ? null
            : _regNoController.text.trim(),
        foodSafetyAgreementAccepted: true,
      );
      if (!mounted) return;
      final triggeredReverification =
          updated['requiresReverification'] == true ||
          (wasApproved && !SellerRepository.extractIsApproved(updated));
      setState(() {
        _store = updated;
        _syncControllersFromStore();
        _isEditing = false;
      });
      if (triggeredReverification) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFFD97706),
            content: Text(
              'Compliance changes saved. Your store is now pending Admin re-verification.',
            ),
          ),
        );
        context.go('/seller/pending-approval');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Seller store profile updated.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorFormatter.format(
              e,
              fallback: 'Failed to update seller store profile.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSaving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final storeName = _value(const ['storeName']);
    final verified = SellerRepository.extractIsApproved(_store);
    final rawStatus = _value(const ['status']).toLowerCase();
    final isSuspended = rawStatus == 'suspended' || rawStatus == '3';

    final resolvedLogo = BackendImageUploadService.resolveMediaUrl(_logoUrl);
    final resolvedBanner =
        BackendImageUploadService.resolveMediaUrl(_bannerUrl);

    final createdAt = _value(const ['createdAt']);
    final phone = _value(const ['phoneNumber', 'phone']);
    final regNo = _value(const ['businessRegistration']);
    final nicNo = _value(const ['nicNumber']);
    final gpsPin = _value(const ['googleMapsPin']);
    final description = _value(const ['storeDescription', 'description']);
    final memberSince = _formatMemberDate(createdAt);

    final rawRating = _value(const ['averageRating', 'rating']);
    final parsedRating = double.tryParse(rawRating) ?? 0.0;
    final ratingVal =
        parsedRating > 0 ? parsedRating.toStringAsFixed(1) : '0.0';

    final rawReviews =
        _value(const ['reviewCount', 'totalReviews', 'reviews']);
    final parsedReviews = int.tryParse(rawReviews) ?? 0;
    final reviewVal = '$parsedReviews';

    final rawSales = _value(const ['totalSales', 'ordersCount', 'sales']);
    final parsedSales = int.tryParse(rawSales) ?? 0;
    final finalSales = parsedSales > 0 ? parsedSales : _fallbackOrdersCount;
    final salesVal = '$finalSales';

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        leading: AppBackButton(
          onFallback: () => context.go('/dashboard/seller'),
        ),
        title: const Text(
          'Seller Store Profile',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        elevation: 0,
        actions: [
          if (!_loading && !isSuspended)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _isEditing
                  ? TextButton.icon(
                      onPressed: _isSaving
                          ? null
                          : () {
                              setState(() {
                                _syncControllersFromStore();
                                _isEditing = false;
                              });
                            },
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Cancel'),
                    )
                  : FilledButton.tonalIcon(
                      onPressed: () => setState(() => _isEditing = true),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit Store'),
                    ),
            ),
        ],
      ),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : RefreshIndicator(
                onRefresh: _load,
                child: ListView(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  children: [
                    // 1. Botanical Mint Hero Card (with optional Store Banner)
                    Container(
                      clipBehavior: Clip.antiAlias,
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
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (resolvedBanner.isNotEmpty)
                            SizedBox(
                              height: 92,
                              width: double.infinity,
                              child: Image.network(
                                resolvedBanner,
                                fit: BoxFit.cover,
                                errorBuilder: (_, _, _) =>
                                    const SizedBox.shrink(),
                              ),
                            ),
                          Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.center,
                                  children: [
                                    Stack(
                                      children: [
                                        CircleAvatar(
                                          radius: 34,
                                          backgroundColor: Colors.white,
                                          backgroundImage:
                                              resolvedLogo.isNotEmpty
                                                  ? NetworkImage(resolvedLogo)
                                                  : null,
                                          child: resolvedLogo.isEmpty
                                              ? const Icon(
                                                  Icons.storefront_rounded,
                                                  size: 34,
                                                  color: Color(0xFF1F7A4D),
                                                )
                                              : null,
                                        ),
                                        if (!isSuspended)
                                          Positioned(
                                            right: 0,
                                            bottom: 0,
                                            child: InkWell(
                                              onTap: () {
                                                if (!_isEditing) {
                                                  setState(
                                                    () => _isEditing = true,
                                                  );
                                                }
                                                _uploadStoreImage(isLogo: true);
                                              },
                                              child: Container(
                                                padding:
                                                    const EdgeInsets.all(5),
                                                decoration: BoxDecoration(
                                                  color:
                                                      const Color(0xFF1F7A4D),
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
                                    const SizedBox(width: 16),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            storeName.isNotEmpty
                                                ? storeName
                                                : 'My Store',
                                            style: const TextStyle(
                                              color: Color(0xFF0F172A),
                                              fontWeight: FontWeight.w800,
                                              fontSize: 20,
                                            ),
                                          ),
                                          const SizedBox(height: 6),
                                          Wrap(
                                            spacing: 6,
                                            runSpacing: 6,
                                            children: [
                                              _ProfileBadge(
                                                icon: verified
                                                    ? Icons.verified_rounded
                                                    : Icons.schedule_rounded,
                                                label: verified
                                                    ? 'Verified Seller'
                                                    : 'Pending Verification',
                                                color: verified
                                                    ? const Color(0xFF16A34A)
                                                    : const Color(0xFFD97706),
                                              ),
                                              _ProfileBadge(
                                                icon: Icons.business_outlined,
                                                label: _businessTypeLabel(),
                                                color: const Color(0xFF0284C7),
                                              ),
                                            ],
                                          ),
                                          if (memberSince.isNotEmpty) ...[
                                            const SizedBox(height: 6),
                                            Text(
                                              memberSince,
                                              style: const TextStyle(
                                                color: Color(0xFF475569),
                                                fontSize: 12,
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                                if (_isEditing) ...[
                                  const SizedBox(height: 12),
                                  Row(
                                    children: [
                                      Expanded(
                                        child: FilledButton.tonalIcon(
                                          onPressed: (_uploadingLogo ||
                                                  _isSaving)
                                              ? null
                                              : () => _uploadStoreImage(
                                                    isLogo: true,
                                                  ),
                                          icon: _uploadingLogo
                                              ? const SizedBox(
                                                  width: 14,
                                                  height: 14,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.add_a_photo_outlined,
                                                  size: 16,
                                                ),
                                          label: Text(
                                            _uploadingLogo
                                                ? 'Uploading...'
                                                : 'Change Logo',
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Expanded(
                                        child: OutlinedButton.icon(
                                          onPressed: (_uploadingBanner ||
                                                  _isSaving)
                                              ? null
                                              : () => _uploadStoreImage(
                                                    isLogo: false,
                                                  ),
                                          icon: _uploadingBanner
                                              ? const SizedBox(
                                                  width: 14,
                                                  height: 14,
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(
                                                  Icons.panorama_outlined,
                                                  size: 16,
                                                ),
                                          label: Text(
                                            _uploadingBanner
                                                ? 'Uploading...'
                                                : 'Change Banner',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // 2. Quick Stats Row
                    Row(
                      children: [
                        Expanded(
                          child: _StatCard(
                            icon: Icons.star_rounded,
                            iconColor: const Color(0xFFF59E0B),
                            label: 'Rating',
                            value: ratingVal,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            icon: Icons.rate_review_outlined,
                            iconColor: const Color(0xFF0284C7),
                            label: 'Reviews',
                            value: reviewVal,
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: _StatCard(
                            icon: Icons.local_shipping_outlined,
                            iconColor: const Color(0xFF16A34A),
                            label: 'Sales',
                            value: salesVal,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // 3. View Mode vs Edit Mode
                    if (!_isEditing) ...[
                      _SectionCard(
                        title: 'Business & Governance Information',
                        icon: Icons.info_outline_rounded,
                        trailing: !isSuspended
                            ? TextButton.icon(
                                onPressed: () =>
                                    setState(() => _isEditing = true),
                                icon:
                                    const Icon(Icons.edit_outlined, size: 15),
                                label: const Text('Edit'),
                              )
                            : null,
                        child: Column(
                          children: [
                            _DetailRow(
                              icon: Icons.phone_outlined,
                              label: 'Phone Number',
                              value: phone.isNotEmpty ? phone : '-',
                            ),
                            _DetailRow(
                              icon: Icons.category_outlined,
                              label: 'Business Type',
                              value: _businessTypeLabel(),
                            ),
                            _DetailRow(
                              icon: Icons.badge_outlined,
                              label: 'Registration No.',
                              value: regNo.isNotEmpty ? regNo : 'Not provided',
                            ),
                            _DetailRow(
                              icon: Icons.verified_user_outlined,
                              label: 'Owner NIC',
                              value: nicNo.isNotEmpty
                                  ? '$nicNo (${verified ? 'KYC Verified' : 'On File'})'
                                  : 'Verified on file',
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 14),
                      _SectionCard(
                        title: 'Store Location & 5 km Geofence Pin',
                        icon: Icons.location_on_outlined,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _DetailRow(
                              icon: Icons.place_outlined,
                              label: 'Store Address',
                              value: _formatAddress(),
                            ),
                            _DetailRow(
                              icon: Icons.my_location_outlined,
                              label: 'GPS Coordinates',
                              value: gpsPin.isNotEmpty
                                  ? gpsPin
                                  : 'Default District Pin',
                            ),
                          ],
                        ),
                      ),
                      if (description.isNotEmpty && description != '-') ...[
                        const SizedBox(height: 14),
                        _SectionCard(
                          title: 'About Store',
                          icon: Icons.notes_rounded,
                          child: Text(
                            description,
                            style: const TextStyle(
                              fontSize: 13.5,
                              color: Color(0xFF334155),
                              height: 1.5,
                            ),
                          ),
                        ),
                      ],
                    ] else ...[
                      Form(
                        key: _formKey,
                        autovalidateMode: AutovalidateMode.onUserInteraction,
                        child: _SectionCard(
                          title: 'Edit Store & Location Details',
                          icon: Icons.edit_note_rounded,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              if (verified)
                                Container(
                                  padding: const EdgeInsets.all(10),
                                  margin: const EdgeInsets.only(bottom: 14),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFFFFBEB),
                                    borderRadius: BorderRadius.circular(10),
                                    border: Border.all(
                                      color: const Color(0xFFFDE68A),
                                    ),
                                  ),
                                  child: const Row(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Icon(
                                        Icons.verified_user_outlined,
                                        size: 17,
                                        color: Color(0xFFB45309),
                                      ),
                                      SizedBox(width: 8),
                                      Expanded(
                                        child: Text(
                                          'Logo, banner, description, phone, address, and GPS save instantly. Changing Store Name, Business Type, or Registration No. requires Admin re-verification.',
                                          style: TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: Color(0xFF92400E),
                                            height: 1.35,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              TextFormField(
                                controller: _storeNameController,
                                decoration: InputDecoration(
                                  labelText: 'Store Name',
                                  helperText: verified
                                      ? 'Changing this requires Admin re-verification'
                                      : null,
                                  helperStyle: const TextStyle(
                                    color: Color(0xFFB45309),
                                    fontWeight: FontWeight.w600,
                                  ),
                                  prefixIcon:
                                      const Icon(Icons.storefront_outlined),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                validator: (val) {
                                  final t = (val ?? '').trim();
                                  if (t.isEmpty) return 'Store name is required';
                                  if (t.length < 3) return 'Min 3 characters';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _descriptionController,
                                maxLines: 3,
                                decoration: InputDecoration(
                                  labelText: 'About Store Description',
                                  prefixIcon: const Icon(Icons.notes_rounded),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                validator: (val) {
                                  final t = (val ?? '').trim();
                                  if (t.isEmpty) {
                                    return 'Store description is required';
                                  }
                                  if (t.length < 10) {
                                    return 'Use at least 10 characters';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _phoneController,
                                keyboardType: TextInputType.phone,
                                decoration: InputDecoration(
                                  labelText: 'Store Contact Phone',
                                  prefixIcon: const Icon(Icons.phone_outlined),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                validator: (val) {
                                  final t = (val ?? '').trim();
                                  if (t.isEmpty) return 'Phone is required';
                                  if (!_slPhoneRegex.hasMatch(t)) {
                                    return 'Use 07XXXXXXXX or +94XXXXXXXXX';
                                  }
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<int>(
                                initialValue: _businessType,
                                decoration: InputDecoration(
                                  labelText: 'Business Type',
                                  helperText: verified
                                      ? 'Changing this requires Admin re-verification'
                                      : null,
                                  helperStyle: const TextStyle(
                                    color: Color(0xFFB45309),
                                    fontWeight: FontWeight.w600,
                                  ),
                                  prefixIcon:
                                      const Icon(Icons.business_outlined),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                items: const [
                                  DropdownMenuItem(
                                    value: 0,
                                    child: Text('Home Farmer'),
                                  ),
                                  DropdownMenuItem(
                                    value: 1,
                                    child: Text('Grocery Reseller'),
                                  ),
                                ],
                                onChanged: (v) {
                                  if (v != null) {
                                    setState(() => _businessType = v);
                                  }
                                },
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _regNoController,
                                decoration: InputDecoration(
                                  labelText:
                                      'Business Registration No. (Optional)',
                                  helperText: verified
                                      ? 'Changing this requires Admin re-verification'
                                      : null,
                                  helperStyle: const TextStyle(
                                    color: Color(0xFFB45309),
                                    fontWeight: FontWeight.w600,
                                  ),
                                  prefixIcon: const Icon(Icons.badge_outlined),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _nicController,
                                readOnly: verified,
                                decoration: InputDecoration(
                                  labelText: verified
                                      ? 'Owner NIC (KYC Verified & Locked)'
                                      : 'Owner NIC Number',
                                  prefixIcon: const Icon(
                                    Icons.verified_user_outlined,
                                  ),
                                  suffixIcon: verified
                                      ? const Icon(Icons.lock_outline, size: 16)
                                      : null,
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                              TextFormField(
                                controller: _streetController,
                                decoration: InputDecoration(
                                  labelText: 'Street Address',
                                  prefixIcon: const Icon(Icons.home_outlined),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                validator: (val) {
                                  final t = (val ?? '').trim();
                                  if (t.isEmpty) {
                                    return 'Street address is required';
                                  }
                                  if (t.length < 4) return 'Address is too short';
                                  return null;
                                },
                              ),
                              const SizedBox(height: 12),
                              DropdownButtonFormField<String>(
                                initialValue: _selectedDistrict,
                                decoration: InputDecoration(
                                  labelText: 'District',
                                  prefixIcon: const Icon(
                                    Icons.location_city_outlined,
                                  ),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                ),
                                items: _districts
                                    .map(
                                      (d) => DropdownMenuItem(
                                        value: d,
                                        child: Text(d),
                                      ),
                                    )
                                    .toList(),
                                onChanged: (v) =>
                                    setState(() => _selectedDistrict = v),
                                validator: (v) =>
                                    (v == null || v.isEmpty)
                                        ? 'Select a district'
                                        : null,
                              ),
                              const SizedBox(height: 12),
                              Row(
                                children: [
                                  Expanded(
                                    child: TextFormField(
                                      controller: _gpsPinController,
                                      decoration: InputDecoration(
                                        labelText: 'GPS Pin (lat,lng)',
                                        prefixIcon: const Icon(
                                          Icons.pin_drop_outlined,
                                        ),
                                        border: OutlineInputBorder(
                                          borderRadius:
                                              BorderRadius.circular(12),
                                        ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  FilledButton.tonalIcon(
                                    onPressed: _capturingGps
                                        ? null
                                        : _captureCurrentGpsPin,
                                    icon: _capturingGps
                                        ? const SizedBox(
                                            width: 14,
                                            height: 14,
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                            ),
                                          )
                                        : const Icon(
                                            Icons.my_location_outlined,
                                            size: 16,
                                          ),
                                    label: Text(
                                      _capturingGps ? 'Locating...' : 'Use GPS',
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(height: 16),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton(
                                      onPressed: _isSaving
                                          ? null
                                          : () {
                                              setState(() {
                                                _syncControllersFromStore();
                                                _isEditing = false;
                                              });
                                            },
                                      child: const Text('Discard'),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    flex: 2,
                                    child: ElevatedButton.icon(
                                      onPressed: (_isSaving ||
                                              _uploadingLogo ||
                                              _uploadingBanner)
                                          ? null
                                          : _saveStoreChanges,
                                      style: ElevatedButton.styleFrom(
                                        backgroundColor:
                                            const Color(0xFF1F7A4D),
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
                                            : 'Save Store Changes',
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

                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFF1F2),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: const Color(0xFFFECDD3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.error_outline,
                              color: Color(0xFFDC2626),
                              size: 18,
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                _error!,
                                style: const TextStyle(
                                  color: Color(0xFFB91C1C),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                    const SizedBox(height: 24),
                  ],
                ),
              ),
      ),
    );
  }
}

class _ProfileBadge extends StatelessWidget {
  const _ProfileBadge({
    required this.label,
    required this.color,
    required this.icon,
  });

  final String label;
  final Color color;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.92),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: color.withValues(alpha: 0.28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 13, color: color),
          const SizedBox(width: 4),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: color,
              fontWeight: FontWeight.w800,
              fontSize: 11,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatCard extends StatelessWidget {
  const _StatCard({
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
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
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
              Icon(icon, size: 16, color: iconColor),
              const SizedBox(width: 5),
              Text(
                label,
                style: const TextStyle(
                  color: Color(0xFF64748B),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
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
              color: Color(0xFF0F172A),
              fontSize: 18,
              fontWeight: FontWeight.w800,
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
            width: 118,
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
