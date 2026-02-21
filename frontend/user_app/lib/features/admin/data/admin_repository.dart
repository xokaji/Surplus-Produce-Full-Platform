import 'dart:convert';
import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class AdminRepository {
  final Dio _dio = DioClient.instance;

  Future<void> switchMode(String mode) async {
    await _dio.put(
      '/admin/switch-mode',
      data: jsonEncode(mode),
      options: Options(headers: {'Content-Type': 'application/json'}),
    );
  }
}
