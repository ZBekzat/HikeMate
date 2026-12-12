import '../models/weather_forecast.dart';
import 'weather_repository.dart';

// Желіні қолданбай, интерфейс пен сынақтарға белгіленген demo-болжам қайтарады.
class FakeWeatherRepository implements WeatherRepository {
  // Immutable іске асырым параметрлері жоқ, сондықтан const конструктор тесттерде оңай қолданылады.
  const FakeWeatherRepository();
  @override
  Future<WeatherForecast> getForecast({
    required double latitude,
    required double longitude,
  }) async => WeatherForecast(
    // Жауап әрқашан сұралған нүктенің координатын қайтарады, демо мәлімет басқа орынға байланбайды.
    latitude: latitude,
    longitude: longitude,
    elevationM: 2250,
    timezone: 'Asia/Almaty',
    retrievedAt: DateTime.now(),
    isDemo: true,
    current: const CurrentWeather(
      temperatureC: 12.0,
      apparentTemperatureC: 10.0,
      relativeHumidity: 48,
      isDay: true,
      precipitationMm: 0,
      weatherCode: 2,
      windSpeedKmh: 8,
      windDirectionDegrees: 45,
      windGustsKmh: 15,
    ),
    hourly: List.generate(
      8,
      (i) => HourlyWeather(
        time: DateTime.now().add(Duration(hours: i + 1)),
        temperatureC: 12 - i * .5,
        precipitationProbability: 10,
        precipitationMm: 0,
        weatherCode: 2,
        windSpeedKmh: 8,
        windGustsKmh: 14,
        snowfallCm: 0,
      ),
    ),
    daily: List.generate(
      3,
      (i) => DailyWeather(
        date: DateTime.now().add(Duration(days: i)),
        weatherCode: 2,
        temperatureMaxC: 14.0 - i,
        temperatureMinC: 5.0 - i,
        precipitationProbabilityMax: 15,
        windSpeedMaxKmh: 18,
      ),
    ),
  );
}
