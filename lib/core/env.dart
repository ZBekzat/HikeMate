abstract final class Env {
  static const String overpassHost = String.fromEnvironment(
    'OVERPASS_HOST',
    defaultValue: 'overpass-api.de',
  );

  static const String openMeteoHost = String.fromEnvironment(
    'WEATHER_API_HOST',
    defaultValue: 'api.open-meteo.com',
  );

  static const String tripsHost = String.fromEnvironment(
    'TRIPS_API_HOST',
    defaultValue: 'YOUR_PROJECT_ID.mockapi.io',
  );

  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  static const bool useFakes = bool.fromEnvironment(
    'USE_FAKES',
    defaultValue: true,
  );
}
