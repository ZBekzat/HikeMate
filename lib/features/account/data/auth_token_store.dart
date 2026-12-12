import '../../../core/storage/secure_store.dart';

// Auth қабаты токенді нақты сақтау тәсіліне тәуелді болмайтындай абстракция береді.
abstract interface class AuthTokenStore {
  // Токен оқу/жазу/тазалау операцияларын Future етеді, өйткені platform storage асинхронды.
  Future<String?> read();
  Future<void> write(String token);
  Future<void> clear();
}

/// Production adapter; fake-mode tests use [MemoryTokenStore].
// Қолданба құрамында токен әрекеттерін құрылғының Secure Storage қоймасына бағыттайды.
class SecureAuthTokenStore implements AuthTokenStore {
  // Production composition осы adapter-ді қолданады; нақты кілт пен plugin core қабатында тұрады.
  SecureAuthTokenStore(this._store);
  final SecureStore _store;
  @override
  Future<String?> read() => _store.readToken();
  @override
  Future<void> write(String token) => _store.writeToken(token);
  @override
  Future<void> clear() => _store.deleteToken();
}

// Unit және widget тесттерінде платформа плагинінсіз токенді жадта сақтайды.
class MemoryTokenStore implements AuthTokenStore {
  // Бір MemoryTokenStore-ды қайта құрылған модельдерге беру қолданба қайта ашылғанын сынақта имитациялайды.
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
