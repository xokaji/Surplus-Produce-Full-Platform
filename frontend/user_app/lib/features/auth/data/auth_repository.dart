import 'package:firebase_auth/firebase_auth.dart';
import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class AuthRepository {
  final FirebaseAuth _firebaseAuth = FirebaseAuth.instance;
  final Dio _dio = DioClient.instance;

  Future<Map<String, dynamic>> login(
      String email,
      String password,
      ) async {

    // 1️⃣ Firebase login
    await _firebaseAuth.signInWithEmailAndPassword(
      email: email,
      password: password,
    );

    // 2️⃣ Call backend to sync & get DB user
    final response = await _dio.get("/users/me");

    return response.data;
  }
}