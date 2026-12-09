import '../models/trail.dart';

abstract interface class TrailRepository {
  Future<List<Trail>> getTrails({String query = ''});
  Future<Trail?> getTrailById(String id);
  Future<WeatherSummary?> getWeather(String trailId);
}

class DataException implements Exception {
  const DataException(this.message);
  final String message;
  @override
  String toString() => message;
}
