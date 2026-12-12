import 'dart:async';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/env.dart';
import '../models/trail.dart';
import 'fake_trail_repository.dart';
import 'trail_repository.dart';

// Mixed Mode-та маршруттарды OpenStreetMap деректерінен іздейтін Repository Pattern іске асырылымы.
// Экран API сұрауын құрмайды: ол осы репозиторий интерфейсін ғана шақырады.
class OverpassTrailRepository implements TrailRepository {
  // Constructor client-ті DI арқылы алады, ал catalogue immutable көшірме болып осы іске асырымға бекітіледі.
  OverpassTrailRepository(
    this.client, {
    List<Trail> curatedDestinations = FakeTrailRepository.destinations,
    this.endpointPath = Env.overpassPath,
  }) : curatedDestinations = List.unmodifiable(curatedDestinations);

  // Жалпы HTTP саясатын ApiClient орындайды; бұл класс тек Overpass сұрауын/жауабын біледі.
  final ApiClient client;
  final List<Trail> curatedDestinations;
  final String endpointPath;
  // Қоғамдық Overpass серверіне параллель қысым түсірмеу үшін кезек бастапқыда бос Future болады.
  Future<void> _requestQueue = Future<void>.value();

  static const _minLatitude = 42.95;
  static const _minLongitude = 76.80;
  static const _maxLatitude = 43.25;
  static const _maxLongitude = 77.25;
  // Еркін сұрауға шағын орталық аймақ беріледі; толық Алматымен бір үлкен сұрау жасалмайды.
  static const _generalSearchBbox = '(43.06,76.97,43.14,77.07)';
  static const _destinationHalfHeight = 0.04;
  static const _destinationHalfWidth = 0.06;
  static const _routeRegex = r'^(hiking|foot)$';
  static const _highwayRegex = r'^(path|footway|track|steps)$';
  static const _nameKeysRegex = r'^(name(:en|:ru|:kk)?|alt_name)$';
  static const _maxResults = 50;
  static const _requestHeaders = {
    'User-Agent': 'HikeMate/1.0 (+https://github.com/ZBekzat/HikeMate)',
  };

