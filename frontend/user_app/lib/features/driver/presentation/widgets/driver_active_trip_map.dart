import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/config/map_tile_config.dart';
import '../../../../core/ui/order_qr_widgets.dart';
import '../../application/driver_controller.dart';
import '../../data/driver_route_service.dart';
import '../../domain/driver_models.dart';

const Color _pickupPrimary = Color(0xFF16A34A);
const Color _pickupDark = Color(0xFF14532D);
const Color _pickupSoft = Color(0xFFDCFCE7);

const Color _dropoffPrimary = Color(0xFFEA580C);
const Color _dropoffDark = Color(0xFF9A3412);
const Color _dropoffSoft = Color(0xFFFFEDD5);

const Color _driverPinColor = Color(0xFF0284C7);

/// Phase-aware live delivery map for Surplify Drivers.
///
/// - **Standby mode (`activeOrder == null`):** Shows live driver GPS marker +
///   configured service radius circle.
/// - **Step 1 (`deliveryStatus == Assigned`):** Highlights **Seller Store Pickup**
///   in emerald with floating badge, road route polyline, distance/ETA HUD,
///   auto-fitted bounds, and 1-tap external Google Maps navigation to Seller.
/// - **Step 2 (`deliveryStatus == PickedUp`):** Immediately transitions with a
///   phase-change banner to highlight **Buyer Drop-off** in vibrant orange with
///   fresh road route, distance/ETA HUD, auto-fitted bounds, and 1-tap external
///   Google Maps navigation to Buyer.
class DriverActiveTripMap extends StatefulWidget {
  const DriverActiveTripMap({
    super.key,
    required this.profile,
    this.activeOrder,
    this.driverLat,
    this.driverLng,
    this.onRefreshGps,
    this.onExpandFullScreen,
    this.onNavigationFailed,
    this.isFullScreen = false,
    this.skipRouteNetwork = false,
    this.showTileLayer = true,
  });

  final DriverProfile profile;
  final DriverOrder? activeOrder;
  final double? driverLat;
  final double? driverLng;
  final VoidCallback? onRefreshGps;
  final VoidCallback? onExpandFullScreen;
  final ValueChanged<String>? onNavigationFailed;
  final bool isFullScreen;
  final bool skipRouteNetwork;
  final bool showTileLayer;

  @override
  State<DriverActiveTripMap> createState() => _DriverActiveTripMapState();
}

class _DriverActiveTripMapState extends State<DriverActiveTripMap> {
  final MapController _mapController = MapController();
  DriverRouteResult? _routeResult;
  bool _loadingRoute = false;
  bool _mapReady = false;
  int _routeRequestSeq = 0;

  String? _transitionBannerText;
  Color _transitionBannerColor = _pickupPrimary;
  Timer? _bannerTimer;

  LatLng get _driverPoint {
    final lat = widget.driverLat ?? widget.profile.currentLatitude;
    final lng = widget.driverLng ?? widget.profile.currentLongitude;
    if (lat == 0 && lng == 0) {
      // Fallback to Colombo center when GPS has not initialized yet
      return const LatLng(6.9271, 79.8612);
    }
    return LatLng(lat, lng);
  }

  bool get _hasDriverPoint {
    final lat = widget.driverLat ?? widget.profile.currentLatitude;
    final lng = widget.driverLng ?? widget.profile.currentLongitude;
    return lat != 0 || lng != 0;
  }

  LatLng? get _activeTargetPoint {
    final order = widget.activeOrder;
    if (order == null || !order.hasActiveTargetCoords) return null;
    return LatLng(order.activeTargetLat, order.activeTargetLng);
  }

  LatLng? get _secondaryDropoffPreviewPoint {
    final order = widget.activeOrder;
    if (order == null || !order.isPickupPhase || !order.hasDeliveryCoords) {
      return null;
    }
    return LatLng(order.deliveryLat, order.deliveryLng);
  }

  @override
  void initState() {
    super.initState();
    if (widget.activeOrder != null) {
      unawaited(_refreshRoute(autoFitAfterLoad: true));
    }
  }

