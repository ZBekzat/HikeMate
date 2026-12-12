import 'dart:async';
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hike_mate/core/api/api_client.dart';
import 'package:hike_mate/core/api/api_exception.dart';
import 'package:hike_mate/core/storage/secure_store.dart';
import 'package:hike_mate/features/trails/data/open_meteo_weather_repository.dart';
import 'package:hike_mate/features/trails/data/weather_repository.dart';
import 'package:hike_mate/features/trails/models/trail.dart';
import 'package:hike_mate/features/trails/models/weather_forecast.dart';
import 'package:hike_mate/features/trails/state/trail_weather_model.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

final _body = <String, Object?>{
  // Бір fixture сервер жауабының current/hourly/daily бөлімдерін қайта қолдануға береді.
  'latitude': 43.14,
  'longitude': 77.00,
  'elevation': 2250,
  'timezone': 'Asia/Almaty',
  'current': {
    'time': '2026-12-10T12:00',
    'temperature_2m': -2.5,
    'relative_humidity_2m': 60,
    'apparent_temperature': -5.0,
    'is_day': 1,
    'precipitation': 0.2,
    'weather_code': 71,
    'wind_speed_10m': 12.0,
    'wind_direction_10m': 45,
    'wind_gusts_10m': 20,
  },
  'hourly': {
    'time': ['2026-12-10T13:00', '2026-12-10T14:00'],
    'temperature_2m': [-3, -4],
    'precipitation_probability': [20, 30],
    'precipitation': [0.1],
    'weather_code': [71, 73],
    'wind_speed_10m': [10, 11],
    'wind_gusts_10m': [16, 18],
    'snowfall': [0.3, 0.5],
  },
  'daily': {
    'time': ['2026-12-10', '2026-12-11'],
    'weather_code': [71, 73],
    'temperature_2m_max': [-1, -2],
    'temperature_2m_min': [-8, -9],
    'precipitation_probability_max': [40, 50],
    'wind_speed_10m_max': [15, 17],
    'sunrise': ['2026-12-10T08:00', '2026-12-11T08:00'],
    'sunset': ['2026-12-10T17:00', '2026-12-11T17:00'],
  },
};

class _MemorySecureStore extends SecureStore {
  // API test secure-storage platform channel-ін шақырмайды; token store орнына жадтағы stub қолданылады.
  String? token;
  @override
  Future<String?> readToken() async => token;
  @override
  Future<void> writeToken(String value) async => token = value;
  @override
  Future<void> deleteToken() async => token = null;
}

// MockClient сұранысты ұстап, жауапты толық бақылауға мүмкіндік береді; интернет талап етілмейді.
OpenMeteoWeatherRepository _repo(
  Future<http.Response> Function(http.Request) handler,
) => OpenMeteoWeatherRepository(
  ApiClient(
    MockClient(handler),
    host: 'api.open-meteo.test',
    secureStore: _MemorySecureStore(),
    timeout: const Duration(seconds: 1),
  ),
  clock: () => DateTime.utc(2026, 12, 10),
);

http.Response _json(Object value, [int status = 200]) => http.Response(
  jsonEncode(value),
  status,
  headers: const {'content-type': 'application/json'},
);

Trail _trail(double lat, double lon) => Trail(
  id: '$lat-$lon',
  name: 'Test',
  category: 'Peak',
  description: '',
  latitude: lat,
  longitude: lon,
);

class _FakeRepo implements WeatherRepository {
  // Санауыш пен Completer модельдің loading, retry және біріктірілген сұрауын детерминдік етеді.
  int calls = 0;
  Completer<WeatherForecast>? completer;
  Object? failure;
  @override
  Future<WeatherForecast> getForecast({
    required double latitude,
    required double longitude,
  }) {
    calls++;
    if (failure != null) return Future.error(failure!);
    return completer?.future ??
        Future.value(
          WeatherForecast(
            latitude: latitude,
            longitude: longitude,
            current: const CurrentWeather(temperatureC: 4),
            retrievedAt: DateTime.utc(2026, 12, 10),
          ),
        );
  }
}

class _RacingRepo implements WeatherRepository {
  // Екі координатқа бөлек Future беру stale response ретін әдейі өзгертеді.
  final first = Completer<WeatherForecast>();
  final second = Completer<WeatherForecast>();
  @override
  Future<WeatherForecast> getForecast({
    required double latitude,
    required double longitude,
  }) => latitude < 43.107 ? first.future : second.future;
}

