// ignore_for_file: use_build_context_synchronously

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:geolocator/geolocator.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../core/network/api_error_formatter.dart';
import '../../../core/services/backend_image_upload_service.dart';
import '../../../core/ui/app_back_button.dart';
import '../../driver/application/driver_controller.dart';
import '../../driver/domain/driver_models.dart';

class DriverProfilePage extends ConsumerStatefulWidget {
  const DriverProfilePage({super.key});

  @override
  ConsumerState<DriverProfilePage> createState() => _DriverProfilePageState();
}

class _DriverProfilePageState extends ConsumerState<DriverProfilePage> {
  static final RegExp _slPhoneRegex = RegExp(r'^(?:\+94|0)\d{9}$');

  final _formKey = GlobalKey<FormState>();
  final _imagePicker = ImagePicker();
  final _imageUploadService = BackendImageUploadService();

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _yearController = TextEditingController();
  final _plateController = TextEditingController();
  final _licenseController = TextEditingController();

  DriverVehicleType _vehicleType = DriverVehicleType.bike;
  double _radiusKm = 5.0;
  double _latitude = 0.0;
  double _longitude = 0.0;
  String? _avatarUrl;
  String? _vehicleImageUrl;

  bool _isEditing = false;
  bool _isSaving = false;
  bool _uploadingAvatar = false;
  bool _uploadingVehicle = false;
  bool _capturingGps = false;
  bool _showKycDocuments = false;
  String? _syncedProfileId;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _yearController.dispose();
    _plateController.dispose();
    _licenseController.dispose();
    super.dispose();
  }

  void _syncFromProfile(DriverProfile profile) {
    _syncedProfileId = profile.id;
    _nameController.text = profile.applicantName.trim();
    _phoneController.text = profile.applicantPhone.trim();
    _yearController.text = '${profile.vehicleYear}';
    _plateController.text = profile.vehicleRegistrationNumber.trim();
    _licenseController.text = profile.licenseNumber.trim();
    _vehicleType = profile.vehicleType;
    _radiusKm = profile.maxDeliveryRadiusKm.clamp(2.0, 5.0);
    _latitude = profile.currentLatitude;
    _longitude = profile.currentLongitude;
    _avatarUrl = profile.applicantProfileImageUrl;
    _vehicleImageUrl = profile.vehicleImageUrl;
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

  Future<void> _uploadDriverImage({required bool isAvatar}) async {
    if (_uploadingAvatar || _uploadingVehicle || _isSaving) return;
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
        if (isAvatar) {
          _uploadingAvatar = true;
        } else {
          _uploadingVehicle = true;
        }
      });

      final uploaded = await _imageUploadService.uploadImage(
        file: picked,
        purpose: isAvatar
            ? BackendUploadPurpose.buyerProfile
            : BackendUploadPurpose.driverVehicle,
      );
      if (!mounted) return;
      setState(() {
        if (isAvatar) {
          _avatarUrl = uploaded;
        } else {
          _vehicleImageUrl = uploaded;
        }
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            isAvatar ? 'Profile photo uploaded.' : 'Vehicle photo uploaded.',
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
              fallback: 'Image upload failed.',
            ),
          ),
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _uploadingAvatar = false;
          _uploadingVehicle = false;
        });
      }
    }
  }

  Future<void> _captureCurrentGps() async {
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
        _latitude = pos.latitude;
        _longitude = pos.longitude;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Driver GPS location updated.')),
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

  List<String> _changedComplianceFields(
    DriverProfile profile, {
    required int nextYear,
    required String nextVehicleUrl,
  }) {
    final changed = <String>[];
    if (_vehicleType != profile.vehicleType) {
      changed.add('Vehicle Type');
    }
    if (nextYear != profile.vehicleYear) {
      changed.add('Vehicle Year');
    }
    if (nextVehicleUrl.trim().toLowerCase() !=
        profile.vehicleImageUrl.trim().toLowerCase()) {
      changed.add('Vehicle Photo');
    }
    if (_plateController.text.trim().toLowerCase() !=
        profile.vehicleRegistrationNumber.trim().toLowerCase()) {
      changed.add('Registration Plate Number');
    }
    if (_licenseController.text.trim().toLowerCase() !=
        profile.licenseNumber.trim().toLowerCase()) {
      changed.add('Driving Licence Number');
    }
    return changed;
  }

  Future<bool> _confirmDriverReverification(List<String> changedFields) async {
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
              'You edited vehicle or driving licence compliance details:',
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
              'Saving these changes will set you Offline and place your profile in Pending Review until Admin re-verifies your updated details.',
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

  Future<void> _saveDriverProfile(DriverProfile currentProfile) async {
    if (!_formKey.currentState!.validate()) return;
    final vehicleUrl = (_vehicleImageUrl ?? currentProfile.vehicleImageUrl).trim();
    if (vehicleUrl.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vehicle photo is required.')),
      );
      return;
    }

    final year = int.tryParse(_yearController.text.trim()) ??
        currentProfile.vehicleYear;
    final wasApproved = currentProfile.isApproved &&
        currentProfile.status == DriverApprovalStatus.approved;
    final changedCompliance = _changedComplianceFields(
      currentProfile,
      nextYear: year,
      nextVehicleUrl: vehicleUrl,
    );

    if (wasApproved && changedCompliance.isNotEmpty) {
      final hasActiveDelivery =
          ref.read(driverControllerProvider).valueOrNull?.activeDelivery != null;
      if (hasActiveDelivery) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFFDC2626),
            content: Text(
              'Complete your active delivery before changing vehicle or driving licence details.',
            ),
          ),
        );
        return;
      }

      final proceed = await _confirmDriverReverification(changedCompliance);
      if (!proceed || !mounted) return;
    }

    setState(() => _isSaving = true);
    try {
      final updated =
          await ref.read(driverControllerProvider.notifier).updateProfile(
                applicantName: _nameController.text.trim(),
                applicantPhone: _phoneController.text.trim(),
                applicantProfileImageUrl: _avatarUrl,
                vehicleType: _vehicleType,
                vehicleYear: year,
                vehicleImageUrl: vehicleUrl,
                licenseNumber: _licenseController.text.trim(),
                vehicleRegistrationNumber: _plateController.text.trim(),
                latitude: _latitude,
                longitude: _longitude,
                maxDeliveryRadiusKm: _radiusKm,
              );
      if (!mounted) return;
      final triggeredReverification = updated.requiresReverification ||
          (wasApproved && !updated.isApproved);
      setState(() {
        _syncFromProfile(updated);
        _isEditing = false;
      });
      if (triggeredReverification) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            backgroundColor: Color(0xFFD97706),
            content: Text(
              'Vehicle/licence changes saved. Your driver profile is now pending Admin re-verification.',
            ),
          ),
        );
        context.go('/driver');
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Driver profile updated successfully.')),
        );
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ApiErrorFormatter.format(
              e,
              fallback: 'Failed to update driver profile.',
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
    final driverState = ref.watch(driverControllerProvider);
    final profile = driverState.valueOrNull?.profile;

    if (profile != null && !_isEditing && _syncedProfileId != profile.id) {
      _syncFromProfile(profile);
    }

    final isSuspended = profile?.status == DriverApprovalStatus.suspended;

    return Scaffold(
      backgroundColor: const Color(0xFFF6FAF7),
      appBar: AppBar(
        leading: AppBackButton(onFallback: () => context.go('/driver')),
        title: const Text(
          'Driver Fleet Profile',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          if (profile != null && !isSuspended)
            Padding(
              padding: const EdgeInsets.only(right: 12),
              child: _isEditing
                  ? TextButton.icon(
                      onPressed: _isSaving
                          ? null
                          : () {
                              setState(() {
                                _syncFromProfile(profile);
                                _isEditing = false;
                              });
                            },
                      icon: const Icon(Icons.close, size: 18),
                      label: const Text('Cancel'),
                    )
                  : FilledButton.tonalIcon(
                      onPressed: () {
                        setState(() {
                          _syncFromProfile(profile);
                          _isEditing = true;
                        });
                      },
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit Profile'),
                    ),
            ),
        ],
      ),
      body: SafeArea(
        child: driverState.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ErrorState(
            onRetry: () =>
                ref.read(driverControllerProvider.notifier).refreshAll(),
          ),
          data: (data) => data.profile == null
              ? _EmptyState(onBack: () => context.go('/driver'))
              : RefreshIndicator(
                  onRefresh: () async {
                    await ref
                        .read(driverControllerProvider.notifier)
                        .refreshAll();
                    final fresh =
                        ref.read(driverControllerProvider).valueOrNull?.profile;
                    if (fresh != null && mounted && !_isEditing) {
                      setState(() => _syncFromProfile(fresh));
                    }
                  },
                  child: _buildProfileBody(data.profile!),
                ),
        ),
      ),
    );
  }

  Widget _buildProfileBody(DriverProfile profile) {
    final name = profile.applicantName.trim().isEmpty
        ? 'Driver ${profile.id.substring(0, profile.id.length > 6 ? 6 : profile.id.length)}'
        : profile.applicantName.trim();

    final resolvedAvatar = BackendImageUploadService.resolveMediaUrl(
      _isEditing ? _avatarUrl : profile.applicantProfileImageUrl,
    );
    final resolvedVehicleImage = BackendImageUploadService.resolveMediaUrl(
      _isEditing ? _vehicleImageUrl : profile.vehicleImageUrl,
    );
    final isSuspended = profile.status == DriverApprovalStatus.suspended;

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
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
                        backgroundImage: resolvedAvatar.isEmpty
                            ? null
                            : NetworkImage(resolvedAvatar),
                        child: resolvedAvatar.isEmpty
                            ? Text(
                                _initials(name),
                                style: const TextStyle(
                                  color: Color(0xFF1F7A4D),
                                  fontWeight: FontWeight.w800,
                                  fontSize: 20,
                                ),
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
                                setState(() {
                                  _syncFromProfile(profile);
                                  _isEditing = true;
                                });
                              }
                              _uploadDriverImage(isAvatar: true);
                            },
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
                          name,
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
                            _DriverBadge(
                              icon: profile.isApproved
                                  ? Icons.verified_rounded
                                  : Icons.schedule_rounded,
                              label: profile.isApproved
                                  ? 'Approved Driver'
                                  : profile.status.label,
                              color: profile.isApproved
                                  ? const Color(0xFF16A34A)
                                  : const Color(0xFFD97706),
                            ),
                            _DriverBadge(
                              icon: Icons.two_wheeler_outlined,
                              label: profile.vehicleType.label,
                              color: const Color(0xFF0284C7),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        Text(
                          'Member since ${profile.createdAt.year}',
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
                Row(
                  children: [
                    Expanded(
                      child: FilledButton.tonalIcon(
                        onPressed: (_uploadingAvatar || _isSaving)
                            ? null
                            : () => _uploadDriverImage(isAvatar: true),
                        icon: _uploadingAvatar
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.add_a_photo_outlined,
                                size: 16,
                              ),
                        label: Text(
                          _uploadingAvatar ? 'Uploading...' : 'Change Avatar',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: (_uploadingVehicle || _isSaving)
                            ? null
                            : () => _uploadDriverImage(isAvatar: false),
                        icon: _uploadingVehicle
                            ? const SizedBox(
                                width: 14,
                                height: 14,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(
                                Icons.directions_bike_outlined,
                                size: 16,
                              ),
                        label: Text(
                          _uploadingVehicle
                              ? 'Uploading...'
                              : 'Vehicle Photo',
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ],
          ),
        ),

        const SizedBox(height: 14),

        // 2. 4-KPI Strip
        Row(
          children: [
            Expanded(
              child: _DriverStatCard(
                label: 'Deliveries',
                value: '${profile.completedDeliveriesCount}',
                icon: Icons.task_alt_outlined,
                iconColor: const Color(0xFF16A34A),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DriverStatCard(
                label: 'Rating',
                value: profile.rating.toStringAsFixed(1),
                icon: Icons.star_rounded,
                iconColor: const Color(0xFFF59E0B),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DriverStatCard(
                label: 'Radius',
                value: '${profile.maxDeliveryRadiusKm.toStringAsFixed(1)} km',
                icon: Icons.radar_outlined,
                iconColor: const Color(0xFF0284C7),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _DriverStatCard(
                label: 'Shift',
                value: profile.isAvailable ? 'Online' : 'Offline',
                icon: Icons.wifi_tethering_outlined,
                iconColor: profile.isAvailable
                    ? const Color(0xFF16A34A)
                    : const Color(0xFF64748B),
              ),
            ),
          ],
        ),

        const SizedBox(height: 14),

        // 3. View Mode vs Edit Mode
        if (!_isEditing) ...[
          _SectionCard(
            title: 'Contact & Vehicle Specification',
            icon: Icons.two_wheeler_outlined,
            trailing: !isSuspended
                ? TextButton.icon(
                    onPressed: () {
                      setState(() {
                        _syncFromProfile(profile);
                        _isEditing = true;
                      });
                    },
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text('Edit'),
                  )
                : null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (profile.applicantPhone.trim().isNotEmpty)
                  _Line(
                    label: 'Contact Phone',
                    value: profile.applicantPhone.trim(),
                    icon: Icons.phone_outlined,
                  ),
                if (profile.applicantEmail.trim().isNotEmpty)
                  _Line(
                    label: 'Account Email',
                    value: profile.applicantEmail.trim(),
                    icon: Icons.mail_outline_rounded,
                  ),
                _Line(
                  label: 'Vehicle Type',
                  value: profile.vehicleType.label,
                  icon: Icons.two_wheeler_outlined,
                ),
                _Line(
                  label: 'Vehicle Year',
                  value: '${profile.vehicleYear}',
                  icon: Icons.calendar_today_outlined,
                ),
                _Line(
                  label: 'Registration Plate',
                  value: profile.vehicleRegistrationNumber,
                  icon: Icons.directions_car_outlined,
                ),
                _Line(
                  label: 'Driving Licence No.',
                  value: profile.licenseNumber,
                  icon: Icons.badge_outlined,
                ),
                if (resolvedVehicleImage.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: Image.network(
                      resolvedVehicleImage,
                      height: 130,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'Hyperlocal Dispatch & GPS Coordinates',
            icon: Icons.radar_outlined,
            child: Column(
              children: [
                _Line(
                  label: 'Max Delivery Radius',
                  value:
                      '${profile.maxDeliveryRadiusKm.toStringAsFixed(1)} km (2–5 km Geofence)',
                  icon: Icons.radar_outlined,
                ),
                _Line(
                  label: 'Current GPS Pin',
                  value:
                      '${profile.currentLatitude.toStringAsFixed(4)}, ${profile.currentLongitude.toStringAsFixed(4)}',
                  icon: Icons.my_location_outlined,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          _SectionCard(
            title: 'Protected KYC Identity Verification',
            icon: Icons.verified_user_outlined,
            trailing: TextButton(
              onPressed: () =>
                  setState(() => _showKycDocuments = !_showKycDocuments),
              child: Text(_showKycDocuments ? 'Hide Scans' : 'View Scans'),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Your NIC front and back scans are encrypted and restricted strictly to your account and Platform Administrators.',
                  style: TextStyle(
                    fontSize: 12.5,
                    color: Color(0xFF475569),
                    height: 1.4,
                  ),
                ),
                if (_showKycDocuments) ...[
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'NIC Front',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AuthenticatedNetworkImage(
                              imageUrl: profile.nicFrontImageUrl,
                              height: 100,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'NIC Back',
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            AuthenticatedNetworkImage(
                              imageUrl: profile.nicBackImageUrl,
                              height: 100,
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ] else ...[
          Form(
            key: _formKey,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            child: _SectionCard(
              title: 'Edit Driver, Vehicle & Radius Settings',
              icon: Icons.edit_note_rounded,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    margin: const EdgeInsets.only(bottom: 14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFFBEB),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: const Color(0xFFFDE68A)),
                    ),
                    child: const Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.verified_user_outlined,
                          size: 17,
                          color: Color(0xFFB45309),
                        ),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'Name, phone, avatar, GPS, and delivery radius save instantly. Changing vehicle or driving licence details pauses deliveries until Admin re-verifies your profile.',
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
                    controller: _nameController,
                    decoration: InputDecoration(
                      labelText: 'Driver Full Name',
                      prefixIcon: const Icon(Icons.person_outline),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (val) {
                      final t = (val ?? '').trim();
                      if (t.isEmpty) return 'Name is required';
                      if (t.length < 2) return 'Name is too short';
                      return null;
                    },
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Contact Phone (+94 or 07XXXXXXXX)',
                      prefixIcon: const Icon(Icons.phone_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    validator: (val) {
                      final t = (val ?? '').trim();
                      if (t.isEmpty) return null;
                      if (!_slPhoneRegex.hasMatch(t)) {
                        return 'Use 07XXXXXXXX or +94XXXXXXXXX';
                      }
                      return null;
                    },
                  ),
                  const SizedBox(height: 14),

                  // Delivery Radius Slider (2.0 – 5.0 km)
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF8FAFC),
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(color: const Color(0xFFE2E8F0)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Max Delivery Radius (2–5 km)',
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF0F172A),
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 9,
                                vertical: 3,
                              ),
                              decoration: BoxDecoration(
                                color: const Color(0xFFEAF6EE),
                                borderRadius: BorderRadius.circular(999),
                              ),
                              child: Text(
                                '${_radiusKm.toStringAsFixed(1)} km',
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                  color: Color(0xFF1F7A4D),
                                ),
                              ),
                            ),
                          ],
                        ),
                        Slider(
                          min: 2.0,
                          max: 5.0,
                          divisions: 6,
                          value: _radiusKm.clamp(2.0, 5.0),
                          activeColor: const Color(0xFF1F7A4D),
                          label: '${_radiusKm.toStringAsFixed(1)} km',
                          onChanged: (val) =>
                              setState(() => _radiusKm = val),
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 12),
                  DropdownButtonFormField<DriverVehicleType>(
                    initialValue: _vehicleType,
                    decoration: InputDecoration(
                      labelText: 'Vehicle Type',
                      helperText: profile.isApproved
                          ? 'Requires Admin re-verification if changed'
                          : null,
                      helperStyle: const TextStyle(
                        color: Color(0xFFB45309),
                        fontWeight: FontWeight.w600,
                      ),
                      prefixIcon: const Icon(Icons.two_wheeler_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    items: DriverVehicleType.values
                        .map(
                          (type) => DropdownMenuItem(
                            value: type,
                            child: Text(type.label),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _vehicleType = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: TextFormField(
                          controller: _yearController,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: 'Vehicle Year',
                            helperText: profile.isApproved
                                ? 'Re-verification if changed'
                                : null,
                            helperStyle: const TextStyle(
                              color: Color(0xFFB45309),
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                            prefixIcon:
                                const Icon(Icons.calendar_today_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (val) {
                            final y = int.tryParse((val ?? '').trim());
                            final maxYear = DateTime.now().year + 1;
                            if (y == null || y < 1990 || y > maxYear) {
                              return '1990–$maxYear';
                            }
                            return null;
                          },
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextFormField(
                          controller: _plateController,
                          decoration: InputDecoration(
                            labelText: 'Plate Number',
                            helperText: profile.isApproved
                                ? 'Re-verification if changed'
                                : null,
                            helperStyle: const TextStyle(
                              color: Color(0xFFB45309),
                              fontWeight: FontWeight.w600,
                              fontSize: 11,
                            ),
                            prefixIcon:
                                const Icon(Icons.directions_car_outlined),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                          validator: (val) =>
                              (val == null || val.trim().isEmpty)
                                  ? 'Required'
                                  : null,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _licenseController,
                    decoration: InputDecoration(
                      labelText: 'Driving Licence Number',
                      helperText: profile.isApproved
                          ? 'Requires Admin re-verification if changed'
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
                    validator: (val) =>
                        (val == null || val.trim().isEmpty)
                            ? 'Licence number is required'
                            : null,
                  ),
                  const SizedBox(height: 12),

                  // GPS Coordinates Row
                  Container(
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
                        const Icon(
                          Icons.my_location_outlined,
                          size: 18,
                          color: Color(0xFF1F7A4D),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'GPS: ${_latitude.toStringAsFixed(4)}, ${_longitude.toStringAsFixed(4)}',
                            style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        TextButton.icon(
                          onPressed:
                              _capturingGps ? null : _captureCurrentGps,
                          icon: _capturingGps
                              ? const SizedBox(
                                  width: 14,
                                  height: 14,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : const Icon(Icons.gps_fixed, size: 15),
                          label: Text(_capturingGps ? 'Locating...' : 'Use GPS'),
                        ),
                      ],
                    ),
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
                                    _syncFromProfile(profile);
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
                                  _uploadingAvatar ||
                                  _uploadingVehicle)
                              ? null
                              : () => _saveDriverProfile(profile),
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
                            _isSaving ? 'Saving...' : 'Save Driver Profile',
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
    );
  }

  String _initials(String value) {
    final words = value.split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
    final initials = words.take(2).map((word) => word[0]).join().toUpperCase();
    return initials.isEmpty ? 'D' : initials;
  }
}

class _DriverBadge extends StatelessWidget {
  const _DriverBadge({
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

class _DriverStatCard extends StatelessWidget {
  const _DriverStatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.iconColor,
  });

  final String label;
  final String value;
  final IconData icon;
  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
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
              Icon(icon, color: iconColor, size: 15),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11,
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
              fontWeight: FontWeight.w800,
              fontSize: 15,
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
                    fontWeight: FontWeight.w800,
                    fontSize: 14.5,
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

class _Line extends StatelessWidget {
  const _Line({
    required this.label,
    required this.value,
    required this.icon,
  });

  final String label;
  final String value;
  final IconData icon;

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
            width: 130,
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
              textAlign: TextAlign.end,
              style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 13,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('Failed to load driver profile.'),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: onRetry,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onBack});

  final VoidCallback onBack;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('No driver profile is available.'),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: onBack,
            icon: const Icon(Icons.arrow_back),
            label: const Text('Back to driver hub'),
          ),
        ],
      ),
    );
  }
}
