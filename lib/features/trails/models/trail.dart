import 'dart:math' as math;

// Географиялық нүкте ендік пен бойлықты сақтайды; карта осы мәндерді координат ретінде пайдаланады.
class GeoPoint {
  // Дайын ендік пен бойлықты алады; JSON-нан оқу кезінде олардың шегін тексеру қосымша орындалады.
  const GeoPoint(this.latitude, this.longitude);
  // Географиялық нүкте үшін latitude -90..90, longitude -180..180 аралығында болуы тиіс.
  final double latitude;
  final double longitude;
  // Сервер мен жергілікті сақтау танитын атаулармен координаттарды картаға айналдырады.
  Map<String, Object?> toJson() => {
    'latitude': latitude,
    'longitude': longitude,
  };
  // JSON типін тексеріп, жарамсыз координатты үнсіз көрсету орнына FormatException қайтарады.
  factory GeoPoint.fromJson(Map<String, Object?> json) {
    final latitude = _coordinate(json['latitude'], -90, 90);
    final longitude = _coordinate(json['longitude'], -180, 180);
    return GeoPoint(latitude, longitude);
  }
}

// Қысқаша болжамда ауа температурасы, жауын-шашын, жел және кодталған ауа райы сақталады.
class WeatherSummary {
  // Қысқа сапар деректерінде кей өлшем жоқ болуы мүмкін, сондықтан барлық болжам өрісі optional.
  const WeatherSummary({
    this.temperatureC,
    this.precipitationProbability,
    this.windSpeedKmh,
    this.weatherCode,
  });
  // Болжам мәндері жоқ кезде null болып, экран оларды бос белгі ретінде көрсете алады.
  final double? temperatureC;
  final int? precipitationProbability;
  final double? windSpeedKmh;
  final int? weatherCode;
  // Сапар JSON-ы шағын ауа райы түйіндемесін де сақтай алады.
  Map<String, Object?> toJson() => {
    'temperatureC': temperatureC,
    'precipitationProbability': precipitationProbability,
    'windSpeedKmh': windSpeedKmh,
    'weatherCode': weatherCode,
  };
  // JSON сан түрін int не double етіп берсе де, модельдегі өлшемдерге сәйкестендіреді.
  factory WeatherSummary.fromJson(Map<String, Object?> json) => WeatherSummary(
    temperatureC: (json['temperatureC'] as num?)?.toDouble(),
    precipitationProbability: (json['precipitationProbability'] as num?)
        ?.toInt(),
    windSpeedKmh: (json['windSpeedKmh'] as num?)?.toDouble(),
    weatherCode: (json['weatherCode'] as num?)?.toInt(),
  );
}

// Trail — каталогтағы орын не картадан алынған маршрут туралы негізгі деректер моделі.
// Ол атауды, санатты, координаттарды, өлшемдерді, ауа райын және OSM идентификаторын біріктіреді.
class Trail {
  // Каталогқа қажетті негізгі ақпарат міндетті; өлшемдер, тілдік атаулар мен OSM тегтері қосымша.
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
  // id fake каталогта тұрақты кілт, ал қашықтағы элементтерде OSM түрі мен нөмірін де кодтайды.
  final String id, name, category, description;
  // Бұл орынның маркер координаттары, маршрут сызығының барлық нүктелері емес.
  final double latitude, longitude;
  // Бір polyline форматы; бөлек сегменттер үшін төмендегі geometrySegments пайдаланылады.
  final List<GeoPoint> geometry;

  /// Real polyline segments. Separate lists are never connected artificially.
  // Әр ішкі тізім бөлек жол бөлігін білдіреді; аралықтағы карта дерегі белгісіз болуы мүмкін.
  final List<List<GeoPoint>>? _providedGeometrySegments;
  // Бөлек геометрия бөліктері бір сызыққа жалғанбайды; ескі бір сызықты дерек те қолдау табады.
  List<List<GeoPoint>> get geometrySegments =>
      _providedGeometrySegments ?? (geometry.isEmpty ? const [] : [geometry]);
  // Қашықтық пен өрлеу көзі маршрут басылымы не OSM болуы мүмкін, болмаған кезде null қалады.
  final double? distanceKm, elevationGainM;
  final String? difficulty, network;
  final WeatherSummary? weather;
  // Аударма атауларды модельде сақтап, іздеу нәтижесіне түсінікті атауларды енгізуге көмектеседі.
  final List<String> searchAliases;
  final String? routeContext;
  final String? osmType;
  final int? osmId;
  final String? nameRu, nameKk, altName, sacScale;

  // Толықтыру сұрауынан келген геометрияны қосып, іздеудегі бастапқы сипаттамаларды сақтайды.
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

  // Модельді API не жергілікті сақтау үшін JSON пішіміне түрлендіреді.
  // JSON-ға сегмент шекарасын да жазады; шекара жоғалса, араға жалған сызық сызылуы мүмкін.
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
  // JSON өрістерін тексеріп, координаттар мен маршрут бөліктерін қауіпсіз модельге айналдырады.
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
    // Каталог pin-дері маршрутсыз да жарамды, сондықтан жоқ geometry бос тізім ретінде қабылданады.
    final geometryJson = json['geometry'] as List<Object?>? ?? const [];
    final segmentsJson = json['geometrySegments'] as List<Object?>?;
    final distance = (json['distanceKm'] as num?)?.toDouble();
    final elevation = (json['elevationGainM'] as num?)?.toDouble();
    // Теріс, NaN не шексіз өлшемдерді қабылдамау экранға мағынасыз сипаттама шығудан қорғайды.
    if (distance != null && (!distance.isFinite || distance < 0)) {
      throw const FormatException('Trail distance must be non-negative.');
    }
    if (elevation != null && (!elevation.isFinite || elevation < 0)) {
      throw const FormatException('Trail elevation must be non-negative.');
    }
    // Қосымша weather объектісі дұрыс карта болмаса null қалады, негізгі Trail дерегі сақталады.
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
  // Бір геометрия тізбегіндегі көршілес нүктелердің арақашықтығын Haversine формуласымен есептейді.
  double get geometryLengthKm {
    var total = 0.0;
    // Кезектес нүктелердің арасы есептеледі; бір нүктелі не бос сызықтың ұзындығы нөл.
    for (var i = 1; i < geometry.length; i++) {
      final a = geometry[i - 1], b = geometry[i];
      final dLat = (b.latitude - a.latitude) * math.pi / 180;
      final dLon = (b.longitude - a.longitude) * math.pi / 180;
      // Haversine формуласындағы h сфералық координаттар арасындағы орталық бұрышты береді.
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

// Координат сан екенін, шекті емес мән еместігін және географиялық аралықта жатқанын тексереді.
double _coordinate(Object? value, double minimum, double maximum) {
  // Сан емес, NaN және Infinity мәндерін range салыстыруына жеткізбей тоқтатады.
  if (value is! num || !value.toDouble().isFinite) {
    throw const FormatException('Coordinate must be a finite number.');
  }
  final result = value.toDouble();
  // Шекті тексеру latitude/longitude орын ауысып кеткен секілді қателерді де анықтайды.
  if (result < minimum || result > maximum) {
    throw const FormatException('Coordinate is outside its valid range.');
  }
  return result;
}
