import 'dart:async';

import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../../../core/env.dart';
import '../models/trail.dart';
import 'fake_trail_repository.dart';
import 'trail_repository.dart';

class OverpassTrailRepository implements TrailRepository {
  OverpassTrailRepository(
    this.client, {
    List<Trail> curatedDestinations = FakeTrailRepository.destinations,
    this.endpointPath = Env.overpassPath,
  }) : curatedDestinations = List.unmodifiable(curatedDestinations);

  final ApiClient client;
  final List<Trail> curatedDestinations;
  final String endpointPath;
  Future<void> _requestQueue = Future<void>.value();

  static const _minLatitude = 42.95;
  static const _minLongitude = 76.80;
  static const _maxLatitude = 43.25;
  static const _maxLongitude = 77.25;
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

  static String normalizeSearchQuery(String query) {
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
    return matchingDestination(query, destinations: destinations)?.name;
  }

  static Trail? matchingDestination(
    String query, {
    List<Trail> destinations = FakeTrailRepository.destinations,
  }) {
    final needle = _normalizeName(query);
    if (needle.length < 3) return null;
    for (final trail in destinations) {
      final names = _searchNames(trail).map(_normalizeName);
      if (names.any((name) => name == needle || name.contains(needle))) {
        return trail;
      }
    }
    return null;
  }

  static String buildQuery(
    String query, {
    List<Trail> destinations = FakeTrailRepository.destinations,
    Trail? destination,
    String? boundingBox,
  }) {
    final normalized = normalizeSearchQuery(query);
    final matched =
        destination ??
        matchingDestination(normalized, destinations: destinations);
    final searchTerms = <String>{
      if (normalized.isNotEmpty) normalized,
      if (matched != null) ..._searchNames(matched),
    };
    final valueRegex = searchTerms.isEmpty
        ? '.'
        : searchTerms.map(_overpassRegexLiteral).join('|');
    final nameFilter =
        '[~"$_nameKeysRegex"~"$valueRegex"${searchTerms.isEmpty ? '' : ',i'}]';
    final bbox =
        boundingBox ??
        (matched == null ? _generalSearchBbox : _destinationBbox(matched));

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

  static List<String> _searchNames(Trail trail) => <String>{
    trail.name,
    if (trail.nameRu != null) trail.nameRu!,
    if (trail.nameKk != null) trail.nameKk!,
    if (trail.altName != null) trail.altName!,
    ...trail.searchAliases,
  }.toList(growable: false);

  static String _destinationBbox(Trail trail) {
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

  static String _overpassRegexLiteral(String value) {
    const regexMetaCharacters = r'\.^$*+?()[]{}|';
    final regex = StringBuffer();
    for (final rune in value.runes) {
      final character = String.fromCharCode(rune);
      if (regexMetaCharacters.contains(character)) regex.write(r'\');
      regex.write(character);
    }
    return regex.toString().replaceAll(r'\', r'\\').replaceAll('"', r'\"');
  }

  @override
  Future<List<Trail>> getTrails({String query = ''}) async {
    final normalized = normalizeSearchQuery(query);
    if (normalized.isEmpty) return curatedDestinations;
    final destination = matchingDestination(
      normalized,
      destinations: curatedDestinations,
    );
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
  Future<Trail?> getTrailById(String id) async {
    for (final trail in curatedDestinations) {
      if (trail.id == id) return trail;
    }
    final match = RegExp(r'^osm:(relation|way):(\d+)$').firstMatch(id);
    if (match == null) return null;
    final type = match.group(1)!;
    final osmId = int.parse(match.group(2)!);
    final query =
        '''[out:json][timeout:25];
$type($osmId);
out body geom center;''';
    try {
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

  Future<T> _serialized<T>(Future<T> Function() request) async {
    final previous = _requestQueue;
    final turn = Completer<void>();
    _requestQueue = turn.future;
    await previous;
    try {
      return await request();
    } finally {
      turn.complete();
    }
  }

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
    for (final element in elements) {
      if (element is! Map) continue;
      final trail = _parseElement(Map<String, Object?>.from(element));
      if (trail != null && seen.add(trail.id)) result.add(trail);
    }
    return result;
  }

  Trail? _parseElement(Map<String, Object?> element) {
    final type = element['type'];
    final rawId = element['id'];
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

    final segments = type == 'way'
        ? _waySegments(element)
        : _relationSegments(element);
    final point = _location(element, segments);
    if (point == null) return null;

    final routeTag = _tag(tags, 'route');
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
    final value = tags[key];
    if (value is! String) return null;
    final trimmed = value.trim();
    return trimmed.isEmpty ? null : trimmed;
  }

  static List<List<GeoPoint>> _waySegments(Map<String, Object?> element) {
    return _parsePointSegments(element['geometry']);
  }

  static List<List<GeoPoint>> _relationSegments(Map<String, Object?> element) {
    final rawMembers = element['members'];
    if (rawMembers is! List) return const [];
    final segments = <List<GeoPoint>>[];
    for (final rawMember in rawMembers) {
      if (rawMember is! Map || rawMember['type'] != 'way') continue;
      var memberSegments = _parsePointSegments(rawMember['geometry']);
      if (memberSegments.isEmpty) continue;
      if (rawMember['role'] == 'backward') {
        memberSegments = memberSegments.reversed
            .map((segment) => segment.reversed.toList(growable: false))
            .toList(growable: false);
      }
      segments.addAll(memberSegments);
    }
    return segments;
  }

  static List<List<GeoPoint>> _parsePointSegments(Object? value) {
    if (value is! List) return const [];
    final segments = <List<GeoPoint>>[];
    var current = <GeoPoint>[];
    for (final rawPoint in value) {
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

  static GeoPoint? _location(
    Map<String, Object?> element,
    List<List<GeoPoint>> segments,
  ) {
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

  static double? _parseDistance(String? distance, {String? fallbackLength}) {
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

  static double? _parseAscent(String? value) {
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
