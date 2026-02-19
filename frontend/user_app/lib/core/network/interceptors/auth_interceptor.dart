import 'package:dio/dio.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AuthInterceptor extends Interceptor {
  @override
  void onRequest(
      RequestOptions options,
      RequestInterceptorHandler handler,
      ) async {

    final user = FirebaseAuth.instance.currentUser;

    if (user != null) {
      final token = await user.getIdToken(true); // force refresh
      options.headers['Authorization'] = 'Bearer $token';
    }

    handler.next(options);
  }

  @override
  void onError(
      DioException err,
      ErrorInterceptorHandler handler,
      ) {

    if (err.response?.statusCode == 401) {
      FirebaseAuth.instance.signOut();
    }

    handler.next(err);
  }
}