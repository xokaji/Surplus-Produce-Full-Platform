import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class SellerRepository {
  final Dio _dio = DioClient.instance;

  Future<void> createStore({
    required String storeName,
    required String storeDescription,
    required String businessPhone,
    required String businessAddress,
    required String city,
    required String country,
  }) async {
    await _dio.post(
      '/seller/create-store',
      data: {
        'storeName': storeName,
        'storeDescription': storeDescription,
        'businessPhone': businessPhone,
        'businessAddress': businessAddress,
        'city': city,
        'country': country,
      },
    );
  }
}
