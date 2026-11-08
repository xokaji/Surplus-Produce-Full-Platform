import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'interceptors/auth_interceptor.dart';

class DioClient {
  static const String _defaultApiBaseUrl = "https://api.surplify.dpdns.org/api";
  static const String _envApiBaseUrl = String.fromEnvironment("API_BASE_URL");

  static String _resolveApiBaseUrl() {
    if (_envApiBaseUrl.isNotEmpty) {
      return _envApiBaseUrl;
    }

    if (kIsWeb) {
      final host = Uri.base.host;
      if (host.isNotEmpty) {
        return "https://api.surplify.dpdns.org/api";
      }
    }

    return _defaultApiBaseUrl;
  }

  static final String apiBaseUrl = _resolveApiBaseUrl();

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
