import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../core/ui/app_back_button.dart';
import '../../../core/ui/app_spacing.dart';
import '../../../core/ui/premium_widgets.dart';
import '../../driver/application/driver_controller.dart';
import '../../driver/domain/driver_models.dart';

class DriverProfilePage extends ConsumerWidget {
  const DriverProfilePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driverState = ref.watch(driverControllerProvider);

    return Scaffold(
      appBar: AppBar(
        leading: AppBackButton(onFallback: () => context.go('/driver')),
        title: const Text('Driver Profile'),
      ),
      body: SafeArea(
        child: driverState.when(
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (error, _) => _ErrorState(
            onRetry: () => ref.read(driverControllerProvider.notifier).refreshAll(),
          ),
          data: (data) => data.profile == null
              ? _EmptyState(onBack: () => context.go('/driver'))
              : RefreshIndicator(
                  onRefresh: () => ref
                      .read(driverControllerProvider.notifier)
                      .refreshAll(),
                  child: _ProfileContent(profile: data.profile!),
                ),
        ),
      ),
    );
  }
}

class _ProfileContent extends StatelessWidget {
  const _ProfileContent({required this.profile});

  final DriverProfile profile;

  @override
  Widget build(BuildContext context) {
    final name = profile.applicantName.trim().isEmpty
        ? 'Driver ${profile.id.substring(0, profile.id.length > 6 ? 6 : profile.id.length)}'
        : profile.applicantName.trim();

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(16),
      children: [
        PremiumSurfaceCard(
          child: Row(
            children: [
              CircleAvatar(
                radius: 32,
                backgroundColor: const Color(0xFFDDEEE2),
                backgroundImage: (profile.applicantProfileImageUrl ?? '')
                        .trim()
                        .isEmpty
                    ? null
                    : NetworkImage(profile.applicantProfileImageUrl!.trim()),
                child: (profile.applicantProfileImageUrl ?? '').trim().isEmpty
                    ? Text(
                        _initials(name),
                        style: const TextStyle(
                          color: Color(0xFF1F7A4D),
                          fontWeight: FontWeight.w800,
                          fontSize: 18,
                        ),
                      )
                    : null,
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      profile.isApproved
                          ? 'Approved Driver'
                          : 'Pending Approval',
                      style: TextStyle(color: Colors.grey.shade700),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: 'Performance',
          child: Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              _Stat(label: 'Completed Deliveries', value: '${profile.completedDeliveriesCount}', icon: Icons.task_alt_outlined),
              _Stat(label: 'Rating', value: profile.rating.toStringAsFixed(1), icon: Icons.star_outline),
              _Stat(label: 'Service Radius', value: '${profile.maxDeliveryRadiusKm.toStringAsFixed(1)} km', icon: Icons.radar_outlined),
              _Stat(label: 'Availability', value: profile.isAvailable ? 'Online' : 'Offline', icon: Icons.wifi_tethering_outlined),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: 'Driver details',
          child: Column(
            children: [
              _Line(label: 'Vehicle Type', value: profile.vehicleType.label, icon: Icons.two_wheeler_outlined),
              _Line(label: 'Vehicle Year', value: '${profile.vehicleYear}', icon: Icons.calendar_today_outlined),
              _Line(label: 'Registration Number', value: profile.vehicleRegistrationNumber, icon: Icons.directions_car_outlined),
              _Line(label: 'License Number', value: profile.licenseNumber, icon: Icons.badge_outlined),
              _Line(label: 'Member Since', value: '${profile.createdAt.year}', icon: Icons.event_outlined),
            ],
          ),
        ),
        const SizedBox(height: AppSpacing.md),
        _SectionCard(
          title: 'Current location',
          child: _Line(
            label: 'Coordinates',
            value: '${profile.currentLatitude.toStringAsFixed(4)}, ${profile.currentLongitude.toStringAsFixed(4)}',
            icon: Icons.my_location_outlined,
          ),
        ),
      ],
    );
  }

  String _initials(String value) {
    final words = value.split(RegExp(r'\s+')).where((word) => word.isNotEmpty);
    final initials = words.take(2).map((word) => word[0]).join().toUpperCase();
    return initials.isEmpty ? 'D' : initials;
  }
}

class _SectionCard extends StatelessWidget {
  const _SectionCard({required this.title, required this.child});

  final String title;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
            const SizedBox(height: 12),
            child,
          ],
        ),
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  const _Stat({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 150,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: const Color(0xFFF1F8F3),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(icon, color: const Color(0xFF1F7A4D), size: 20),
              const SizedBox(height: 8),
              Text(value, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 17)),
              const SizedBox(height: 2),
              Text(label, style: TextStyle(color: Colors.grey.shade700, fontSize: 12)),
            ],
          ),
        ),
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line({required this.label, required this.value, required this.icon});

  final String label;
  final String value;
  final IconData icon;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: const Color(0xFF1F7A4D)),
          const SizedBox(width: 10),
          Expanded(child: Text(label, style: TextStyle(color: Colors.grey.shade700))),
          const SizedBox(width: 12),
          Flexible(child: Text(value, textAlign: TextAlign.end, style: const TextStyle(fontWeight: FontWeight.w700))),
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
          FilledButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('Retry')),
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
          OutlinedButton.icon(onPressed: onBack, icon: const Icon(Icons.arrow_back), label: const Text('Back to driver hub')),
        ],
      ),
    );
  }
}
