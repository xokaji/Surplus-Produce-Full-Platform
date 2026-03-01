import 'package:dio/dio.dart';
import 'interceptors/auth_interceptor.dart';

class DioClient {
  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: "http://192.168.1.36:5200/api",
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  )..interceptors.add(AuthInterceptor());

  static Dio get instance {
    return _dio;
  }
}
