import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class UserRepository {
  final Dio _dio = DioClient.instance;

  Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await _dio.get('/users/me');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> completeProfile({
    required String addressLine1,
    required String city,
    required String country,
    required String postalCode,
  }) async {
    await _dio.put(
      '/users/complete-profile',
      data: {
        'addressLine1': addressLine1,
        'city': city,
        'country': country,
        'postalCode': postalCode,
      },
    );
  }
}
