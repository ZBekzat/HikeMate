import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class SecureStore {
  SecureStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  Future<String?> readToken() => _storage.read(key: 'access_token');
  Future<void> writeToken(String token) =>
      _storage.write(key: 'access_token', value: token);
  Future<void> deleteToken() => _storage.delete(key: 'access_token');
}