  @override
  void didUpdateWidget(covariant DriverActiveTripMap oldWidget) {
    super.didUpdateWidget(oldWidget);

    final oldOrder = oldWidget.activeOrder;
    final newOrder = widget.activeOrder;

    final phaseChanged =
        oldOrder?.id != newOrder?.id ||
        oldOrder?.deliveryStatus != newOrder?.deliveryStatus;

    final targetCoordsChanged =
        oldOrder?.activeTargetLat != newOrder?.activeTargetLat ||
        oldOrder?.activeTargetLng != newOrder?.activeTargetLng;

    final driverMovedEnough =
        (oldWidget.driverLat != widget.driverLat ||
            oldWidget.driverLng != widget.driverLng) &&
        oldWidget.driverLat != null &&
        oldWidget.driverLng != null &&
        widget.driverLat != null &&
        widget.driverLng != null &&
        DriverRouteService.haversineDistanceKm(
              LatLng(oldWidget.driverLat!, oldWidget.driverLng!),
              LatLng(widget.driverLat!, widget.driverLng!),
            ) >=
            0.05; // 50m threshold to refresh road route

    if (phaseChanged) {
      if (oldOrder == null && newOrder != null && newOrder.isPickupPhase) {
        _showPhaseBanner(
          'Delivery Accepted — Head to Seller Pickup',
          _pickupPrimary,
        );
      } else if (oldOrder != null &&
          newOrder != null &&
          oldOrder.isPickupPhase &&
          newOrder.isDropoffPhase) {
        _showPhaseBanner(
          'Order Picked Up — Heading to Buyer Drop-off',
          _dropoffPrimary,
        );
      } else if (oldOrder != null && newOrder == null) {
        _showPhaseBanner(
          'Delivery Completed — Back to Standby',
          _pickupPrimary,
        );
      }

      if (newOrder != null) {
        setState(() {
          _routeResult = null;
        });
        unawaited(_refreshRoute(autoFitAfterLoad: true));
        if (_mapReady) {
          _fitCamera();
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) => _fitCamera());
        }
      } else {
        setState(() {
          _routeResult = null;
          _loadingRoute = false;
        });
        if (_mapReady) {
          _fitStandby();
        } else {
          WidgetsBinding.instance.addPostFrameCallback((_) => _fitStandby());
        }
      }
      return;
    }

    if (newOrder != null && (targetCoordsChanged || driverMovedEnough)) {
      unawaited(_refreshRoute(autoFitAfterLoad: targetCoordsChanged));
    } else if (newOrder == null &&
        (oldWidget.driverLat != widget.driverLat ||
            oldWidget.driverLng != widget.driverLng)) {
      _moveStandbyCenter();
    }
  }

  @override
  void dispose() {
    _bannerTimer?.cancel();
    super.dispose();
  }

  void _showPhaseBanner(String text, Color color) {
    _bannerTimer?.cancel();
    setState(() {
      _transitionBannerText = text;
      _transitionBannerColor = color;
    });
    _bannerTimer = Timer(const Duration(seconds: 5), () {
      if (!mounted) return;
      setState(() => _transitionBannerText = null);
    });
  }

  Future<void> _refreshRoute({bool autoFitAfterLoad = false}) async {
    final target = _activeTargetPoint;
    if (target == null) return;

    final origin = _driverPoint;
    final reqId = ++_routeRequestSeq;

    // Immediately show straight-line distance/ETA while road route loads.
    final quickFallback = DriverRouteService.straightLineFallback(
      origin: origin,
      destination: target,
    );
    if (mounted) {
      setState(() {
        _routeResult ??= quickFallback;
        _loadingRoute = !widget.skipRouteNetwork;
      });
    }

    final result = await DriverRouteService.instance.fetchRoute(
      origin: origin,
      destination: target,
      skipNetwork: widget.skipRouteNetwork,
    );

    if (!mounted || reqId != _routeRequestSeq) return;
    setState(() {
      _routeResult = result;
      _loadingRoute = false;
    });

    if (autoFitAfterLoad && _mapReady) {
      _fitCamera();
    }
  }

  void _fitCamera() {
    if (!_mapReady) return;
    final target = _activeTargetPoint;
    if (target == null) {
      _fitStandby();
      return;
    }

    final points = <LatLng>[];
    if (_hasDriverPoint) {
      points.add(_driverPoint);
    }
    points.add(target);
    if (_routeResult != null && _routeResult!.points.length >= 2) {
      points.addAll(_routeResult!.points);
    }

    // Guard against degenerate zero-area bounds when driver is already at target.
    if (points.length < 2 ||
        (_hasDriverPoint &&
            DriverRouteService.haversineDistanceKm(_driverPoint, target) <
                0.04)) {
      _mapController.move(target, 16.2);
      return;
    }

    final bounds = LatLngBounds.fromPoints(points);
    final topPad = widget.isFullScreen ? 156.0 : 122.0;
    final bottomPad = widget.isFullScreen ? 210.0 : 48.0;
    try {
      _mapController.fitCamera(
        CameraFit.bounds(
          bounds: bounds,
          padding: EdgeInsets.fromLTRB(44, topPad, 44, bottomPad),
          maxZoom: 16.5,
          minZoom: 11.0,
        ),
      );
    } catch (_) {
      _mapController.move(target, 15.0);
    }
  }

  void _fitStandby() {
    if (!_mapReady) return;
    final center = _driverPoint;
    final radius = widget.profile.maxDeliveryRadiusKm > 0
        ? widget.profile.maxDeliveryRadiusKm
        : 5.0;
    try {
      _mapController.move(center, _computeStandbyZoom(radius, center.latitude));
    } catch (_) {}
  }

  void _moveStandbyCenter() {
    if (!_mapReady) return;
    try {
      final zoom = _mapController.camera.zoom;
      _mapController.move(_driverPoint, zoom);
    } catch (_) {}
  }

  double _computeStandbyZoom(double radiusKm, double lat) {
    const double mapHeightPx = 220.0;
    const double metersPerPixelAtZoom0 = 156543.03392;
    final double radiusMeters = radiusKm * 1000;
    final double visibleDiameterMeters = radiusMeters * 2 / 0.75;
    final double metersPerPixel = visibleDiameterMeters / mapHeightPx;
    final double zoom =
        log(metersPerPixelAtZoom0 * cos(lat * pi / 180) / metersPerPixel) /
        log(2);
    return zoom.clamp(10.0, 17.0);
  }

  Future<void> _launchExternalNav() async {
    final order = widget.activeOrder;
    if (order == null || !order.hasActiveTargetCoords) {
      widget.onNavigationFailed?.call(
        'Coordinates are not available for this stop yet.',
      );
      return;
    }
    final ok = await DriverRouteService.openExternalNavigation(
      lat: order.activeTargetLat,
      lng: order.activeTargetLng,
      label: order.activeTargetName,
    );
    if (!ok && mounted) {
      widget.onNavigationFailed?.call(
        'Could not open Google Maps on this device.',
      );
    }
  }

  Future<void> _callActiveContact() async {
    final phone = widget.activeOrder?.activeTargetPhone;
    if (phone == null || phone.trim().isEmpty) return;
    final ok = await DriverRouteService.callPhoneNumber(phone);
    if (!ok && mounted) {
      widget.onNavigationFailed?.call('Could not open dialer for $phone.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final activeOrder = widget.activeOrder;
    final isTrip = activeOrder != null;
    final isPickup = activeOrder?.isPickupPhase ?? false;
    final phaseColor = isPickup ? _pickupPrimary : _dropoffPrimary;
    final phaseDark = isPickup ? _pickupDark : _dropoffDark;
    final phaseSoft = isPickup ? _pickupSoft : _dropoffSoft;

    final mapWidget = _buildInteractiveMap(
      activeOrder: activeOrder,
      phaseColor: phaseColor,
      phaseDark: phaseDark,
      phaseSoft: phaseSoft,
    );

    if (widget.isFullScreen) {
      return mapWidget;
    }

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: isTrip
              ? phaseColor.withValues(alpha: 0.45)
              : const Color(0xFFE2E8F0),
          width: isTrip ? 1.5 : 1.0,
        ),
        boxShadow: [
          BoxShadow(
            color: isTrip
                ? phaseColor.withValues(alpha: 0.10)
                : const Color(0x0A000000),
            blurRadius: 12,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(17),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: isTrip ? 360 : 240, child: mapWidget),
            if (isTrip)
              _buildAttachedTripActionBar(
                order: activeOrder,
                phaseColor: phaseColor,
                phaseSoft: phaseSoft,
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildInteractiveMap({
    required DriverOrder? activeOrder,
    required Color phaseColor,
    required Color phaseDark,
    required Color phaseSoft,
  }) {
    final isTrip = activeOrder != null;
    final isPickup = activeOrder?.isPickupPhase ?? false;
    final targetPoint = _activeTargetPoint;
    final secondaryDropoff = _secondaryDropoffPreviewPoint;
    final center = _driverPoint;
    final radiusKm = widget.profile.maxDeliveryRadiusKm > 0
        ? widget.profile.maxDeliveryRadiusKm
        : 5.0;

    final routePoints = _routeResult?.points ??
        (targetPoint != null && _hasDriverPoint
            ? <LatLng>[center, targetPoint]
            : const <LatLng>[]);
    final isRoadRoute = _routeResult?.isRoadRoute ?? false;

    return Stack(
      children: [
        FlutterMap(
          mapController: _mapController,
          options: MapOptions(
            initialCenter: targetPoint ?? center,
            initialZoom: isTrip
                ? 14.5
                : _computeStandbyZoom(radiusKm, center.latitude),
            onMapReady: () {
              _mapReady = true;
              if (isTrip) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _fitCamera();
                });
              }
            },
          ),
          children: [
            if (widget.showTileLayer)
              TileLayer(
                urlTemplate: MapTileConfig.primaryTileUrl,
                fallbackUrl: MapTileConfig.fallbackTileUrl,
                userAgentPackageName: MapTileConfig.userAgentPackageName,
                maxNativeZoom: MapTileConfig.maxNativeZoom,
                retinaMode: false,
              ),
            // Standby service radius circle
            if (!isTrip)
              CircleLayer(
                circles: [
                  CircleMarker(
                    point: center,
                    radius: radiusKm * 1000,
                    useRadiusInMeter: true,
                    color: const Color(0xFF1F7A4D).withValues(alpha: 0.14),
                    borderColor: const Color(0xFF1F7A4D),
                    borderStrokeWidth: 2,
                  ),
                ],
              ),
            // High-visibility road route polyline with crisp white outer casing
            if (isTrip && routePoints.length >= 2)
              PolylineLayer(
                polylines: [
                  Polyline(
                    points: routePoints,
                    strokeWidth: 5.5,
                    color: phaseColor,
                    borderStrokeWidth: 3.0,
                    borderColor: Colors.white,
                    strokeCap: StrokeCap.round,
                    strokeJoin: StrokeJoin.round,
                    pattern: isRoadRoute
                        ? const StrokePattern.solid()
                        : StrokePattern.dashed(segments: const [10, 7]),
                  ),
                ],
              ),
            // High-visibility markers (Driver + Active Target + Secondary preview)
            MarkerLayer(
              markers: [
                if (secondaryDropoff != null)
                  Marker(
                    point: secondaryDropoff,
                    width: 120,
                    height: 60,
                    alignment: Alignment.topCenter,
                    child: _SecondaryDropoffPreviewPin(),
                  ),
                Marker(
                  point: center,
                  width: 48,
                  height: 48,
                  child: _DriverLivePin(isTrip: isTrip),
                ),
                if (isTrip && targetPoint != null)
                  Marker(
                    point: targetPoint,
                    width: 210,
                    height: 92,
                    alignment: Alignment.topCenter,
                    child: _ActiveDestinationPin(
                      isPickup: isPickup,
                      badgePrefix: isPickup ? 'PICKUP' : 'DROP-OFF',
                      title: activeOrder.activeTargetName,
                      color: phaseColor,
                      darkColor: phaseDark,
                    ),
                  ),
              ],
            ),
          ],
        ),

        // TOP OVERLAY: Standby badges OR Active Step HUD
        if (!isTrip) ...[
          _buildStandbyTopOverlays(radiusKm),
          _buildStandbyBottomOverlays(),
        ] else ...[
          Positioned(
            top: widget.isFullScreen ? MediaQuery.of(context).padding.top + 10 : 10,
            left: widget.isFullScreen ? 58 : 10,
            right: 10,
            child: _buildActiveTripHud(
              order: activeOrder,
              isPickup: isPickup,
              phaseColor: phaseColor,
              phaseDark: phaseDark,
              phaseSoft: phaseSoft,
            ),
          ),

          // Phase Transition Flash Banner ("Order Picked Up — Heading to Buyer")
          if (_transitionBannerText != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: widget.isFullScreen ? 200 : 12,
              child: _PhaseTransitionToast(
                message: _transitionBannerText!,
                accentColor: _transitionBannerColor,
              ),
            ),

          // Missing coordinates gentle notice
          if (targetPoint == null)
            Positioned(
              left: 12,
              right: 64,
              bottom: widget.isFullScreen ? 200 : 12,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 8,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFFBEB).withValues(alpha: 0.96),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFFCD34D)),
                ),
                child: const Row(
                  children: [
                    Icon(
                      Icons.location_off_outlined,
                      size: 16,
                      color: Color(0xFFB45309),
                    ),
                    SizedBox(width: 6),
                    Expanded(
                      child: Text(
                        'Pin coordinates unavailable — follow address above',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w600,
                          color: Color(0xFF92400E),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

          // Floating Right-Side Map Controls (Expand Full-Screen + Re-center/Fit)
          Positioned(
            right: 12,
            bottom: widget.isFullScreen ? 204 : 12,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (!widget.isFullScreen && widget.onExpandFullScreen != null)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: _MapCircleActionButton(
                      icon: Icons.open_in_full_rounded,
                      tooltip: 'Full-screen map',
                      onTap: widget.onExpandFullScreen!,
                    ),
                  ),
                _MapCircleActionButton(
                  icon: Icons.center_focus_strong_rounded,
                  tooltip: 'Fit route',
                  color: phaseColor,
                  onTap: () {
                    _fitCamera();
                    widget.onRefreshGps?.call();
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildActiveTripHud({
    required DriverOrder order,
    required bool isPickup,
    required Color phaseColor,
    required Color phaseDark,
    required Color phaseSoft,
  }) {
    final distanceKm = _routeResult?.distanceKm;
    final etaMin = _routeResult?.durationMinutes;
    final distanceLabel = distanceKm != null
        ? (distanceKm < 1
            ? '${(distanceKm * 1000).round()} m'
            : '${distanceKm.toStringAsFixed(1)} km')
        : (order.deliveryDistanceKm > 0
            ? '${order.deliveryDistanceKm.toStringAsFixed(1)} km'
            : null);

    return Container(
      key: ValueKey<String>('driver-trip-hud-${order.deliveryStatus.apiValue}'),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.96),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: phaseColor.withValues(alpha: 0.35)),
        boxShadow: const [
          BoxShadow(
            color: Color(0x220F172A),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          // 2-step progress indicator bar
          Row(
            children: [
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: _pickupPrimary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Container(
                  height: 4,
                  decoration: BoxDecoration(
                    color: isPickup
                        ? const Color(0xFFE2E8F0)
                        : _dropoffPrimary,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: phaseSoft,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isPickup
                          ? Icons.storefront_rounded
                          : Icons.home_rounded,
                      size: 13,
                      color: phaseDark,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      isPickup
                          ? 'STEP 1/2 • PICKUP AT SELLER'
                          : 'STEP 2/2 • DELIVER TO BUYER',
                      style: TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        color: phaseDark,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ],
                ),
              ),
              const Spacer(),
              if (_loadingRoute)
                SizedBox(
                  width: 14,
                  height: 14,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: phaseColor,
                  ),
                )
              else if (distanceLabel != null)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFF0F172A),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    etaMin != null
                        ? '$distanceLabel • ~$etaMin min'
                        : distanceLabel,
                    style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                      color: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 6),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      order.activeTargetName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: Color(0xFF0F172A),
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      order.activeTargetAddress,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Color(0xFF475569),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildAttachedTripActionBar({
    required DriverOrder order,
    required Color phaseColor,
    required Color phaseSoft,
  }) {
    final isPickup = order.isPickupPhase;
    final hasPhone = (order.activeTargetPhone ?? '').trim().isNotEmpty;

    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: Color(0xFFE2E8F0))),
      ),
      child: Row(
        children: [
          Expanded(
            child: FilledButton.icon(
              key: ValueKey<String>(
                'driver-navigate-btn-${order.deliveryStatus.apiValue}',
              ),
              onPressed: order.hasActiveTargetCoords ? _launchExternalNav : null,
              style: FilledButton.styleFrom(
                backgroundColor: phaseColor,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 11),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              icon: const Icon(Icons.directions_rounded, size: 19),
              label: Text(
                isPickup ? 'Navigate to Seller' : 'Navigate to Buyer',
                style: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13.5,
                ),
              ),
            ),
          ),
          if (hasPhone) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: isPickup ? 'Call Seller' : 'Call Buyer',
              child: Material(
                color: phaseSoft,
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: _callActiveContact,
                  child: Padding(
                    padding: const EdgeInsets.all(11),
                    child: Icon(
                      Icons.call_rounded,
                      size: 20,
                      color: phaseColor,
                    ),
                  ),
                ),
              ),
            ),
          ],
          if (widget.onExpandFullScreen != null) ...[
            const SizedBox(width: 8),
            Tooltip(
              message: 'Expand full-screen map',
              child: Material(
                color: const Color(0xFFF1F5F9),
                borderRadius: BorderRadius.circular(12),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: widget.onExpandFullScreen,
                  child: const Padding(
                    padding: EdgeInsets.all(11),
                    child: Icon(
                      Icons.map_outlined,
                      size: 20,
                      color: Color(0xFF0F172A),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildStandbyTopOverlays(double radiusKm) {
    final available = widget.profile.isAvailable;
    return Positioned(
      top: 12,
      left: 12,
      right: 12,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 8,
                  height: 8,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: available
                        ? const Color(0xFF16A34A)
                        : const Color(0xFF94A3B8),
                  ),
                ),
                const SizedBox(width: 6),
                Text(
                  available ? 'Online • Ready' : 'Offline • Standby',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: available
                        ? const Color(0xFF166534)
                        : const Color(0xFF475569),
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.95),
              borderRadius: BorderRadius.circular(20),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x1A000000),
                  blurRadius: 8,
                  offset: Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.radar_rounded,
                  size: 14,
                  color: Color(0xFF1E5E3A),
                ),
                const SizedBox(width: 4),
                Text(
                  '${radiusKm.toStringAsFixed(1)} km Radius',
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF1E5E3A),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStandbyBottomOverlays() {
    return Positioned(
      left: 12,
      right: 12,
      bottom: 12,
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
            decoration: BoxDecoration(
              color: const Color(0xFF0F172A).withValues(alpha: 0.88),
              borderRadius: BorderRadius.circular(20),
            ),
            child: const Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.gps_fixed_rounded,
                  size: 12,
                  color: Color(0xFF38BDF8),
                ),
                SizedBox(width: 5),
                Text(
                  'GPS Active • High Accuracy',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          const Spacer(),
          _MapCircleActionButton(
            icon: Icons.my_location_rounded,
            tooltip: 'Center on my GPS',
            onTap: () {
              _fitStandby();
              widget.onRefreshGps?.call();
            },
          ),
        ],
      ),
    );
  }
}

/// Full-screen interactive trip map that stays live-synchronized with
/// [driverControllerProvider], allowing the driver to scan QR codes, confirm
/// pickup/delivery, call Seller/Buyer, or launch external turn-by-turn
/// Google Maps navigation without ever leaving the map.
class DriverFullScreenTripMapPage extends ConsumerWidget {
  const DriverFullScreenTripMapPage({
    super.key,
    this.liveLat,
    this.liveLng,
    this.onRefreshGps,
    this.onConfirmStatusChange,
  });

  final double? liveLat;
  final double? liveLng;
  final VoidCallback? onRefreshGps;
  final Future<void> Function(String orderId, DriverDeliveryStatus nextStatus)?
      onConfirmStatusChange;

  String _shortOrderCode(String id) {
    final clean = id.replaceAll(RegExp(r'[^A-Za-z0-9]'), '').toUpperCase();
    final tail = clean.isEmpty
        ? '0000'
        : clean.substring(max(0, clean.length - 4));
    return '#A${tail.padLeft(4, '0')}';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final driverAsync = ref.watch(driverControllerProvider);
    final data = driverAsync.valueOrNull;
    final profile = data?.profile;
    final activeOrder = data?.activeOrder;

    if (profile == null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Live Trip Map')),
        body: const Center(child: Text('Driver profile unavailable.')),
      );
    }

    final isPickup = activeOrder?.isPickupPhase ?? false;
    final phaseColor = isPickup ? _pickupPrimary : _dropoffPrimary;
    final phaseSoft = isPickup ? _pickupSoft : _dropoffSoft;

    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DriverActiveTripMap(
              profile: profile,
              activeOrder: activeOrder,
              driverLat: liveLat ?? profile.currentLatitude,
              driverLng: liveLng ?? profile.currentLongitude,
              isFullScreen: true,
              onRefreshGps: onRefreshGps,
              onNavigationFailed: (msg) {
                if (context.mounted) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text(msg)),
                  );
                }
              },
            ),
          ),

          // Back button (top-left, sits cleanly beside HUD)
          Positioned(
            top: MediaQuery.of(context).padding.top + 10,
            left: 10,
            child: Material(
              color: Colors.white,
              shape: const CircleBorder(),
              elevation: 4,
              shadowColor: const Color(0x33000000),
              child: InkWell(
                customBorder: const CircleBorder(),
                onTap: () => Navigator.of(context).pop(),
                child: const Padding(
                  padding: EdgeInsets.all(10),
                  child: Icon(
                    Icons.arrow_back_rounded,
                    size: 20,
                    color: Color(0xFF0F172A),
                  ),
                ),
              ),
            ),
          ),

          // Persistent bottom action drawer in Full-Screen Trip Mode
          if (activeOrder != null)
            Positioned(
              left: 12,
              right: 12,
              bottom: MediaQuery.of(context).padding.bottom + 12,
              child: Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(
                    color: phaseColor.withValues(alpha: 0.35),
                    width: 1.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x280F172A),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: phaseSoft,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            'Order ${_shortOrderCode(activeOrder.id)}',
                            style: TextStyle(
                              fontWeight: FontWeight.w800,
                              fontSize: 12,
                              color: isPickup ? _pickupDark : _dropoffDark,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            isPickup
                                ? 'Collect from ${activeOrder.activeTargetName}'
                                : 'Deliver to ${activeOrder.activeTargetName}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13.5,
                              color: Color(0xFF0F172A),
                            ),
                          ),
                        ),
                        Text(
                          'LKR ${activeOrder.totalAmount.toStringAsFixed(0)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            fontSize: 13.5,
                            color: Color(0xFF0F172A),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            onPressed: activeOrder.hasActiveTargetCoords
                                ? () async {
                                    final ok = await DriverRouteService
                                        .openExternalNavigation(
                                      lat: activeOrder.activeTargetLat,
                                      lng: activeOrder.activeTargetLng,
                                      label: activeOrder.activeTargetName,
                                    );
                                    if (!ok && context.mounted) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        const SnackBar(
                                          content: Text(
                                            'Could not open Google Maps.',
                                          ),
                                        ),
                                      );
                                    }
                                  }
                                : null,
                            style: FilledButton.styleFrom(
                              backgroundColor: phaseColor,
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.directions_rounded,
                              size: 18,
                            ),
                            label: Text(
                              isPickup ? 'Navigate Seller' : 'Navigate Buyer',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ),
                        if ((activeOrder.activeTargetPhone ?? '')
                            .trim()
                            .isNotEmpty) ...[
                          const SizedBox(width: 8),
                          Material(
                            color: phaseSoft,
                            borderRadius: BorderRadius.circular(12),
                            child: InkWell(
                              borderRadius: BorderRadius.circular(12),
                              onTap: () => DriverRouteService.callPhoneNumber(
                                activeOrder.activeTargetPhone!,
                              ),
                              child: Padding(
                                padding: const EdgeInsets.all(11),
                                child: Icon(
                                  Icons.call_rounded,
                                  size: 20,
                                  color: phaseColor,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: FilledButton.icon(
                            style: FilledButton.styleFrom(
                              backgroundColor: const Color(0xFF0F172A),
                              padding: const EdgeInsets.symmetric(vertical: 11),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            icon: const Icon(
                              Icons.qr_code_scanner_rounded,
                              size: 18,
                            ),
                            label: Text(
                              isPickup
                                  ? 'Scan Seller Handover QR'
                                  : 'Scan Buyer Delivery QR',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                            onPressed: () async {
                              final ok = await OrderQrScannerSheet.show(
                                context,
                                stage: isPickup
                                    ? OrderQrStage.driverPickup
                                    : OrderQrStage.buyerDelivery,
                                orderId: activeOrder.id,
                                orderCodeHint: _shortOrderCode(activeOrder.id),
                              );
                              if (ok) {
                                await ref
                                    .read(driverControllerProvider.notifier)
                                    .refreshOrders();
                              }
                            },
                          ),
                        ),
                        if (onConfirmStatusChange != null) ...[
                          const SizedBox(width: 8),
                          OutlinedButton(
                            style: OutlinedButton.styleFrom(
                              foregroundColor: phaseColor,
                              side: BorderSide(
                                color: phaseColor.withValues(alpha: 0.45),
                              ),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                                vertical: 11,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                            ),
                            onPressed: () => onConfirmStatusChange!(
                              activeOrder.id,
                              isPickup
                                  ? DriverDeliveryStatus.pickedUp
                                  : DriverDeliveryStatus.delivered,
                            ),
                            child: Text(
                              isPickup ? 'Picked Up' : 'Delivered',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 12.5,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DriverLivePin extends StatelessWidget {
  const _DriverLivePin({required this.isTrip});

  final bool isTrip;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        width: isTrip ? 42 : 40,
        height: isTrip ? 42 : 40,
        decoration: BoxDecoration(
          color: _driverPinColor,
          shape: BoxShape.circle,
          border: Border.all(color: Colors.white, width: 3),
          boxShadow: [
            BoxShadow(
              color: _driverPinColor.withValues(alpha: 0.42),
              blurRadius: 12,
              spreadRadius: 3,
            ),
          ],
        ),
        child: const Icon(
          Icons.navigation_rounded,
          color: Colors.white,
          size: 20,
        ),
      ),
    );
  }
}

class _ActiveDestinationPin extends StatelessWidget {
  const _ActiveDestinationPin({
    required this.isPickup,
    required this.badgePrefix,
    required this.title,
    required this.color,
    required this.darkColor,
  });

  final bool isPickup;
  final String badgePrefix;
  final String title;
  final Color color;
  final Color darkColor;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        // Floating high-contrast pill label above pin
        Container(
          constraints: const BoxConstraints(maxWidth: 190),
          padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
          decoration: BoxDecoration(
            color: darkColor,
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: Colors.white, width: 1.5),
            boxShadow: const [
              BoxShadow(
                color: Color(0x33000000),
                blurRadius: 8,
                offset: Offset(0, 3),
              ),
            ],
          ),
          child: Text(
            '$badgePrefix • $title',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontWeight: FontWeight.w800,
              fontSize: 10.5,
              letterSpacing: 0.2,
            ),
          ),
        ),
        const SizedBox(height: 4),
        // High-visibility circular marker with white ring + glow
        Container(
          width: 42,
          height: 42,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 3),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.45),
                blurRadius: 12,
                spreadRadius: 2,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Icon(
            isPickup ? Icons.storefront_rounded : Icons.home_rounded,
            color: Colors.white,
            size: 21,
          ),
        ),
      ],
    );
  }
}

