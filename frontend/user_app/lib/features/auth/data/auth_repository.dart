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

    final token = await firebaseUser.getIdToken(true);

    final response = await _dio.get(
      '/users/me',
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );

    if (response.data is Map<String, dynamic>) {
      return response.data as Map<String, dynamic>;
    }

    throw Exception('Unexpected response format from /users/me.');
  }

  Future<void> register({
    required String name,
    required String phone,
    required String country,
    required String email,
    required String password,
  }) async {
    final credential = await _firebaseAuth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );

    final user = credential.user;
    if (user == null) {
      throw Exception('Firebase user creation failed.');
    }

    final token = await user.getIdToken(true);

    await _dio.post(
      '/users/register',
      data: {
        'name': name,
        'phone': phone,
        'country': country,
      },
      options: Options(headers: {'Authorization': 'Bearer $token'}),
    );
  }
}
