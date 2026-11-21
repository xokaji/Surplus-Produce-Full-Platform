import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class SellerRepository {
  final Dio _dio = DioClient.instance;

  Future<Map<String, dynamic>> getMyStore() async {
    final response = await _dio.get('/seller/my-store');
    return Map<String, dynamic>.from(response.data as Map);
  }

  static bool isApprovedStatus(dynamic status) {
    if (status == null) return false;

    if (status is num) {
      return status.toInt() == 1;
    }

    if (status is String) {
      return status.trim().toLowerCase() == 'approved';
    }

    return false;
  }

  static bool extractIsApproved(Map<String, dynamic> store) {
    return isApprovedStatus(store['status']);
  }

  Future<Map<String, dynamic>> resubmitStore() async {
    final response = await _dio.put('/seller/my-store/resubmit');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> updateMyStore({
    required String storeName,
    String? storeLogoUrl,
    required String storeDescription,
    String? storeBannerImageUrl,
    required String phoneNumber,
    required String streetAddress,
    required String city,
    required String district,
    required String country,
    String? googleMapsPin,
    required int businessType,
    String? nicNumber,
    String? businessRegistration,
    bool foodSafetyAgreementAccepted = true,
  }) async {
    final response = await _dio.put(
      '/seller/my-store',
      data: {
        'storeName': storeName,
        'storeLogoUrl': storeLogoUrl,
        'storeDescription': storeDescription,
        'storeBannerImageUrl': storeBannerImageUrl,
        'phoneNumber': phoneNumber,
        'streetAddress': streetAddress,
        'city': city,
        'district': district,
        'country': country,
        'googleMapsPin': googleMapsPin,
        'businessType': businessType,
        'nicNumber': nicNumber,
        'businessRegistration': businessRegistration,
        'foodSafetyAgreementAccepted': foodSafetyAgreementAccepted,
      },
    );
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> createStore({
    required String storeName,
    String? storeLogoUrl,
    required String storeDescription,
    String? storeBannerImageUrl,
    required String phoneNumber,
    required String streetAddress,
    required String city,
    required String district,
    required String country,
    String? googleMapsPin,
    required int businessType,
    String? nicNumber,
    String? businessRegistration,
    required bool foodSafetyAgreementAccepted,
  }) async {
    await _dio.post(
      '/seller/create-store',
      data: {
        'storeName': storeName,
        'storeLogoUrl': storeLogoUrl,
        'storeDescription': storeDescription,
        'storeBannerImageUrl': storeBannerImageUrl,
        'phoneNumber': phoneNumber,
        'streetAddress': streetAddress,
        'city': city,
        'district': district,
        'country': country,
        'googleMapsPin': googleMapsPin,
        'businessType': businessType,
        'nicNumber': nicNumber,
        'businessRegistration': businessRegistration,
        'foodSafetyAgreementAccepted': foodSafetyAgreementAccepted,
      },
    );
  }
}
