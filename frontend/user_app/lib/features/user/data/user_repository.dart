import 'package:dio/dio.dart';
import '../../../core/network/dio_client.dart';

class UserRepository {
  final Dio _dio = DioClient.instance;

  Future<Map<String, dynamic>> getCurrentUser() async {
    final response = await _dio.get('/users/me');
    return Map<String, dynamic>.from(response.data as Map);
  }

  static bool extractProfileCompleted(Map<String, dynamic> user) {
    final value = _firstMatchingValue(user, const ['profileCompleted']);
    return _asBool(value) ?? false;
  }

  static bool extractHasSellerStore(Map<String, dynamic> user) {
    final explicit = _firstMatchingValue(user, const [
      'hasSellerStore',
      'hasStore',
      'sellerStoreExists',
      'hasSellerProfile',
      'hasSellerAccount',
    ]);

    final parsedExplicit = _asBool(explicit);
    if (parsedExplicit != null) return parsedExplicit;

    final nested = _firstMatchingValue(user, const [
      'seller',
      'sellerStore',
      'store',
    ]);
    if (nested is Map && nested.isNotEmpty) return true;

    final identifier = _firstMatchingValue(user, const [
      'sellerId',
      'sellerStoreId',
      'storeId',
    ]);
    if (identifier != null && identifier.toString().trim().isNotEmpty) {
      return true;
    }

    return false;
  }

  static String? extractUserStorageKey(Map<String, dynamic> user) {
    final raw = _firstMatchingValue(user, const [
      'id',
      'userId',
      'uid',
      'email',
    ]);
    if (raw == null) return null;
    final key = raw.toString().trim();
    if (key.isEmpty) return null;
    return key;
  }

  static dynamic _firstMatchingValue(
    Map<String, dynamic> user,
    List<String> keys,
  ) {
    final lowerKeyMap = <String, dynamic>{};
    for (final entry in user.entries) {
      lowerKeyMap[entry.key.toLowerCase()] = entry.value;
    }

    for (final key in keys) {
      final normalized = key.toLowerCase();
      if (lowerKeyMap.containsKey(normalized)) {
        return lowerKeyMap[normalized];
      }
    }
    return null;
  }

  static bool? _asBool(dynamic value) {
    if (value is bool) return value;
    if (value is num) return value != 0;
    if (value is String) {
      final normalized = value.trim().toLowerCase();
      if (normalized == 'true' || normalized == '1' || normalized == 'yes') {
        return true;
      }
      if (normalized == 'false' || normalized == '0' || normalized == 'no') {
        return false;
      }
    }
    return null;
  }

  Future<void> completeProfile({
    required String addressLine1,
    required String city,
    required String country,
    required String postalCode,
  }) async {
    await _dio.put(
      '/users/complete-profile',
      data: {
        'addressLine1': addressLine1,
        'city': city,
        'country': country,
        'postalCode': postalCode,
      },
    );
  }

  Future<Map<String, dynamic>> getProfile() async {
    final response = await _dio.get('/users/profile');
    return Map<String, dynamic>.from(response.data as Map);
  }

  Future<Map<String, dynamic>> updateProfile({
    required String name,
    required String email,
    required String phone,
    required String addressLine1,
    required String city,
    required String country,
    required String postalCode,
    String? profileImageUrl,
  }) async {
    final payload = <String, dynamic>{
      'name': name,
      'phone': phone,
      'addressLine1': addressLine1,
      'city': city,
      'country': country,
      'postalCode': postalCode,
      'profileImageUrl': profileImageUrl,
    };

    final trimmedEmail = email.trim();
    if (trimmedEmail.isNotEmpty) {
      payload['email'] = trimmedEmail;
    }

    final response = await _dio.put(
      '/users/profile',
      data: payload,
    );
    return Map<String, dynamic>.from(response.data as Map);
  }
}
