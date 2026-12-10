import 'package:flutter/material.dart';

double? _number(Object? value) {
  if (value is! num) return null;
  final result = value.toDouble();
  return result.isFinite ? result : null;
}

int? _integer(Object? value) =>
    value is num && value.toDouble().isFinite ? value.toInt() : null;

DateTime? _date(Object? value) =>
    value is String ? DateTime.tryParse(value) : null;

Object? _at(Map<String, Object?> values, String key, int index) {
  final list = values[key];
  return list is List && index < list.length ? list[index] : null;
}

class CurrentWeather {
  const CurrentWeather({
    this.time,
    this.temperatureC,
    this.apparentTemperatureC,
    this.relativeHumidity,
    this.isDay,
    this.precipitationMm,
    this.weatherCode,
    this.windSpeedKmh,
    this.windDirectionDegrees,
    this.windGustsKmh,
  });
  final DateTime? time;
  final double? temperatureC,
      apparentTemperatureC,
      precipitationMm,
      windSpeedKmh,
      windDirectionDegrees,
      windGustsKmh;
  final int? relativeHumidity, weatherCode;
  final bool? isDay;
  factory CurrentWeather.fromJson(Map<String, Object?> json) => CurrentWeather(
    time: _date(json['time']),
    temperatureC: _number(json['temperature_2m']),
    apparentTemperatureC: _number(json['apparent_temperature']),
    relativeHumidity: _integer(json['relative_humidity_2m']),
    isDay: _integer(json['is_day']) == null
        ? null
        : _integer(json['is_day']) == 1,
    precipitationMm: _number(json['precipitation']),
    weatherCode: _integer(json['weather_code']),
    windSpeedKmh: _number(json['wind_speed_10m']),
    windDirectionDegrees: _number(json['wind_direction_10m']),
    windGustsKmh: _number(json['wind_gusts_10m']),
  );
}

class HourlyWeather {
  const HourlyWeather({
    this.time,
    this.temperatureC,
    this.precipitationProbability,
    this.precipitationMm,
    this.weatherCode,
    this.windSpeedKmh,
    this.windGustsKmh,
    this.snowfallCm,
  });
  final DateTime? time;
  final double? temperatureC,
      precipitationMm,
      windSpeedKmh,
      windGustsKmh,
      snowfallCm;
  final int? precipitationProbability, weatherCode;
}

class DailyWeather {
  const DailyWeather({
    this.date,
    this.weatherCode,
    this.temperatureMaxC,
    this.temperatureMinC,
    this.precipitationProbabilityMax,
    this.windSpeedMaxKmh,
    this.sunrise,
    this.sunset,
  });
  final DateTime? date, sunrise, sunset;
  final int? weatherCode, precipitationProbabilityMax;
  final double? temperatureMaxC, temperatureMinC, windSpeedMaxKmh;
}

class WeatherForecast {
  const WeatherForecast({
    required this.latitude,
    required this.longitude,
    this.elevationM,
    this.timezone,
    this.current,
    this.hourly = const [],
    this.daily = const [],
    required this.retrievedAt,
    this.isDemo = false,
  });
  final double latitude, longitude;
  final double? elevationM;
  final String? timezone;
  final CurrentWeather? current;
  final List<HourlyWeather> hourly;
  final List<DailyWeather> daily;
  final DateTime retrievedAt;
  final bool isDemo;

