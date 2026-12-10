import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/weather_forecast.dart';
import 'weather_repository.dart';

class OpenMeteoWeatherRepository implements WeatherRepository {
  OpenMeteoWeatherRepository(this.apiClient, {DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;
  final ApiClient apiClient;
  final DateTime Function() _clock;

  @override
  Future<WeatherForecast> getForecast({
    required double latitude,
    required double longitude,
  }) async {
    final result = await apiClient.get(
      '/v1/forecast',
      query: {
        'latitude': '$latitude',
        'longitude': '$longitude',
        'current': 'temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,wind_speed_10m,wind_direction_10m,wind_gusts_10m',
        'hourly': 'temperature_2m,precipitation_probability,precipitation,weather_code,wind_speed_10m,wind_gusts_10m,snowfall',
        'daily': 'weather_code,temperature_2m_max,temperature_2m_min,precipitation_probability_max,wind_speed_10m_max,sunrise,sunset',
        'forecast_days': '3',
        'timezone': 'auto',
        'temperature_unit': 'celsius',
        'wind_speed_unit': 'kmh',
        'precipitation_unit': 'mm',
      },
    );
    if (result is! Map<String, Object?>) {
      throw const BadResponseException(
        'Open-Meteo returned an invalid forecast.',
      );
    }
    return WeatherForecast.fromJson(
      result,
      requestedLatitude: latitude,
      requestedLongitude: longitude,
      retrievedAt: _clock(),
    );
  }
}
