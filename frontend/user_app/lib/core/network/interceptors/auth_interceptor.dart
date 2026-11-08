import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../dio_client.dart';

class AuthInterceptor extends Interceptor {
  User? _safeCurrentUser() {
    try {
      return FirebaseAuth.instance.currentUser;
    } catch (_) {
      return null;
    }
  }

  @override
  void onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final user = _safeCurrentUser();

    if (user != null && !options.headers.containsKey('Authorization')) {
      try {
        // Use cached token (`false`) to avoid a forced Google OAuth network
        // roundtrip on every single API request.
        final token = await user.getIdToken(false);
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
      } catch (_) {
        // Proceed without token; 401 handler will refresh or sign out.
      }
    }

    handler.next(options);
  }

  @override
  void onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final statusCode = err.response?.statusCode;
    final requestOptions = err.requestOptions;

    if (statusCode == 401 && requestOptions.extra['_retried'] != true) {
      final user = _safeCurrentUser();
      if (user != null) {
        try {
          final refreshedToken = await user.getIdToken(true);
          if (refreshedToken != null && refreshedToken.isNotEmpty) {
            requestOptions.extra['_retried'] = true;
            requestOptions.headers['Authorization'] = 'Bearer $refreshedToken';
            final retryResponse = await DioClient.instance.fetch<dynamic>(
              requestOptions,
            );
            return handler.resolve(retryResponse);
          }
        } catch (retryError) {
          if (retryError is DioException &&
              retryError.response?.statusCode == 401) {
            try {
              await FirebaseAuth.instance.signOut();
            } catch (_) {}
            return handler.next(retryError);
          }
        }
      }
    }

    if (statusCode == 401) {
      try {
        await FirebaseAuth.instance.signOut();
      } catch (_) {}
    }

    handler.next(err);
  }
}
