import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

class DriverRouteResult {
  const DriverRouteResult({
    required this.points,
    required this.distanceKm,
    required this.durationMinutes,
    required this.isRoadRoute,
  });

  final List<LatLng> points;
  final double distanceKm;
  final int durationMinutes;
  final bool isRoadRoute;
}

class DriverRouteService {
  DriverRouteService({Dio? dio})
      : _dio = dio ??
            Dio(
              BaseOptions(
                connectTimeout: const Duration(seconds: 5),
                receiveTimeout: const Duration(seconds: 5),
                headers: const {
                  'User-Agent': 'SurplifyDriverApp/1.0',
                },
              ),
            );

  static final DriverRouteService instance = DriverRouteService();

  final Dio _dio;
  final Map<String, DriverRouteResult> _cache = <String, DriverRouteResult>{};

  static double haversineDistanceKm(LatLng a, LatLng b) {
    const earthRadiusKm = 6371.0;
    final dLat = _degToRad(b.latitude - a.latitude);
    final dLng = _degToRad(b.longitude - a.longitude);
    final sinLat = math.sin(dLat / 2);
    final sinLng = math.sin(dLng / 2);
    final h = sinLat * sinLat +
        math.cos(_degToRad(a.latitude)) *
            math.cos(_degToRad(b.latitude)) *
            sinLng *
            sinLng;
    final c = 2 * math.asin(math.min(1.0, math.sqrt(h)));
    return earthRadiusKm * c;
  }

  static int estimateMinutes(double distanceKm) {
    if (distanceKm <= 0.05) return 1;
    // Urban road detour factor (~1.25x Haversine) at ~26 km/h average
    return math.max(1, ((distanceKm * 1.25 / 26.0) * 60.0).ceil());
  }

  static DriverRouteResult straightLineFallback({
    required LatLng origin,
    required LatLng destination,
  }) {
    final km = haversineDistanceKm(origin, destination);
    return DriverRouteResult(
      points: <LatLng>[origin, destination],
      distanceKm: km,
      durationMinutes: estimateMinutes(km),
      isRoadRoute: false,
    );
  }

  String _cacheKey(LatLng origin, LatLng destination) {
    // 3 decimal places (~110m) avoids excessive OSRM calls during GPS jitter.
    return '${origin.latitude.toStringAsFixed(3)},${origin.longitude.toStringAsFixed(3)}'
        '->${destination.latitude.toStringAsFixed(3)},${destination.longitude.toStringAsFixed(3)}';
  }

  Future<DriverRouteResult> fetchRoute({
    required LatLng origin,
    required LatLng destination,
    bool skipNetwork = false,
  }) async {
    final fallback = straightLineFallback(
      origin: origin,
      destination: destination,
    );

    if (skipNetwork || fallback.distanceKm < 0.02) {
      return fallback;
    }

    final key = _cacheKey(origin, destination);
    final cached = _cache[key];
    if (cached != null) return cached;

    try {
      final url =
          'https://router.project-osrm.org/route/v1/driving/'
          '${origin.longitude},${origin.latitude};'
          '${destination.longitude},${destination.latitude}'
          '?overview=full&geometries=geojson';

      final response = await _dio.get<Map<String, dynamic>>(url);
      final data = response.data;
      if (data == null || data['code']?.toString().toLowerCase() != 'ok') {
        return fallback;
      }

      final routes = data['routes'];
      if (routes is! List || routes.isEmpty || routes.first is! Map) {
        return fallback;
      }

      final primary = Map<String, dynamic>.from(routes.first as Map);
      final geometry = primary['geometry'];
      final coords = (geometry is Map) ? geometry['coordinates'] : null;
      if (coords is! List || coords.length < 2) {
        return fallback;
      }

      final points = <LatLng>[];
      for (final rawCoord in coords) {
        if (rawCoord is List && rawCoord.length >= 2) {
          final lng = (rawCoord[0] as num?)?.toDouble();
          final lat = (rawCoord[1] as num?)?.toDouble();
          if (lat != null && lng != null) {
            points.add(LatLng(lat, lng));
          }
        }
      }

      if (points.length < 2) return fallback;

      final distanceMeters = (primary['distance'] as num?)?.toDouble();
      final durationSeconds = (primary['duration'] as num?)?.toDouble();
      final distanceKm = distanceMeters != null
          ? distanceMeters / 1000.0
          : fallback.distanceKm;
      final durationMinutes = durationSeconds != null
          ? math.max(1, (durationSeconds / 60.0).ceil())
          : estimateMinutes(distanceKm);

      final result = DriverRouteResult(
        points: points,
        distanceKm: distanceKm,
        durationMinutes: durationMinutes,
        isRoadRoute: true,
      );

      if (_cache.length > 32) {
        _cache.clear();
      }
      _cache[key] = result;
      return result;
    } catch (_) {
      return fallback;
    }
  }

  /// Launches Google Maps turn-by-turn navigation directly to the active target.
  static Future<bool> openExternalNavigation({
    required double lat,
    required double lng,
    String? label,
  }) async {
    final googleMapsUri = Uri.parse(
      'https://www.google.com/maps/dir/?api=1&destination=$lat,$lng&travelmode=driving',
    );
    try {
      final launched = await launchUrl(
        googleMapsUri,
        mode: LaunchMode.externalApplication,
      );
      if (launched) return true;
    } catch (_) {
      // Fallback to geo: URI below
    }

    final encodedLabel = (label ?? '').trim().isNotEmpty
        ? '(${Uri.encodeComponent(label!.trim())})'
        : '';
    final geoUri = Uri.parse('geo:$lat,$lng?q=$lat,$lng$encodedLabel');
    try {
      return await launchUrl(geoUri, mode: LaunchMode.externalApplication);
    } catch (_) {
      return false;
    }
  }

  /// Dials Seller or Buyer directly using the device dialer.
  static Future<bool> callPhoneNumber(String phone) async {
    final cleaned = phone.replaceAll(RegExp(r'[^0-9+]'), '');
    if (cleaned.isEmpty) return false;
    final telUri = Uri(scheme: 'tel', path: cleaned);
    try {
      return await launchUrl(telUri);
    } catch (_) {
      return false;
    }
  }

  static double _degToRad(double deg) => deg * (math.pi / 180.0);
}
