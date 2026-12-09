import '../../../core/storage/secure_store.dart';

abstract interface class AuthTokenStore {
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Production adapter; fake-mode tests use [MemoryTokenStore].
class SecureAuthTokenStore implements AuthTokenStore {
  SecureAuthTokenStore(this._store);
  final SecureStore _store;
  @override
  Future<String?> read() => _store.readToken();
  @override
  Future<void> write(String token) => _store.writeToken(token);
  @override
  Future<void> clear() => _store.deleteToken();
}

class MemoryTokenStore implements AuthTokenStore {
  String? token;
  @override
  Future<String?> read() async => token;
  @override
  Future<void> write(String value) async {
    token = value;
  }

  @override
  Future<void> clear() async {
    token = null;
  }
}
