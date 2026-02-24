import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class SellerRepository {
  final Dio _dio = DioClient.instance;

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
