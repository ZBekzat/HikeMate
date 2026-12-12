import '../models/weather_forecast.dart';

// Ауа райы дерегінің ортақ келісімі: экран деректің Fake не live екенін білмейді.
abstract interface class WeatherRepository {
  // Ендік/бойлық міндетті, себебі әр маршрутқа болжам атаумен емес карта нүктесімен сұралады.
  Future<WeatherForecast> getForecast({
    required double latitude,
    required double longitude,
  });
}