class _SecondaryDropoffPreviewPin extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.white.withValues(alpha: 0.92),
            borderRadius: BorderRadius.circular(999),
            border: Border.all(color: const Color(0xFFFDBA74)),
          ),
          child: const Text(
            'Next: Drop-off',
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              color: Color(0xFF9A3412),
            ),
          ),
        ),
        const SizedBox(height: 3),
        Container(
          width: 24,
          height: 24,
          decoration: BoxDecoration(
            color: _dropoffPrimary.withValues(alpha: 0.85),
            shape: BoxShape.circle,
            border: Border.all(color: Colors.white, width: 2),
          ),
          child: const Icon(
            Icons.flag_rounded,
            size: 12,
            color: Colors.white,
          ),
        ),
      ],
    );
  }
}

class _PhaseTransitionToast extends StatelessWidget {
  const _PhaseTransitionToast({
    required this.message,
    required this.accentColor,
  });

  final String message;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFF0F172A).withValues(alpha: 0.95),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accentColor, width: 1.5),
        boxShadow: const [
          BoxShadow(
            color: Color(0x33000000),
            blurRadius: 12,
            offset: Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle_rounded, size: 18, color: accentColor),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: 12.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MapCircleActionButton extends StatelessWidget {
  const _MapCircleActionButton({
    required this.icon,
    required this.tooltip,
    required this.onTap,
    this.color = const Color(0xFF0F172A),
  });

  final IconData icon;
  final String tooltip;
  final VoidCallback onTap;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: Material(
        color: Colors.white,
        shape: const CircleBorder(),
        elevation: 4,
        shadowColor: const Color(0x33000000),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Icon(icon, size: 20, color: color),
          ),
        ),
      ),
    );
  }
}
