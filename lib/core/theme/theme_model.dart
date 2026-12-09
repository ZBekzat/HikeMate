import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

abstract interface class ThemeSettings {
  Future<bool> readDark();
  Future<void> writeDark(bool value);
}

class PreferencesThemeSettings implements ThemeSettings {
  @override
  Future<bool> readDark() async =>
      (await SharedPreferences.getInstance()).getBool('darkMode') ?? false;
  @override
  Future<void> writeDark(bool value) async =>
      (await SharedPreferences.getInstance()).setBool('darkMode', value);
}

class ThemeModel extends ChangeNotifier {
  ThemeModel(this.settings);
  final ThemeSettings settings;
  bool dark = false;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    dark = await settings.readDark();
    _notify();
  }

  Future<void> setDark(bool value) async {
    dark = value;
    await settings.writeDark(value);
    _notify();
  }
}
