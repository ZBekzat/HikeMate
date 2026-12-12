import 'package:flutter/foundation.dart';

import '../data/weather_repository.dart';
import '../models/trail.dart';
import '../models/weather_forecast.dart';

// Ауа райын жүктеу, экран күйін жаңарту, кэштеу және қайталап сұрауды басқарады.
class TrailWeatherModel extends ChangeNotifier {
  // Сағат callback-ын сырттан беру cache мерзімін сынақта нақты басқаруға мүмкіндік береді.
  TrailWeatherModel(this.repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;
  final WeatherRepository repository;
  // Өндірісте жүйелік уақыт, ал сынақта бекітілген уақыт беріледі.
  final DateTime Function() _clock;
  // Бір координат үшін алынған болжам 20 минут бойы қайта пайдаланылады.
  static const cacheDuration = Duration(minutes: 20);
  // Cache модельдер арасында ортақ: экран қайта ашылса, жақында алынған болжам қайта пайдаланылады.
  static final Map<String, _CachedForecast> _cache = {};
  // Бір координатқа қатар басталған жүктемелер сол бір Future нәтижесін күтеді.
  final Map<String, Future<WeatherForecast>> _pending = {};
  Trail? _trail;
  WeatherForecast? forecast;
  String? error;
  bool loading = false;
  bool _disposed = false;
  int _generation = 0;
  // Бес ондыққа дейін дөңгелектеу GPS ұсақ ауытқуын бөлек орын сұрауы деп санамауға көмектеседі.
  String _key(Trail trail) =>
      '${trail.latitude.toStringAsFixed(5)},${trail.longitude.toStringAsFixed(5)}';

  // Бір координатқа қатар келген сұраулар ортақ Future-ді күтеді, сондықтан қайталама GET азаяды.
  // generation тек ең соңғы таңдалған орынның жауабын экранға қолдануға мүмкіндік береді.
  Future<void> load(Trail trail, {bool refresh = false}) async {
    // Жаңа орын таңдалған сайын generation өседі, сондықтан тек соңғы таңдау экранды жаңартады.
    _trail = trail;
    final generation = ++_generation;
    final key = _key(trail);
    final cached = _cache[key];
    // Жарамды Cache болса бірден көрсетеді; refresh=true ғана бұл қысқа жолды айналып өтеді.
    if (!refresh &&
        cached != null &&
        _clock().difference(cached.savedAt) < cacheDuration) {
      forecast = cached.forecast;
      error = null;
      loading = false;
      _notify();
      return;
    }
    loading = true;
    // Алдыңғы болжам болса экран оны сақтап, үстінен жүктеу күйін көрсете алады.
    error = null;
    _notify();
    try {
      final future =
          // Бір кілт күтіп тұрса қайталама GET бастамай, ортақ сұрауды қолданады.
          _pending[key] ??
          repository.getForecast(
            latitude: trail.latitude,
            longitude: trail.longitude,
          );
      _pending[key] = future;
      final value = await future;
      // Жауап қайтқанда уақыт белгісін бірге сақтау келесі оқудың 20 минуттық мерзімін есептейді.
      _pending.remove(key);
      _cache[key] = _CachedForecast(value, _clock());
      if (generation != _generation || _disposed) return;
      forecast = value;
      error = null;
    } catch (e) {
      // Қате мәтіні интерфейске беріледі, ал Retry нақты таңдалған орынмен қайта сұрайды.
      _pending.remove(key);
      if (generation != _generation || _disposed) return;
      error = e.toString();
    } finally {
      if (generation == _generation && !_disposed) {
        loading = false;
        _notify();
      }
    }
  }

  // Retry кэшті айналып өтіп, сақталған орынға жаңа болжам сұрауын жібереді.
  Future<void> retry() async {
    // Бөлек жаңа координат таңдауды талап етпей, соңғы сұралған Trail-ді қайта қолданады.
    final trail = _trail;
    if (trail != null) await load(trail, refresh: true);
  }

  Future<void> refresh() => retry();
  // Экран жабылып кеткеннен кейін ChangeNotifier шақыруын болдырмайды.
  void _notify() {
    // Dispose-тен кейін кешігіп келген Future listener-лерді шақырмауы керек.
    if (!_disposed) notifyListeners();
  }

  @override
  // Бұрын басталған жауаптар кейін келсе де күйді өзгерте алмауы үшін generation өседі.
  void dispose() {
    _disposed = true;
    _generation++;
    super.dispose();
  }
}

class _CachedForecast {
  const _CachedForecast(this.forecast, this.savedAt);
  final WeatherForecast forecast;
  final DateTime savedAt;
}