  // Басқару таңбаларын алып, ұзын мәтінді шектейді; бұл сұрау сүзгісін қауіпсіз етеді.
  static String normalizeSearchQuery(String query) {
    // Басқару таңбалары мен артық бос орындарды тазарту QL жолының құрылымына араласуды азайтады.
    final normalized = query
        .replaceAll(RegExp(r'[\x00-\x1f\x7f]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    return normalized.length > 80 ? normalized.substring(0, 80) : normalized;
  }

  static String? canonicalSearchTerm(
    String query, {
    List<Trail> destinations = FakeTrailRepository.destinations,
  }) {
    // Қысқа alias-терді де curated орынның негізгі ағылшынша атына келтіреді.
    return matchingDestination(query, destinations: destinations)?.name;
  }

  // Іздеу мәтінін тоғыз орынның негізгі, аударылған және балама атауларымен салыстырады.
  static Trail? matchingDestination(
    String query, {
    List<Trail> destinations = FakeTrailRepository.destinations,
  }) {
    final needle = _normalizeName(query);
    // Бір-екі әріп тым көп false-positive береді; мұндай мәтін destination деп қабылданбайды.
    if (needle.length < 3) return null;
    for (final trail in destinations) {
      // Әр тілдегі және балама атаулардың бос орын/тыныс белгі айырмасын елемей салыстырады.
      final names = _searchNames(trail).map(_normalizeName);
      if (names.any((name) => name == needle || name.contains(needle))) {
        return trail;
      }
    }
    return null;
  }

  // Overpass QL сүзгісін, атауларды және шағын шектелген bounding box аймағын құрастырады.
  // route relation — жаяу бағыттың жинағы; way — картадағы жеке жол бөлігі болуы мүмкін.
  static String buildQuery(
    String query, {
    List<Trail> destinations = FakeTrailRepository.destinations,
    Trail? destination,
    String? boundingBox,
  }) {
    // Сұрауды қайта қалыпқа келтіру әдіс тікелей тесттен шақырылса да бірдей қауіпсіздік береді.
    final normalized = normalizeSearchQuery(query);
    final matched =
        destination ??
        matchingDestination(normalized, destinations: destinations);
    // Анықталған destination болса, QL фильтріне барлық атау нұсқасы қосылады.
    final searchTerms = <String>{
      if (normalized.isNotEmpty) normalized,
      if (matched != null) ..._searchNames(matched),
    };
    final valueRegex = searchTerms.isEmpty
        ? '.'
        : searchTerms.map(_overpassRegexLiteral).join('|');
    // Regex сүзгісі тек name/name:xx/alt_name тегтерін қарайды, бос сұрау болса өрнек кеңейеді.
    final nameFilter =
        '[~"$_nameKeysRegex"~"$valueRegex"${searchTerms.isEmpty ? '' : ',i'}]';
    final bbox =
        boundingBox ??
        (matched == null ? _generalSearchBbox : _destinationBbox(matched));

    // Relation жаяу маршрутты төлқұжаттайды, way болса жеке жүруге жарамды карта жолын береді.
    return '''[out:json][timeout:25];
(
  relation["type"="route"]["route"~"$_routeRegex"]$nameFilter$bbox;
  way["highway"~"$_highwayRegex"]$nameFilter$bbox;
);
out body geom center $_maxResults;''';
  }

  static String _normalizeName(String value) => value
      .trim()
      .toLowerCase()
      .replaceAll(RegExp(r'[^\p{L}\p{N}]', unicode: true), '');

  // Қайталанған атаулар жиынтықтан алынып, QL regex-ке ықшам тізіммен беріледі.
  static List<String> _searchNames(Trail trail) => <String>{
    trail.name,
    if (trail.nameRu != null) trail.nameRu!,
    if (trail.nameKk != null) trail.nameKk!,
    if (trail.altName != null) trail.altName!,
    ...trail.searchAliases,
  }.toList(growable: false);

  // Белгілі орын координаттарының айналасына шағын іздеу аймағын жасап, Алматы шекарасымен шектейді.
  static String _destinationBbox(Trail trail) {
    // Нақты curated координатқа жарты ен/бойлық радиус қосып, әр шетін рұқсат етілген аймаққа қысады.
    final south = (trail.latitude - _destinationHalfHeight).clamp(
      _minLatitude,
      _maxLatitude,
    );
    final north = (trail.latitude + _destinationHalfHeight).clamp(
      _minLatitude,
      _maxLatitude,
    );
    final west = (trail.longitude - _destinationHalfWidth).clamp(
      _minLongitude,
      _maxLongitude,
    );
    final east = (trail.longitude + _destinationHalfWidth).clamp(
      _minLongitude,
      _maxLongitude,
    );
    return '(${south.toStringAsFixed(5)},${west.toStringAsFixed(5)},'
        '${north.toStringAsFixed(5)},${east.toStringAsFixed(5)})';
  }

  // Пайдаланушы мәтініндегі regex таңбаларын экранирлейді, сонда ол сүзгінің құрылымын өзгертпейді.
  static String _overpassRegexLiteral(String value) {
    const regexMetaCharacters = r'\.^$*+?()[]{}|';
    final regex = StringBuffer();
    // Rune бойынша оқу кирилл және басқа Unicode атауларды UTF-16 бөліктеріне бөлмейді.
    for (final rune in value.runes) {
      final character = String.fromCharCode(rune);
      if (regexMetaCharacters.contains(character)) regex.write(r'\');
      regex.write(character);
    }
    return regex.toString().replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  }

  @override
  // Бос сұрауда curated каталогты бірден қайтарады; іздеуде QL мәтінін form түріндегі POST арқылы жібереді.
  Future<List<Trail>> getTrails({String query = ''}) async {
    final normalized = normalizeSearchQuery(query);
    // Бастапқы күйде тоғыз curated орын дереу беріледі және Overpass шақырылмайды.
    if (normalized.isEmpty) return curatedDestinations;
    final destination = matchingDestination(
      normalized,
      destinations: curatedDestinations,
    );
    // Бір ғана bounded сұрау жіберіледі; form POST ұзын QL мәтінін URL ұзындығына байламайды.
    final response = await _serialized(
      () => client.postForm(endpointPath, {
        'data': buildQuery(
          normalized,
          destinations: curatedDestinations,
          destination: destination,
        ),
      }, extraHeaders: _requestHeaders),
    );
    final remote = _parseResponse(response);
    final curated = curatedDestinations.where((trail) {
      // Желі істемесе де сәйкес дайын орын remote нәтижелерімен бірге көрінеді.
      final needle = _normalizeName(normalized);
      return _searchNames(trail)
          .any((name) => _normalizeName(name).contains(needle));
    });
    final result = <Trail>[...curated];
    final seenOsmIds = <String>{};
    for (final trail in remote) {
      if (seenOsmIds.add(trail.id)) result.add(trail);
    }
    return result;
  }

  @override
  // OSM way/relation идентификаторы бойынша нақты элементті сұрап, оның шынайы геометриясын қайтарады.
  Future<Trail?> getTrailById(String id) async {
    for (final trail in curatedDestinations) {
      if (trail.id == id) return trail;
    }
    final match = RegExp(r'^osm:(relation|way):(\d+)$').firstMatch(id);
    // Curated ID-ді API-ге жібермейді; тек нақты OSM way/relation ID форматында lookup жасайды.
    if (match == null) return null;
    final type = match.group(1)!;
    final osmId = int.parse(match.group(2)!);
    final query =
        '''[out:json][timeout:25];
$type($osmId);
out body geom center;''';
    try {
      // Дәл бір OSM идентификаторы сұралады, кең іздеу емес; geometry жауапта келсе ғана пайдаланылады.
      final response = await _serialized(
        () => client.postForm(endpointPath, {
          'data': query,
        }, extraHeaders: _requestHeaders),
      );
      final parsed = _parseResponse(response);
      for (final trail in parsed) {
        if (trail.id == id) return trail;
      }
      return null;
    } on NotFoundException {
      return null;
    }
  }

  @override
  Future<WeatherSummary?> getWeather(String trailId) async => null;

  // Ортақ серверге бір мезгілде көп сұрау жібермеу үшін кезекті Future арқылы сақтайды.
  Future<T> _serialized<T>(Future<T> Function() request) async {
    final previous = _requestQueue;
    final turn = Completer<void>();
    _requestQueue = turn.future;
    // Кезектегі алдыңғы Future бітпей transport іске қосылмайды.
    await previous;
    try {
      return await request();
    } finally {
      turn.complete();
    }
  }

  // JSON жауап құрылымын тексеріп, жарамды OSM элементтерін қайталанбайтын Trail тізіміне айналдырады.
  List<Trail> _parseResponse(Object? response) {
    if (response is! Map) {
      throw const BadResponseException('Overpass response must be an object.');
    }
    final remark = response['remark'];
    if (remark is String && remark.trim().isNotEmpty) {
      throw BadResponseException('Overpass query failed: ${remark.trim()}');
    }
    final elements = response['elements'];
    if (elements is! List) {
      throw const BadResponseException(
        'Overpass response is missing its elements array.',
      );
    }
    final result = <Trail>[];
    final seen = <String>{};
    // OSM жауабы күткеннен тыс элементтер қамтыса, map емесін өткізіп, дұрыс нысандарды жалғастырады.
    for (final element in elements) {
      if (element is! Map) continue;
      final trail = _parseElement(Map<String, Object?>.from(element));
      if (trail != null && seen.add(trail.id)) result.add(trail);
    }
    return result;
  }

  // OSM way немесе relation тегтерін оқып, атауды, санатты, өлшемдерді және координаттарды модельге жинайды.
  Trail? _parseElement(Map<String, Object?> element) {
    final type = element['type'];
    final rawId = element['id'];
    // Іздеу тек way және relation-ды көрсетеді; node немесе ID-і бұзылған нысан каталогқа кірмейді.
    if ((type != 'relation' && type != 'way') || rawId is! int) return null;
    final tagsValue = element['tags'];
    if (tagsValue is! Map) return null;
    final tags = Map<String, Object?>.from(tagsValue);
    final name =
        _tag(tags, 'name') ??
        _tag(tags, 'name:en') ??
        _tag(tags, 'name:ru') ??
        _tag(tags, 'name:kk') ??
        _tag(tags, 'alt_name');
    if (name == null || name.isEmpty) return null;

    // Геометриясы жоқ нысанға marker орны үшін center қажет болуы мүмкін; center маршрут сызығы болмайды.
    final segments = type == 'way'
        ? _waySegments(element)
        : _relationSegments(element);
    final point = _location(element, segments);
    if (point == null) return null;

    final routeTag = _tag(tags, 'route');
    // Relation route тегіне қарай hiking/foot жинағы, ал way — жеке карта жолы ретінде белгіленеді.
    final isRoute = type == 'relation';
    final category = isRoute
        ? (routeTag == 'foot' ? 'Foot route' : 'Hiking route')
        : 'Mapped path segment';
    final osmId = rawId;
    final id = 'osm:$type:$osmId';
    final distance = _parseDistance(
      _tag(tags, 'distance'),
      fallbackLength: _tag(tags, 'length'),
    );
    final ascent = _parseAscent(_tag(tags, 'ascent'));
    final sacScale = _tag(tags, 'sac_scale');
    final difficulty = _tag(tags, 'difficulty') ?? sacScale;
    final primaryGeometry = segments.length == 1
        ? segments.single
        : const <GeoPoint>[];
    final aliases = <String>{
      ?_tag(tags, 'name:ru'),
      ?_tag(tags, 'name:kk'),
      ?_tag(tags, 'alt_name'),
    };
    // Бір ғана сегмент ескі geometry өрісіне де көшіріледі; бірнеше бөлік тек segment түрінде қалады.
    return Trail(
      id: id,
      name: name,
      category: category,
      description:
          _tag(tags, 'description:en') ??
          _tag(tags, 'description') ??
          (isRoute
              ? 'OpenStreetMap hiking route relation.'
              : 'Named OpenStreetMap path segment; this may not be a complete hiking itinerary.'),
      latitude: point.latitude,
      longitude: point.longitude,
      geometry: primaryGeometry,
      geometrySegments: segments,
      distanceKm: distance,
      elevationGainM: ascent,
      difficulty: difficulty?.replaceAll('_', ' '),
      network: _tag(tags, 'network'),
      searchAliases: aliases.toList(growable: false),
      osmType: type as String,
      osmId: osmId,
      nameRu: _tag(tags, 'name:ru'),
      nameKk: _tag(tags, 'name:kk'),
      altName: _tag(tags, 'alt_name'),
      sacScale: sacScale,
    );
  }

  static String? _tag(Map<String, Object?> tags, String key) {
    // Жоқ, бос не мәтін емес тег экранға жарамсыз мән ретінде өтпеуі үшін null қайтарылады.
    final value = tags[key];
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  // Way-дің geometry массивінен бір не бірнеше үзіліссіз нүкте тізбегін оқиды.
  static List<List<GeoPoint>> _waySegments(Map<String, Object?> element) {
    // Overpass way.geometry тізімі тек шынайы сервер координаттарын аударады.
    return _parsePointSegments(element['geometry']);
  }

  // Relation құрамындағы әр way-ді бөлек сегмент етеді; араларын ойдан сызықпен қоспайды.
  static List<List<GeoPoint>> _relationSegments(Map<String, Object?> element) {
    final rawMembers = element['members'];
    if (rawMembers is! List) return const [];
    final segments = <List<GeoPoint>>[];
    // Relation ретін сақтап, геометриясы жоқ немесе way емес мүшені сызыққа қоспайды.
    for (final rawMember in rawMembers) {
      if (rawMember is! Map || rawMember['type'] != 'way') continue;
      var memberSegments = _parsePointSegments(rawMember['geometry']);
      if (memberSegments.isEmpty) continue;
      if (rawMember['role'] == 'backward') {
        // backward бағытына арналған координаттарды кері бұрып, relation жүріс бағытын сақтайды.
        memberSegments = memberSegments.reversed
            .map((segment) => segment.reversed.toList(growable: false))
            .toList(growable: false);
      }
      segments.addAll(memberSegments);
    }
    return segments;
  }

  // Қате не үзіліс нүктесі кездескенде ағымдағы сегментті аяқтап, жарамсыз координатты өткізіп жібереді.
  static List<List<GeoPoint>> _parsePointSegments(Object? value) {
    if (value is! List) return const [];
    final segments = <List<GeoPoint>>[];
    var current = <GeoPoint>[];
    for (final rawPoint in value) {
      // Арадағы malformed элемент те екі бөлек жолды жалғап жібермеуі үшін сегмент шекарасын жасайды.
      if (rawPoint is! Map) {
        if (current.length >= 2) segments.add(current);
        current = <GeoPoint>[];
        continue;
      }
      try {
        final point = Map<String, Object?>.from(rawPoint);
        current.add(
          GeoPoint.fromJson({
            'latitude': point['lat'] ?? point['latitude'],
            'longitude': point['lon'] ?? point['longitude'],
          }),
        );
      } on FormatException {
        if (current.length >= 2) segments.add(current);
        current = <GeoPoint>[];
      }
    }
    if (current.length >= 2) segments.add(current);
    return segments;
  }

  // Маркерге OSM center координатын қолданады; ол болмаса, тек бар geometry нүктелерінің орташа мәнін алады.
  static GeoPoint? _location(
    Map<String, Object?> element,
    List<List<GeoPoint>> segments,
  ) {
    // center — тек маркер орны; маршрутқа ол бір де бір полилиния нүктесі ретінде кірмейді.
    final center = element['center'];
    if (center is Map) {
      try {
        final point = Map<String, Object?>.from(center);
        return GeoPoint.fromJson({
          'latitude': point['lat'] ?? point['latitude'],
          'longitude': point['lon'] ?? point['longitude'],
        });
      } on FormatException {
        // A valid center can still be derived from valid route coordinates.
      }
    }
    // center жоқ болса бар шынайы нүктелердің орташа орнын маркерге ғана қолданады.
    final points = segments.expand((segment) => segment).toList();
    if (points.isNotEmpty) {
      return GeoPoint(
        points.map((point) => point.latitude).reduce((a, b) => a + b) /
            points.length,
        points.map((point) => point.longitude).reduce((a, b) => a + b) /
            points.length,
      );
    }
    return null;
  }

  // OSM distance/length мәндерін km-ге келтіреді; танылмаған пішімде null қайтарады.
  static double? _parseDistance(String? distance, {String? fallbackLength}) {
    // OSM distance пен length түрлі бірлікпен келеді; тек танылған оң сандарды km-ге ауыстырады.
    if (distance != null) {
      final match = RegExp(
        r'^\s*(\d+(?:[.,]\d+)?)\s*(km|m|mi)?\s*$',
        caseSensitive: false,
      ).firstMatch(distance);
      if (match != null) {
        final amount = double.tryParse(match.group(1)!.replaceAll(',', '.'));
        if (amount != null && amount > 0) {
          return switch (match.group(2)?.toLowerCase()) {
            'm' => amount / 1000,
            'mi' => amount * 1.609344,
            _ => amount,
          };
        }
      }
    }
    if (fallbackLength == null) return null;
    final match = RegExp(
      r'^\s*(\d+(?:[.,]\d+)?)\s*(km|m)?\s*$',
      caseSensitive: false,
    ).firstMatch(fallbackLength);
    if (match == null) return null;
    final amount = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (amount == null || amount <= 0) return null;
    return match.group(2)?.toLowerCase() == 'km' ? amount : amount / 1000;
  }

  // Биіктік қосындысын метрге келтіреді; футпен берілсе, метрге аударады.
  static double? _parseAscent(String? value) {
    // Ascent метр не футпен келуі мүмкін; санды танымағанда картаға болжамды биіктік қоспайды.
    if (value == null) return null;
    final match = RegExp(
      r'^\s*(\d+(?:[.,]\d+)?)\s*(m|ft)?\s*$',
      caseSensitive: false,
    ).firstMatch(value);
    if (match == null) return null;
    final amount = double.tryParse(match.group(1)!.replaceAll(',', '.'));
    if (amount == null || amount <= 0) return null;
    return match.group(2)?.toLowerCase() == 'ft' ? amount * 0.3048 : amount;
  }
}
