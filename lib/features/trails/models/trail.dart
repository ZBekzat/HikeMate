import 'dart:math' as math;

class GeoPoint {
  const GeoPoint(this.latitude, this.longitude);
  final double latitude;
  final double longitude;
  Map<String, Object?> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
  };
  factory GeoPoint.fromJson(Map<String, Object?> json) {
    final latitude = _coordinate(json['latitude'], -90, 90);
    final longitude = _coordinate(json['longitude'], -180, 180);
    return GeoPoint(latitude, longitude);
  }
}

class WeatherSummary {
  const WeatherSummary({
    this.temperatureC,
    this.precipitationProbability,
    this.windSpeedKmh,
    this.weatherCode,
  });
  final double? temperatureC;
  final int? precipitationProbability;
  final double? windSpeedKmh;
  final int? weatherCode;
  Map<String, Object?> toJson() => {
    'temperatureC': temperatureC,
    'precipitationProbability': precipitationProbability,
    'windSpeedKmh': windSpeedKmh,
    'weatherCode': weatherCode,
  };
  factory WeatherSummary.fromJson(Map<String, Object?> json) => WeatherSummary(
    temperatureC: (json['temperatureC'] as num?)?.toDouble(),
    precipitationProbability: (json['precipitationProbability'] as num?)
        ?.toInt(),
    windSpeedKmh: (json['windSpeedKmh'] as num?)?.toDouble(),
    weatherCode: (json['weatherCode'] as num?)?.toInt(),
  );
}

class Trail {
  const Trail({
    required this.id,
    required this.name,
    required this.category,
    required this.description,
    required this.latitude,
    required this.longitude,
    this.geometry = const [],
    List<List<GeoPoint>>? geometrySegments,
    this.distanceKm,
    this.elevationGainM,
    this.difficulty,
    this.network,
    this.weather,
    this.searchAliases = const [],
    this.routeContext,
    this.osmType,
    this.osmId,
    this.nameRu,
    this.nameKk,
    this.altName,
    this.sacScale,
  }) : _providedGeometrySegments = geometrySegments;
  final String id, name, category, description;
  final double latitude, longitude;
  final List<GeoPoint> geometry;

  /// Real polyline segments. Separate lists are never connected artificially.
  final List<List<GeoPoint>>? _providedGeometrySegments;
  List<List<GeoPoint>> get geometrySegments =>
      _providedGeometrySegments ?? (geometry.isEmpty ? const [] : [geometry]);
  final double? distanceKm, elevationGainM;
  final String? difficulty, network;
  final WeatherSummary? weather;
  final List<String> searchAliases;
  final String? routeContext;
  final String? osmType;
  final int? osmId;
  final String? nameRu, nameKk, altName, sacScale;

