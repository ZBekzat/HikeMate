import '../models/trail.dart';
import 'trail_repository.dart';

class FakeTrailRepository implements TrailRepository {
  FakeTrailRepository({this.delay = Duration.zero, this.failure});
  final Duration delay;
  final Object? failure;
  static const _names = [
    'Alpine Lake Loop',
    'Pine Ridge Traverse',
    'Cedar Valley Walk',
    'Eagle Pass Ascent',
    'Glacier View Path',
    'Meadow Creek Trail',
    'Stone Peak Route',
    'Wildflower Basin',
  ];
  static const _descriptions = [
    'A demo route winding through open alpine scenery and quiet woodland.',
    'A demo ridge walk with broad mountain views and a steady climb.',
    'A gentle demo valley route following a clear mountain creek.',
    'A challenging demo ascent across exposed high-country terrain.',
    'A demo out-and-back route toward a dramatic glacial viewpoint.',
    'A relaxed demo walk through meadows and spruce forest.',
    'A demanding demo route over rocky terrain to a high summit.',
    'A scenic demo loop crossing a seasonal wildflower basin.',
  ];
  static final List<Trail> demoTrails = List.generate(8, (i) {
    final lat = 42.9 + i * .012, lon = 77.0 + i * .01;
    return Trail(
      id: 'demo-${i + 1}',
      name: _names[i],
      description: _descriptions[i],
      latitude: lat,
      longitude: lon,
      geometry: [
        GeoPoint(lat, lon),
        GeoPoint(lat + .01, lon + .012),
        GeoPoint(lat + .018, lon + .004),
      ],
      distanceKm: 4.2 + i * 1.7,
      elevationGainM: 180 + i * 95,
      difficulty: ['Easy', 'Moderate', 'Moderate', 'Hard'][i % 4],
      network: 'Demo route classification',
      weather: const WeatherSummary(
        temperatureC: 12,
        precipitationProbability: 15,
        windSpeedKmh: 8,
      ),
    );
  });
  Future<void> _wait() async {
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (failure case final error?) throw error;
  }

  @override
  Future<List<Trail>> getTrails({String query = ''}) async {
    await _wait();
    final q = query.trim().toLowerCase();
    return demoTrails.where((t) => t.name.toLowerCase().contains(q)).toList();
  }

  @override
  Future<Trail?> getTrailById(String id) async {
    await _wait();
    for (final t in demoTrails) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  Future<WeatherSummary?> getWeather(String trailId) async {
    await _wait();
    final trail = await getTrailById(trailId);
    return trail?.weather;
  }
}
