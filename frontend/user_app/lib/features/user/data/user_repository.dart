import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class UserRepository {
  final Dio _dio = DioClient.instance;

  Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await _dio.get('/users/me');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<void> completeProfile({Map<String, dynamic>? data}) async {
    await _dio.put('/users/complete-profile', data: data ?? {});
  }
}
