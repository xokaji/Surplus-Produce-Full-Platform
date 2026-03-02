import 'package:dio/dio.dart';
import 'interceptors/auth_interceptor.dart';

class DioClient {
  static const String _defaultApiBaseUrl = "http://192.168.1.36:5200/api";
  static const String apiBaseUrl = String.fromEnvironment(
    "API_BASE_URL",
    defaultValue: _defaultApiBaseUrl,
  );

  static String get serverAddress {
    final uri = Uri.parse(apiBaseUrl);
    return uri.hasPort ? "${uri.host}:${uri.port}" : uri.host;
  }

  static final Dio _dio = Dio(
    BaseOptions(
      baseUrl: apiBaseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
    ),
  )..interceptors.add(AuthInterceptor());

  static Dio get instance {
    return _dio;
  }
}