  Trail copyWithGeometryFrom(Trail source) => Trail(
    id: id,
    name: name,
    category: category,
    description: description,
    latitude: latitude,
    longitude: longitude,
    geometry: source.geometry,
    geometrySegments: source.geometrySegments,
    distanceKm: distanceKm,
    elevationGainM: elevationGainM,
    difficulty: difficulty,
    network: network,
    weather: weather,
    searchAliases: searchAliases,
    routeContext: routeContext,
    osmType: osmType,
    osmId: osmId,
    nameRu: nameRu,
    nameKk: nameKk,
    altName: altName,
    sacScale: sacScale,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'name': name,
    'category': category,
    'description': description,
    'latitude': latitude,
    'longitude': longitude,
    'geometry': geometry.map((p) => p.toJson()).toList(),
    'geometrySegments': geometrySegments
        .map((segment) => segment.map((point) => point.toJson()).toList())
        .toList(),
    'distanceKm': distanceKm,
    'elevationGainM': elevationGainM,
    'difficulty': difficulty,
    'network': network,
    'weather': weather?.toJson(),
    'searchAliases': searchAliases,
    'routeContext': routeContext,
    'osmType': osmType,
    'osmId': osmId,
    'nameRu': nameRu,
    'nameKk': nameKk,
    'altName': altName,
    'sacScale': sacScale,
  };
  factory Trail.fromJson(Map<String, Object?> json) {
    final id = json['id'] as String?;
    final name = json['name'] as String?;
    final category = json['category'] as String?;
    if (id == null || id.isEmpty) {
      throw const FormatException('Missing trail id.');
    }
    if (name == null || name.isEmpty) {
      throw const FormatException('Missing trail name.');
    }
    if (category == null || category.isEmpty) {
      throw const FormatException('Missing trail category.');
    }
    final geometryJson = json['geometry'] as List<Object?>? ?? const [];
    final segmentsJson = json['geometrySegments'] as List<Object?>?;
    final distance = (json['distanceKm'] as num?)?.toDouble();
    final elevation = (json['elevationGainM'] as num?)?.toDouble();
    if (distance != null && (!distance.isFinite || distance < 0)) {
      throw const FormatException('Trail distance must be non-negative.');
    }
    if (elevation != null && (!elevation.isFinite || elevation < 0)) {
      throw const FormatException('Trail elevation must be non-negative.');
    }
    final weatherJson = json['weather'];
    return Trail(
      id: id,
      name: name,
      category: category,
      description: json['description'] as String? ?? '',
      latitude: _coordinate(json['latitude'], -90, 90),
      longitude: _coordinate(json['longitude'], -180, 180),
      geometry: geometryJson.map((point) {
        if (point is! Map<String, Object?>) {
          throw const FormatException('Invalid trail geometry point.');
        }
        return GeoPoint.fromJson(point);
      }).toList(),
      geometrySegments: segmentsJson
          ?.map((segment) {
            if (segment is! List<Object?>) {
              throw const FormatException('Invalid trail geometry segment.');
            }
            return segment
                .map((point) {
                  if (point is! Map<String, Object?>) {
                    throw const FormatException(
                      'Invalid trail geometry point.',
                    );
                  }
                  return GeoPoint.fromJson(point);
                })
                .toList(growable: false);
          })
          .toList(growable: false),
      distanceKm: distance,
      elevationGainM: elevation,
      difficulty: json['difficulty'] as String?,
      network: json['network'] as String?,
      weather: weatherJson is Map<String, Object?>
          ? WeatherSummary.fromJson(weatherJson)
          : null,
      searchAliases: (json['searchAliases'] as List<Object?>? ?? const [])
          .whereType<String>()
          .toList(growable: false),
      routeContext: json['routeContext'] as String?,
      osmType: json['osmType'] as String?,
      osmId: (json['osmId'] as num?)?.toInt(),
      nameRu: json['nameRu'] as String?,
      nameKk: json['nameKk'] as String?,
      altName: json['altName'] as String?,
      sacScale: json['sacScale'] as String?,
    );
  }
  double get geometryLengthKm {
    var total = 0.0;
    for (var i = 1; i < geometry.length; i++) {
      final a = geometry[i - 1], b = geometry[i];
      final dLat = (b.latitude - a.latitude) * math.pi / 180;
      final dLon = (b.longitude - a.longitude) * math.pi / 180;
      final h =
          math.sin(dLat / 2) * math.sin(dLat / 2) +
          math.cos(a.latitude * math.pi / 180) *
              math.cos(b.latitude * math.pi / 180) *
              math.sin(dLon / 2) *
              math.sin(dLon / 2);
      total += 6371 * 2 * math.atan2(math.sqrt(h), math.sqrt(1 - h));
    }
    return total;
  }
}

double _coordinate(Object? value, double minimum, double maximum) {
  if (value is! num || !value.toDouble().isFinite) {
    throw const FormatException('Coordinate must be a finite number.');
  }
  final result = value.toDouble();
  if (result < minimum || result > maximum) {
    throw const FormatException('Coordinate is outside its valid range.');
  }
  return result;
}
