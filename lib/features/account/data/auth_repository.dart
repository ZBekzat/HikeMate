import '../models/app_user.dart';

abstract interface class AuthRepository {
  Future<AppUser> login(String email, String password);
  Future<AppUser?> getCurrentUser();
  Future<void> logout();
}

class AuthException implements Exception {
  const AuthException(this.message);
  final String message;
  @override
  String toString() => message;
}
