import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class AuthRepository {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final Dio _dio = DioClient.instance;

  Future<Map<String, dynamic>> login(String email, String password) async {
    await _firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    final firebaseUser = _firebaseAuth.currentUser;
    if (firebaseUser == null) {
      throw Exception('Firebase login failed.');
    }

    // DioClient's AuthInterceptor attaches the cached ID token (`getIdToken(false)`)
    // and automatically retries once with `getIdToken(true)` on 401.
    final response = await _dio.get('/users/me');

    if (response.data is Map<String, dynamic>) {
      return response.data as Map<String, dynamic>;
    }
    if (response.data is Map) {
      return Map<String, dynamic>.from(response.data as Map);
    }

    throw Exception('Unexpected response format from /users/me.');
  }

  Future<void> register({
    required String name,
    required String phone,
    required String email,
    required String password,
  }) async {
    UserCredential credential;
    try {
      credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );
    } on FirebaseAuthException {
      rethrow; // Let the UI handle Firebase-specific errors
    }

    final user = credential.user;
    if (user == null) {
      throw Exception('Firebase user creation failed.');
    }

    // Force-refresh the token on brand-new user creation so the email claim is
    // populated immediately on Web/Mobile.
    String? token;
    try {
      token = await user.getIdToken(true);
    } catch (e) {
      // If token fetch fails, delete the newly created Firebase account
      // to avoid half-registered state
      await user.delete();
      throw Exception('Could not get authentication token. Please try again.');
    }
    if (token == null || token.isEmpty) {
      await user.delete();
      throw Exception('Could not get authentication token. Please try again.');
    }

    try {
      await _dio.post(
        '/users/register',
        data: {
          'name': name,
          'phone': phone,
          'country': 'Sri Lanka',
        },
        options: Options(headers: {'Authorization': 'Bearer $token'}),
      );
    } catch (e) {
      // Backend registration failed — roll back by deleting the Firebase account
      // so the user is not left in a broken half-registered state
      try {
        await user.delete();
      } catch (_) {
        // Best-effort rollback; ignore if delete fails
      }
      rethrow;
    }
  }
}
