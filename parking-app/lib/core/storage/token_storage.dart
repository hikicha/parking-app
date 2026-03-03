import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  static const _storage = FlutterSecureStorage();
  static const _tokenKey = 'auth_token';
  static const _roleKey = 'user_role';
  static const _nameKey = 'user_name';
  static const _locationKey = 'location_id';

  static Future<void> saveSession({
    required String token,
    required String role,
    required String name,
    int? locationId,
  }) async {
    await _storage.write(key: _tokenKey, value: token);
    await _storage.write(key: _roleKey, value: role);
    await _storage.write(key: _nameKey, value: name);
    if (locationId != null) {
      await _storage.write(key: _locationKey, value: locationId.toString());
    }
  }

  static Future<String?> getToken() => _storage.read(key: _tokenKey);
  static Future<String?> getRole() => _storage.read(key: _roleKey);
  static Future<String?> getName() => _storage.read(key: _nameKey);
  static Future<String?> getLocationId() => _storage.read(key: _locationKey);

  static Future<void> clearToken() async {
    await _storage.deleteAll();
  }
}
