import '../models/app_user.dart';
import 'auth_repository.dart';
import 'auth_token_store.dart';

// Екі режимде де demonstration login тексеріп, demo токенді сақтау абстракциясына жазады.
class FakeAuthRepository implements AuthRepository {
  // AuthTokenStore-ға тәуелді болғандықтан бірдей код Secure Storage adapter-мен де, memory fake-пен де жұмыс істейді.
  FakeAuthRepository(this.store);
  final AuthTokenStore store;
  static const demoUser = AppUser(
    id: 'demo-hiker',
    name: 'Bekzat Aidarkhan',
    email: 'hiker@example.com',
  );
  @override
  // Тек demo тіркелгі деректерін қабылдайды; бұл нақты серверлік аутентификация емес.
  Future<AppUser> login(String email, String password) async {
    // Тек бекітілген demo identity рұқсат етіледі; серверге credentials жіберілмейді.
    if (email.trim().toLowerCase() != 'hiker@example.com' ||
        password != 'hike123') {
      throw const AuthException('Email or password is incorrect.');
    }
    // User күйін қайтармас бұрын токенді сақтайды, сонда бірден restart жасалса restore мүмкін.
    await store.write('fake-session-token');
    return demoUser;
  }

  @override
  // Қолданба іске қосылғанда дұрыс demo токен болса, демо пайдаланушыны қалпына келтіреді.
  // Token мәнін тексеру demo session-ның бар-жоғын шешеді; токеннің өзі профиль дерегі емес.
  Future<AppUser?> getCurrentUser() async =>
      await store.read() == 'fake-session-token' ? demoUser : null;
  @override
  // Шығу кезінде токенді өшіріп, келесі іске қосуда сессия қалпына келмеуін қамтамасыз етеді.
  Future<void> logout() => store.clear();
}
