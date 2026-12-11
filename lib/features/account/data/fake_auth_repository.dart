import '../models/app_user.dart';
import 'auth_repository.dart';
import 'auth_token_store.dart';

class FakeAuthRepository implements AuthRepository {
  FakeAuthRepository(this.store);
  final AuthTokenStore store;
  static const demoUser = AppUser(
    id: 'demo-hiker',
    name: 'Bekzat Aidarkhan',
    email: 'hiker@example.com',
  );
  @override
  Future<AppUser> login(String email, String password) async {
    if (email.trim().toLowerCase() != 'hiker@example.com' ||
        password != 'hike123') {
      throw const AuthException('Email or password is incorrect.');
    }
    await store.write('fake-session-token');
    return demoUser;
  }

  @override
  Future<AppUser?> getCurrentUser() async =>
      await store.read() == 'fake-session-token' ? demoUser : null;
  @override
  Future<void> logout() => store.clear();
}
