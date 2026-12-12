import '../models/app_user.dart';

// Экрандар қолданатын demo-аутентификация келісімі; бұл жобада серверлік auth іске қосылмаған.
abstract interface class AuthRepository {
  // Credentials тексерілген соң профиль қайтарады; бұл интерфейстің өзі растау саясатын анықтамайды.
  Future<AppUser> login(String email, String password);
  // Сақталған demo session болғанда user қайтарады, жарамды session болмаса null.
  Future<AppUser?> getCurrentUser();
  // Шығу семантикасын іске асырымға тапсырады; осы жобада demo token жойылады.
  Future<void> logout();
}

// Қате email не пароль берілген кезде auth қабаты қайтаратын қате.
class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}
