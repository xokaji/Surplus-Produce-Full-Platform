import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';
import '../domain/driver_models.dart';

class DriverRepository {
  DriverRepository({Dio? dio}) : _dio = dio ?? DioClient.instance;

  final Dio _dio;

  Future<void> apply({
    required DriverVehicleType vehicleType,
    required int vehicleYear,
    required String vehicleImageUrl,
    required String licenseNumber,
    required String nicFrontImageUrl,
    required String nicBackImageUrl,
    required String vehicleRegistrationNumber,
    required double latitude,
    required double longitude,
    double maxDeliveryRadiusKm = 5,
  }) async {
    await _dio.post(
      '/driver/apply',
      data: {
        'vehicleType': vehicleType.apiValue,
        'vehicleYear': vehicleYear,
        'vehicleImageUrl': vehicleImageUrl,
        'licenseNumber': licenseNumber,
        'nicFrontImageUrl': nicFrontImageUrl,
        'nicBackImageUrl': nicBackImageUrl,
        'vehicleRegistrationNumber': vehicleRegistrationNumber,
        'currentLatitude': latitude,
        'currentLongitude': longitude,
        'maxDeliveryRadiusKm': maxDeliveryRadiusKm,
      },
    );
  }

  Future<DriverProfile> resubmit({
    required DriverVehicleType vehicleType,
    required int vehicleYear,
    required String vehicleImageUrl,
    required String licenseNumber,
    required String nicFrontImageUrl,
    required String nicBackImageUrl,
    required String vehicleRegistrationNumber,
    required double latitude,
    required double longitude,
    double maxDeliveryRadiusKm = 5,
  }) async {
    final response = await _dio.put(
      '/driver/resubmit',
      data: {
        'vehicleType': vehicleType.apiValue,
        'vehicleYear': vehicleYear,
        'vehicleImageUrl': vehicleImageUrl,
        'licenseNumber': licenseNumber,
        'nicFrontImageUrl': nicFrontImageUrl,
        'nicBackImageUrl': nicBackImageUrl,
        'vehicleRegistrationNumber': vehicleRegistrationNumber,
        'currentLatitude': latitude,
        'currentLongitude': longitude,
        'maxDeliveryRadiusKm': maxDeliveryRadiusKm,
      },
    );
    return DriverProfile.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<DriverProfile> updateProfile({
    String? applicantName,
    String? applicantPhone,
    String? applicantProfileImageUrl,
    required DriverVehicleType vehicleType,
    required int vehicleYear,
    required String vehicleImageUrl,
    required String licenseNumber,
    required String vehicleRegistrationNumber,
    double? latitude,
    double? longitude,
    required double maxDeliveryRadiusKm,
  }) async {
    final response = await _dio.put(
      '/driver/profile',
      data: {
        if (applicantName != null && applicantName.trim().isNotEmpty)
          'applicantName': applicantName.trim(),
        if (applicantPhone != null && applicantPhone.trim().isNotEmpty)
          'applicantPhone': applicantPhone.trim(),
        if (applicantProfileImageUrl != null &&
            applicantProfileImageUrl.trim().isNotEmpty)
          'applicantProfileImageUrl': applicantProfileImageUrl.trim(),
        'vehicleType': vehicleType.apiValue,
        'vehicleYear': vehicleYear,
        'vehicleImageUrl': vehicleImageUrl.trim(),
        'licenseNumber': licenseNumber.trim(),
        'vehicleRegistrationNumber': vehicleRegistrationNumber.trim(),
        'currentLatitude': latitude,
        'currentLongitude': longitude,
        'maxDeliveryRadiusKm': maxDeliveryRadiusKm,
      },
    );
    return DriverProfile.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<DriverProfile?> getMeOrNull() async {
    try {
      final response = await _dio.get('/driver/me');
      if (response.data is Map) {
        return DriverProfile.fromJson(Map<String, dynamic>.from(response.data));
      }
      return null;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 400 || code == 404) {
        return null;
      }
      rethrow;
    }
  }

  Future<DriverProfile> updateLocation({
    required double latitude,
    required double longitude,
  }) async {
    final response = await _dio.put(
      '/driver/location',
      data: {
        'latitude': latitude,
        'longitude': longitude,
      },
    );
    return DriverProfile.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<DriverProfile> updateAvailability(bool isAvailable) async {
    final response = await _dio.put(
      '/driver/availability',
      data: {'isAvailable': isAvailable},
    );
    return DriverProfile.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<List<DriverOrder>> getMyOrders() async {
    try {
      final response = await _dio.get('/driver/orders');
      if (response.data is! List) return const [];
      return (response.data as List)
          .whereType<Map>()
          .map((row) => DriverOrder.fromJson(Map<String, dynamic>.from(row)))
          .toList();
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 400 || code == 404) {
        return const [];
      }
      rethrow;
    }
  }

  Future<DriverActiveDelivery?> getActiveDelivery() async {
    try {
      final response = await _dio.get('/driver/active-delivery');
      if (response.data is Map) {
        return DriverActiveDelivery.fromJson(
          Map<String, dynamic>.from(response.data as Map),
        );
      }
      return null;
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 400 || code == 404) {
        return null;
      }
      rethrow;
    }
  }

  Future<List<DeliveryRequestModel>> getPendingRequests() async {
    try {
      final response = await _dio.get('/driver/requests/pending');
      if (response.data is! List) return const [];
      return (response.data as List)
          .whereType<Map>()
          .map(
            (row) =>
                DeliveryRequestModel.fromJson(Map<String, dynamic>.from(row)),
          )
          .toList();
    } on DioException catch (e) {
      final code = e.response?.statusCode;
      if (code == 400 || code == 404) {
        return const [];
      }
      rethrow;
    }
  }

  Future<DriverOrder?> acceptRequest(String requestId) async {
    final response = await _dio.put('/driver/requests/$requestId/accept');
    if (response.data is Map) {
      return DriverOrder.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    }
    return null;
  }

  Future<DriverOrder?> updateOrderStatus({
    required String orderId,
    required DriverDeliveryStatus status,
  }) async {
    final response = await _dio.put(
      '/driver/update-status/$orderId',
      data: {'deliveryStatus': status.index},
    );
    if (response.data is Map) {
      return DriverOrder.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    }
    return null;
  }
}
