import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenService {
  static final _storage = FlutterSecureStorage();
  static const _key = "auth_token";
  static const _lastLogoutModeKey = "last_logout_mode";
  static const _hasSellerStoreCreatedKey = "has_seller_store_created";

  static Future<void> saveToken(String token) async {
    await _storage.write(key: _key, value: token);
  }

  static Future<String?> getToken() async {
    return await _storage.read(key: _key);
  }

  static Future<void> clearToken() async {
    await _storage.delete(key: _key);
  }

  static Future<void> saveLastLogoutMode(
    String mode, {
    String? userKey,
  }) async {
    final normalizedMode = mode.trim().toLowerCase();
    if (userKey != null && userKey.trim().isNotEmpty) {
      await _storage.write(
        key: _scopedKey(_lastLogoutModeKey, userKey),
        value: normalizedMode,
      );
    }
    await _storage.write(key: _lastLogoutModeKey, value: normalizedMode);
  }

  static Future<String?> getLastLogoutMode({String? userKey}) async {
    if (userKey != null && userKey.trim().isNotEmpty) {
      final scoped = await _storage.read(
        key: _scopedKey(_lastLogoutModeKey, userKey),
      );
      if (scoped != null && scoped.trim().isNotEmpty) {
        return scoped.trim().toLowerCase();
      }
    }
    final fallback = await _storage.read(key: _lastLogoutModeKey);
    return fallback?.trim().toLowerCase();
  }

  static Future<void> saveHasSellerStoreCreated(
    bool value, {
    String? userKey,
  }) async {
    final serialized = value ? 'true' : 'false';

    // IMPORTANT: This flag must be scoped per user. Writing to a global key
    // causes cross-account leakage where one user's seller-store status affects
    // another user's onboarding.
    if (userKey != null && userKey.trim().isNotEmpty) {
      await _storage.write(
        key: _scopedKey(_hasSellerStoreCreatedKey, userKey),
        value: serialized,
      );
      return;
    }

    await _storage.write(key: _hasSellerStoreCreatedKey, value: serialized);
  }

  static Future<bool> getHasSellerStoreCreated({String? userKey}) async {
    if (userKey != null && userKey.trim().isNotEmpty) {
      final scopedValue = await _storage.read(
        key: _scopedKey(_hasSellerStoreCreatedKey, userKey),
      );
      return scopedValue == 'true';
    }

    final globalValue = await _storage.read(key: _hasSellerStoreCreatedKey);
    return globalValue == 'true';
  }

  static String _scopedKey(String baseKey, String? userKey) {
    if (userKey == null || userKey.trim().isEmpty) {
      return baseKey;
    }

    final normalized = userKey
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9_\-]'), '_');
    return '${baseKey}_$normalized';
  }
}