  factory WeatherForecast.fromJson(
    Map<String, Object?> json, {
    required double requestedLatitude,
    required double requestedLongitude,
    required DateTime retrievedAt,
    bool isDemo = false,
  }) {
    final currentJson = json['current'];
    final hourlyJson = json['hourly'];
    final dailyJson = json['daily'];
    final hourly = <HourlyWeather>[];
    if (hourlyJson is Map<String, Object?>) {
      final times = hourlyJson['time'];
      final count = times is List ? times.length : _longest(hourlyJson.values);
      for (var i = 0; i < count; i++) {
        hourly.add(
          HourlyWeather(
            time: _date(_at(hourlyJson, 'time', i)),
            temperatureC: _number(_at(hourlyJson, 'temperature_2m', i)),
            precipitationProbability: _integer(
              _at(hourlyJson, 'precipitation_probability', i),
            ),
            precipitationMm: _number(_at(hourlyJson, 'precipitation', i)),
            weatherCode: _integer(_at(hourlyJson, 'weather_code', i)),
            windSpeedKmh: _number(_at(hourlyJson, 'wind_speed_10m', i)),
            windGustsKmh: _number(_at(hourlyJson, 'wind_gusts_10m', i)),
            snowfallCm: _number(_at(hourlyJson, 'snowfall', i)),
          ),
        );
      }
    }
    final daily = <DailyWeather>[];
    if (dailyJson is Map<String, Object?>) {
      final times = dailyJson['time'];
      final count = times is List ? times.length : _longest(dailyJson.values);
      for (var i = 0; i < count; i++) {
        daily.add(
          DailyWeather(
            date: _date(_at(dailyJson, 'time', i)),
            weatherCode: _integer(_at(dailyJson, 'weather_code', i)),
            temperatureMaxC: _number(_at(dailyJson, 'temperature_2m_max', i)),
            temperatureMinC: _number(_at(dailyJson, 'temperature_2m_min', i)),
            precipitationProbabilityMax: _integer(
              _at(dailyJson, 'precipitation_probability_max', i),
            ),
            windSpeedMaxKmh: _number(_at(dailyJson, 'wind_speed_10m_max', i)),
            sunrise: _date(_at(dailyJson, 'sunrise', i)),
            sunset: _date(_at(dailyJson, 'sunset', i)),
          ),
        );
      }
    }
    final lat = _number(json['latitude']) ?? requestedLatitude;
    final lon = _number(json['longitude']) ?? requestedLongitude;
    return WeatherForecast(
      latitude: lat,
      longitude: lon,
      elevationM: _number(json['elevation']),
      timezone: json['timezone'] is String ? json['timezone'] as String : null,
      current: currentJson is Map<String, Object?>
          ? CurrentWeather.fromJson(currentJson)
          : null,
      hourly: List.unmodifiable(hourly),
      daily: List.unmodifiable(daily),
      retrievedAt: retrievedAt,
      isDemo: isDemo,
    );
  }
}

int _longest(Iterable<Object?> values) => values.whereType<List>().fold(
  0,
  (n, list) => list.length > n ? list.length : n,
);

abstract final class WeatherCode {
  static String description(int? code) => switch (code) {
    0 => 'Clear sky',
    1 => 'Mainly clear',
    2 => 'Partly cloudy',
    3 => 'Overcast',
    45 => 'Fog',
    48 => 'Depositing rime fog',
    51 => 'Light drizzle',
    53 => 'Moderate drizzle',
    55 => 'Dense drizzle',
    56 => 'Light freezing drizzle',
    57 => 'Dense freezing drizzle',
    61 => 'Slight rain',
    63 => 'Moderate rain',
    65 => 'Heavy rain',
    66 => 'Light freezing rain',
    67 => 'Heavy freezing rain',
    71 => 'Slight snowfall',
    73 => 'Moderate snowfall',
    75 => 'Heavy snowfall',
    77 => 'Snow grains',
    80 => 'Slight rain showers',
    81 => 'Moderate rain showers',
    82 => 'Violent rain showers',
    85 => 'Slight snow showers',
    86 => 'Heavy snow showers',
    95 => 'Thunderstorm',
    96 => 'Thunderstorm with slight hail',
    99 => 'Thunderstorm with heavy hail',
    _ => 'Unknown conditions',
  };
  static IconData icon(int? code, {bool? isDay}) => switch (code) {
    0 => isDay == false ? Icons.nightlight_round : Icons.wb_sunny_outlined,
    1 || 2 => Icons.cloud_queue,
    3 || 45 || 48 => Icons.cloud_outlined,
    51 ||
    53 ||
    55 ||
    56 ||
    57 ||
    61 ||
    63 ||
    65 ||
    66 ||
    67 ||
    80 ||
    81 ||
    82 => Icons.water_drop_outlined,
    71 || 73 || 75 || 77 || 85 || 86 => Icons.ac_unit,
    95 || 96 || 99 => Icons.thunderstorm_outlined,
    _ => Icons.help_outline,
  };
}
