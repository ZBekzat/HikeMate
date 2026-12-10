import '../models/weather_forecast.dart';

abstract interface class WeatherRepository {
  Future<WeatherForecast> getForecast({
    required double latitude,
    required double longitude,
  });
}
