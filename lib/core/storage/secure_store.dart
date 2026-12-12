import 'package:flutter_secure_storage/flutter_secure_storage.dart';

// Жүйелік Secure Storage плагинін шағын интерфейске орап, токенді оқуды/жазуды/жоюды орталықтандырады.
class SecureStore {
  // Конструкторға test double беруге болады, ал қалыпты қолданбада OS Secure Storage қолданылады.
  SecureStore([FlutterSecureStorage? storage])
    : _storage = storage ?? const FlutterSecureStorage();
  final FlutterSecureStorage _storage;
  // Flutter Secure Storage платформаның қорғалған сақтау API-ін пайдаланып, токенді асинхронды оқиды.
  Future<String?> readToken() => _storage.read(key: 'access_token');
  // Демонстрациялық сессия мәнін сақтау қабатына жазады; бұл серверлік authentication емес.
  Future<void> writeToken(String token) =>
      _storage.write(key: 'access_token', value: token);
  // Logout кезінде бұрын сақталған session мәнін өшіреді.
  Future<void> deleteToken() => _storage.delete(key: 'access_token');
}
