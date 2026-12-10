import 'package:flutter/foundation.dart';

import '../data/weather_repository.dart';
import '../models/trail.dart';
import '../models/weather_forecast.dart';

class TrailWeatherModel extends ChangeNotifier {
  TrailWeatherModel(this.repository, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;
  final WeatherRepository repository;
  final DateTime Function() _clock;
  static const cacheDuration = Duration(minutes: 20);
  static final Map<String, _CachedForecast> _cache = {};
  final Map<String, Future<WeatherForecast>> _pending = {};
  Trail? _trail;
  WeatherForecast? forecast;
  String? error;
  bool loading = false;
  bool _disposed = false;
  int _generation = 0;
  String _key(Trail trail) =>
      '${trail.latitude.toStringAsFixed(5)},${trail.longitude.toStringAsFixed(5)}';

  Future<void> load(Trail trail, {bool refresh = false}) async {
    _trail = trail;
    final generation = ++_generation;
    final key = _key(trail);
    final cached = _cache[key];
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
    error = null;
    _notify();
    try {
      final future =
          _pending[key] ??
          repository.getForecast(
            latitude: trail.latitude,
            longitude: trail.longitude,
          );
      _pending[key] = future;
      final value = await future;
      _pending.remove(key);
      _cache[key] = _CachedForecast(value, _clock());
      if (generation != _generation || _disposed) return;
      forecast = value;
      error = null;
    } catch (e) {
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

  Future<void> retry() async {
    final trail = _trail;
    if (trail != null) await load(trail, refresh: true);
  }

  Future<void> refresh() => retry();
  void _notify() {
    if (!_disposed) notifyListeners();
  }

  @override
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
