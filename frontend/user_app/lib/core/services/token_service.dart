import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenService {
  static final _storage = FlutterSecureStorage();
  static const _key = "auth_token";
  static const _lastLogoutModeKey = "last_logout_mode";

  static Future<void> saveToken(String token) async {
    await _storage.write(key: _key, value: token);
  }

  static Future<String?> getToken() async {
    return await _storage.read(key: _key);
  }

  static Future<void> clearToken() async {
    await _storage.delete(key: _key);
  }

  static Future<void> saveLastLogoutMode(String mode) async {
    await _storage.write(key: _lastLogoutModeKey, value: mode.toLowerCase());
  }

  static Future<String?> getLastLogoutMode() async {
    return await _storage.read(key: _lastLogoutModeKey);
  }
}
