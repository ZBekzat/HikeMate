import 'package:flutter/foundation.dart';

import '../data/auth_repository.dart';
import '../models/app_user.dart';

class AuthModel extends ChangeNotifier {
  AuthModel(this.repository);
  final AuthRepository repository;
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

  Future<void> restore() async {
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

  Future<bool> login(String email, String password) async {
    if (submitting) return false;
    submitting = true;
    error = null;
    _notify();
    try {
      user = await repository.login(email, password);
      if (_disposed) return true;
      return true;
    } catch (e) {
      error = e.toString();
      return false;
    } finally {
      submitting = false;
      _notify();
    }
  }

  Future<void> logout() async {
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
