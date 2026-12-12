import '../models/trail.dart';

// Экрандар деректер көзіне тікелей тәуелді болмауы үшін каталог сұрауларын ортақ келісімге жинайды.
// Fake және Overpass репозиторийлері осы интерфейсті әртүрлі тәсілмен орындайды.
abstract interface class TrailRepository {
  // query бос болса бастапқы каталогты береді, мәтін болса сәйкестендірілген маршруттарды береді.
  Future<List<Trail>> getTrails({String query = ''});
  // Бір ID lookup detail геометриясын толықтыруға және trip бағытын табуға қолданылады.
  Future<Trail?> getTrailById(String id);
  Future<WeatherSummary?> getWeather(String trailId);
}

// Маршрут дерегін алу немесе өңдеу сәтсіз болғандағы түсінікті қатені сипаттайды.
class DataException implements Exception {
  const DataException(this.message);
  final String message;
  @override
  String toString() => message;
}
