import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

// Тақырып баптауын сақтау көзінен тәуелсіз оқуға және жазуға арналған келісім.
abstract interface class ThemeSettings {
  // Интерфейс модельді SharedPreferences плагинінен ажыратып, memory test implementation жасауға мүмкіндік береді.
  Future<bool> readDark();
  Future<void> writeDark(bool value);
}

// Қараңғы режим мәнін құрылғыдағы SharedPreferences ішіне сақтайды.
class PreferencesThemeSettings implements ThemeSettings {
  // Тұрақты кілт қолданбаны қайта ашқанда соңғы таңдалған режимді табуға көмектеседі.
  @override
  Future<bool> readDark() async =>
      (await SharedPreferences.getInstance()).getBool('darkMode') ?? false;
  @override
  Future<void> writeDark(bool value) async =>
      (await SharedPreferences.getInstance()).setBool('darkMode', value);
}

// Тақырып күйін Provider арқылы таратып, сақталған режим өзгергенде интерфейсті қайта салады.
class ThemeModel extends ChangeNotifier {
  // Сақтау адаптерін қабылдап, UI-ға ағымдағы қараңғы режим мәнін таратады.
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
    // Кешігіп аяқталған сақтау әрекетінен dispose соңында listener шақырмауды қамтамасыз етеді.
    if (!_disposed) notifyListeners();
  }

  // Қосымша ашылғанда SharedPreferences ішіндегі соңғы тақырып мәнін оқиды.
  Future<void> load() async {
    // Бірінші MaterialApp көрінісі үшін құрылғыдағы соңғы мәнді оқиды.
    dark = await settings.readDark();
    _notify();
  }

  // Қосқыш өзгергенде күйді жаңартып, жаңа таңдауды келесі іске қосуға сақтайды.
  Future<void> setDark(bool value) async {
    // Алдымен UI мәнін жаңартады, кейін сақтау аяқталғанда тыңдаушыларға қайта хабарлайды.
    dark = value;
    await settings.writeDark(value);
    _notify();
  }
}