void main() {
  // Алғашқы тесттер HTTP пішімін/жауап парсингін, дара тесттер error mapping пен WMO сәйкестігін тексереді.
  test('forecast request uses endpoint, coordinates, variables, timezone and units', () async {
    final repo = _repo((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/v1/forecast');
      final q = request.url.queryParameters;
      expect(q['latitude'], '43.14239');
      expect(q['longitude'], '77.00433');
      expect(
        q['current'],
        contains('temperature_2m,relative_humidity_2m,apparent_temperature'),
      );
      expect(q['hourly'], contains('precipitation_probability'));
      expect(q['hourly'], contains('snowfall'));
      expect(q['daily'], contains('sunrise,sunset'));
      expect(q['forecast_days'], '3');
      expect(q['timezone'], 'auto');
      expect(q['temperature_unit'], 'celsius');
      expect(q['wind_speed_unit'], 'kmh');
      expect(q['precipitation_unit'], 'mm');
      return _json(_body);
    });
    await repo.getForecast(latitude: 43.14239, longitude: 77.00433);
  });

  test('current, hourly and daily values parse into typed models', () async {
    final result = await _repo((_) async => _json(_body))
        .getForecast(latitude: 43.14, longitude: 77);
    expect(result.current?.temperatureC, -2.5);
    expect(result.current?.isDay, isTrue);
    expect(result.hourly, hasLength(2));
    expect(result.hourly[1].snowfallCm, .5);
    expect(result.daily, hasLength(2));
    expect(result.daily.first.temperatureMinC, -8);
    expect(result.daily.first.sunrise, isNotNull);
    expect(result.elevationM, 2250);
  });

  // Әр API бағаны бөлек ұзындықта келгенде parser бос орындарға null беріп, істемей қалмауы тиіс.
  test('missing variables and uneven arrays remain safely nullable', () async {
    final result = await _repo(
      (_) async => _json({
        'hourly': {
          'time': ['2026-12-10T13:00'],
          'temperature_2m': [],
        },
        'daily': {},
      }),
    ).getForecast(latitude: 43, longitude: 77);
    expect(result.current, isNull);
    expect(result.hourly, hasLength(1));
    expect(result.hourly.single.temperatureC, isNull);
    expect(result.hourly.single.precipitationMm, isNull);
    expect(result.daily, isEmpty);
  });

  test('non-finite weather values become null', () {
    final forecast = WeatherForecast.fromJson(
      {
        'current': {
          'temperature_2m': double.nan,
          'wind_speed_10m': double.infinity,
        },
      },
      requestedLatitude: 43,
      requestedLongitude: 77,
      retrievedAt: DateTime.utc(2026),
    );
    expect(forecast.current?.temperatureC, isNull);
    expect(forecast.current?.windSpeedKmh, isNull);
  });

  // Контент қате болса HTTP клиентінің домендік қатесі жоғарғы қабатқа беріледі.
  test('malformed JSON becomes BadResponseException', () async {
    await expectLater(
      _repo((_) async => http.Response('{bad', 200))
          .getForecast(latitude: 43, longitude: 77),
      throwsA(isA<BadResponseException>()),
    );
  });

  test('HTTP 429 is surfaced as RateLimitException', () async {
    await expectLater(
      _repo((_) async => _json({'error': 'busy'}, 429))
          .getForecast(latitude: 43, longitude: 77),
      throwsA(isA<RateLimitException>()),
    );
  });

  test('HTTP 500 preserves its status', () async {
    await expectLater(
      _repo((_) async => _json({'error': 'bad'}, 500))
          .getForecast(latitude: 43, longitude: 77),
      throwsA(
        isA<ServerException>().having((e) => e.statusCode, 'statusCode', 500),
      ),
    );
  });

  test('API error JSON reason is surfaced', () async {
    await expectLater(
      _repo((_) async => _json({'reason': 'invalid coordinates'}, 400))
          .getForecast(latitude: 43, longitude: 77),
      throwsA(
        isA<ValidationException>().having(
          (e) => e.message,
          'message',
          contains('invalid coordinates'),
        ),
      ),
    );
  });

  test('network error becomes NoConnectionException', () async {
    final repo = _repo((_) async => throw http.ClientException('offline'));
    await expectLater(
      repo.getForecast(latitude: 43, longitude: 77),
      throwsA(isA<NoConnectionException>()),
    );
  });

  // WMO кестесінің танылған кодының әрқайсысы қауіпсіз жазу мен белгіше қайтаратынын тексереді.
  final descriptions = <int, String>{
    0: 'Clear sky',
    1: 'Mainly clear',
    2: 'Partly cloudy',
    3: 'Overcast',
    45: 'Fog',
    48: 'Depositing rime fog',
    51: 'Light drizzle',
    53: 'Moderate drizzle',
    55: 'Dense drizzle',
    56: 'Light freezing drizzle',
    57: 'Dense freezing drizzle',
    61: 'Slight rain',
    63: 'Moderate rain',
    65: 'Heavy rain',
    66: 'Light freezing rain',
    67: 'Heavy freezing rain',
    71: 'Slight snowfall',
    73: 'Moderate snowfall',
    75: 'Heavy snowfall',
    77: 'Snow grains',
    80: 'Slight rain showers',
    81: 'Moderate rain showers',
    82: 'Violent rain showers',
    85: 'Slight snow showers',
    86: 'Heavy snow showers',
    95: 'Thunderstorm',
    96: 'Thunderstorm with slight hail',
    99: 'Thunderstorm with heavy hail',
  };
  descriptions.forEach(
    (code, description) =>
        test('WMO code $code has safe description and icon', () {
          expect(WeatherCode.description(code), description);
          expect(WeatherCode.icon(code), isNotNull);
        }),
  );
  test('unknown WMO code is safe', () {
    expect(WeatherCode.description(123), 'Unknown conditions');
    expect(WeatherCode.icon(123), isNotNull);
  });

  // Completer арқылы жауапты кідіртіп, ChangeNotifier моделінің loading-тен data-ға өтуін бақылайды.
  test('model exposes loading and successful state', () async {
    final repository = _FakeRepo()..completer = Completer<WeatherForecast>();
    final model = TrailWeatherModel(repository);
    final future = model.load(_trail(43.101, 77.101));
    expect(model.loading, isTrue);
    repository.completer!.complete(
      WeatherForecast(
        latitude: 43.101,
        longitude: 77.101,
        retrievedAt: DateTime.utc(2026),
      ),
    );
    await future;
    expect(model.loading, isFalse);
    expect(model.forecast, isNotNull);
    model.dispose();
  });

  test('model exposes failure and retry recovers', () async {
    final repository = _FakeRepo()..failure = Exception('offline');
    final model = TrailWeatherModel(repository);
    await model.load(_trail(43.102, 77.102));
    expect(model.error, contains('offline'));
    repository.failure = null;
    await model.retry();
    expect(model.error, isNull);
    expect(model.forecast, isNotNull);
    model.dispose();
  });

  // Бірдей орынға екі load бір API сұрауын бөлісуі керек.
  test('concurrent same destination requests are deduplicated', () async {
    final repository = _FakeRepo()..completer = Completer<WeatherForecast>();
    final model = TrailWeatherModel(repository);
    final trail = _trail(43.103, 77.103);
    final a = model.load(trail);
    final b = model.load(trail);
    expect(repository.calls, 1);
    repository.completer!.complete(
      WeatherForecast(
        latitude: trail.latitude,
        longitude: trail.longitude,
        retrievedAt: DateTime.utc(2026),
      ),
    );
    await Future.wait([a, b]);
    model.dispose();
  });

  // Модель instance-і қайта құрылса да статикалық 20 минуттық cache нәтижені сақтайды.
  test('successful response is cached for a second model', () async {
    final repository = _FakeRepo();
    final first = TrailWeatherModel(repository);
    final trail = _trail(43.104, 77.104);
    await first.load(trail);
    first.dispose();
    final second = TrailWeatherModel(repository);
    await second.load(trail);
    expect(repository.calls, 1);
    expect(second.forecast, isNotNull);
    second.dispose();
  });

  test('explicit refresh bypasses cache', () async {
    final repository = _FakeRepo();
    final model = TrailWeatherModel(repository);
    final trail = _trail(43.105, 77.105);
    await model.load(trail);
    await model.refresh();
    expect(repository.calls, 2);
    model.dispose();
  });

  // Жаңа таңдау бірінші аяқталған сценарийде ескі Future кейін келіп нәтижені ауыстырмауы тексеріледі.
  test('stale response does not overwrite newer selection', () async {
    final repository = _RacingRepo();
    final model = TrailWeatherModel(repository);
    final a = model.load(_trail(43.106, 77.106));
    final b = model.load(_trail(43.107, 77.107));
    repository.second.complete(
      WeatherForecast(
        latitude: 43.107,
        longitude: 77.107,
        retrievedAt: DateTime.utc(2026),
      ),
    );
    await b;
    repository.first.complete(
      WeatherForecast(
        latitude: 43.106,
        longitude: 77.106,
        retrievedAt: DateTime.utc(2026),
      ),
    );
    await a;
    expect(model.forecast?.latitude, 43.107);
    model.dispose();
  });

  test(
    'disposed model does not notify after asynchronous completion',
    () async {
      final repository = _FakeRepo()..completer = Completer<WeatherForecast>();
      final model = TrailWeatherModel(repository);
      var notifications = 0;
      model.addListener(() => notifications++);
      final future = model.load(_trail(43.108, 77.108));
      model.dispose();
      repository.completer!.complete(
        WeatherForecast(
          latitude: 43.108,
          longitude: 77.108,
          retrievedAt: DateTime.utc(2026),
        ),
      );
      await future;
      expect(notifications, 1);
    },
  );
}
