import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../models/app_user.dart';

// Логин, сессияны қалпына келтіру және шығу күйлерін басқаратын Provider моделі.
// ChangeNotifier арқылы AuthGate пен профиль экрандары жаңартуды алады.
class AuthModel extends ChangeNotifier {
  // Репозиторийді инъекциялау тестте platform auth/storage плагинін қоспай ағынды тексеруге көмектеседі.
  AuthModel(this.repository);
  final AuthRepository repository;
  // user null болса session жоқ; loading true тұрғанда AuthGate әлі шешім қабылдамайды.
  AppUser? user;
  bool loading = true, submitting = false;
  String? error;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  // Сақталған demo сессияны асинхронды оқиды; loading аяқталғанша AuthGate Login көрсетпейді.
  Future<void> restore() async {
    // Startup-та бір рет шақырылып, repository-де сақталған demo user бар-жоғын оқиды.
    loading = true;
    _notify();
    try {
      user = await repository.getCurrentUser();
      if (_disposed) return;
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      _notify();
    }
  }

  // Repository-ге credentials береді, submitting күйін жаңартып, қатені экранға қайтарады.
  Future<bool> login(String email, String password) async {
    // Қатар басылған login-ды шектеп, ағымдағы қатені жаңа әрекет алдында тазалайды.
    if (submitting) return false;
    submitting = true;
    error = null;
    _notify();
    try {
      user = await repository.login(email, password);
      if (_disposed) return true;
      return true;
    } catch (e) {
      // Қате thrown күйде экранға кетпей, user-ге көрсету үшін model ішінде сақталады.
      error = e.toString();
      return false;
    } finally {
      submitting = false;
      _notify();
    }
  }

  // Repository-ден сәтті шыққан соң ағымдағы user мәнін босатып, интерфейске хабарлайды.
  Future<void> logout() async {
    // Сақтау қабаты токенді өшірмейінше user тазаланбайды; қате болса logout Future қате болып қалады.
    submitting = true;
    _notify();
    try {
      await repository.logout();
      if (_disposed) return;
      user = null;
    } finally {
      submitting = false;
      _notify();
    }
  }
}
