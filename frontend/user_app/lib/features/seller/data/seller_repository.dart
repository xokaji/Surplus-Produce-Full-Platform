import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class SellerRepository {
  final Dio _dio = DioClient.instance;

  Future<void> createStore({
    required String storeName,
    required String businessDetails,
  }) async {
    await _dio.post(
      '/seller/create-store',
      data: {
        'storeName': storeName,
        'businessDetails': businessDetails,
      },
    );
  }
}
