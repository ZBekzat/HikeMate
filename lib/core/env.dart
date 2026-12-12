// Compile-time баптаулары API мекенжайлары мен Fake/Mixed режимін бір жерден басқарады.
abstract final class Env {
  // String.fromEnvironment мәні build кезінде --dart-define арқылы беріледі; әдепкі host жергілікті конфигурацияға жарайды.
  static const String overpassHost = String.fromEnvironment(
    'OVERPASS_HOST',
    defaultValue: 'maps.vk.com',
  );

  static const String overpassPath = String.fromEnvironment(
    'OVERPASS_ENDPOINT_PATH',
    defaultValue: '/osm/tools/overpass/api/interpreter',
  );

  static const String openMeteoHost = String.fromEnvironment(
    'WEATHER_API_HOST',
    defaultValue: 'api.open-meteo.com',
  );

  static const String tripsHost = String.fromEnvironment(
    'TRIPS_API_HOST',
    defaultValue: '6b190268024dcaf4a4c1b699.mockapi.io',
  );

  static const String environment = String.fromEnvironment(
    'APP_ENV',
    defaultValue: 'development',
  );

  // USE_FAKES=true демо репозиторийлерді таңдайды, false Mixed Mode-қа өтеді.
  static const bool useFakes = bool.fromEnvironment(
    'USE_FAKES',
    defaultValue: true,
  );
}
