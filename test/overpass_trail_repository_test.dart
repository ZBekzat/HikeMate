import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hike_mate/core/api/api_client.dart';
import 'package:hike_mate/core/api/api_exception.dart';
import 'package:hike_mate/core/env.dart';
import 'package:hike_mate/core/storage/secure_store.dart';
import 'package:hike_mate/features/trails/data/overpass_trail_repository.dart';
import 'package:hike_mate/features/trails/data/fake_trail_repository.dart';
import 'package:hike_mate/features/trails/data/trail_repository.dart';
import 'package:hike_mate/features/trails/models/trail.dart';
import 'package:hike_mate/features/trails/state/trails_model.dart';
import 'package:hike_mate/features/trips/data/fake_trip_repository.dart';
import 'package:hike_mate/features/trips/data/trip_detail_repository.dart';
import 'package:hike_mate/features/trips/models/trip.dart';

http.Response _json(Object body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: const {'content-type': 'application/json'},
);

OverpassTrailRepository _repository(
  Future<http.Response> Function(http.Request request) handler, {
  Duration timeout = const Duration(seconds: 1),
  String endpointPath = Env.overpassPath,
}) => OverpassTrailRepository(
  ApiClient(
    MockClient(handler),
    host: Env.overpassHost,
    secureStore: SecureStore(),
    timeout: timeout,
  ),
  endpointPath: endpointPath,
);

// Есептелген destination шекарасын тәуелсіз қайта құрып, QL-ге нақты координат bounding box кіргенін салыстырады.
String _destinationBounds(Trail trail) {
  final south = (trail.latitude - 0.04).clamp(42.95, 43.25);
  final west = (trail.longitude - 0.06).clamp(76.80, 77.25);
  final north = (trail.latitude + 0.04).clamp(42.95, 43.25);
  final east = (trail.longitude + 0.06).clamp(76.80, 77.25);
  return '(${south.toStringAsFixed(5)},${west.toStringAsFixed(5)},'
      '${north.toStringAsFixed(5)},${east.toStringAsFixed(5)})';
}

class _SerialTrailRepository implements TrailRepository {
  // Бір жауапты ұстап тұрып, TrailsModel екінші сұрауды қатар жібермегенін есептейді.
  int active = 0;
  int maxActive = 0;
  int requests = 0;
  final first = Completer<List<Trail>>();

  @override
  Future<List<Trail>> getTrails({String query = ''}) async {
    requests++;
    active++;
    if (active > maxActive) maxActive = active;
    try {
      if (requests == 1) return await first.future;
      return FakeTrailRepository.destinations;
    } finally {
      active--;
    }
  }

  @override
  Future<Trail?> getTrailById(String id) async => null;

  @override
  Future<WeatherSummary?> getWeather(String trailId) async => null;
}

// Overpass way JSON fixture-і тестке tag, center және geometry мәндерін басқаруға мүмкіндік береді.
Map<String, Object?> _way({
  int id = 10,
  String name = 'Mapped path',
  Map<String, Object?>? tags,
  Object? geometry = const [
    {'lat': 43.01, 'lon': 77.01},
    {'lat': 43.02, 'lon': 77.02},
  ],
  Object? center = const {'lat': 43.015, 'lon': 77.015},
}) => {
  'type': 'way',
  'id': id,
  'tags': tags ?? {'name': name, 'highway': 'path'},
  'geometry': geometry,
  'center': center,
};

// Relation fixture route metadata мен реттелген way members пішімін қайталайды.
Map<String, Object?> _relation({
  int id = 20,
  String name = 'Almaty loop',
  Map<String, Object?>? tags,
  List<Object?>? members,
}) => {
  'type': 'relation',
  'id': id,
  'tags': tags ?? {'type': 'route', 'route': 'hiking', 'name': name},
  'center': const {'lat': 43.04, 'lon': 77.04},
  'members': ?members,
};

const _segmentA = [
  {'lat': 43.01, 'lon': 77.01},
  {'lat': 43.02, 'lon': 77.02},
];
const _segmentB = [
  {'lat': 43.03, 'lon': 77.03},
  {'lat': 43.04, 'lon': 77.04},
];

void main() {
  // Parsing тобы OSM JSON -> Trail жолын, route мүшелерін және координат қауіпсіздігін тексереді.
  group('OverpassTrailRepository parsing', () {
    // Way тегтері мен қашықтық/өрлеу өлшемдері шынайы geometry-мен бірге сақталуын тексереді.
    test('parses named way tags and its coordinate geometry', () async {
      final repository = _repository(
        (_) async => _json({
          'elements': [
            _way(
              tags: {
                'name': 'Mapped path',
                'name:ru': 'Тропа',
                'name:kk': 'Жол',
                'alt_name': 'Old path',
                'highway': 'path',
                'network': 'lwn',
                'sac_scale': 'mountain_hiking',
                'distance': '2.4 km',
                'ascent': '400 m',
              },
            ),
          ],
        }),
      );

      final trail = (await repository.getTrails(query: 'Mapped'))
          .singleWhere((trail) => trail.id == 'osm:way:10');

      expect(trail.name, 'Mapped path');
      expect(trail.category, 'Mapped path segment');
      expect(trail.geometrySegments, hasLength(1));
      expect(trail.geometrySegments.single, hasLength(2));
      expect(trail.geometrySegments.single.first.latitude, 43.01);
      expect(trail.network, 'lwn');
      expect(trail.sacScale, 'mountain_hiking');
      expect(trail.difficulty, 'mountain hiking');
      expect(trail.distanceKm, 2.4);
      expect(trail.elevationGainM, 400);
      expect(trail.searchAliases, containsAll(['Тропа', 'Жол', 'Old path']));
    });

    test('parses hiking relation names and route metadata', () async {
      final repository = _repository(
        (_) async => _json({
          'elements': [
            _relation(
              tags: {
                'type': 'route',
                'route': 'hiking',
                'name': 'Relation trail',
                'description': 'OSM description',
                'network': 'lwn',
                'distance': '7 km',
                'ascent': '1200',
                'difficulty': 'moderate',
              },
              members: [
                {'type': 'way', 'ref': 101, 'role': '', 'geometry': _segmentA},
              ],
            ),
          ],
        }),
      );

      final trail = (await repository.getTrails(query: 'Relation'))
          .singleWhere((trail) => trail.id == 'osm:relation:20');

      expect(trail.category, 'Hiking route');
      expect(trail.description, 'OSM description');
      expect(trail.network, 'lwn');
      expect(trail.distanceKm, 7);
      expect(trail.elevationGainM, 1200);
      expect(trail.difficulty, 'moderate');
      expect(trail.osmType, 'relation');
      expect(trail.osmId, 20);
    });

    test('relation member geometry remains in relation order', () async {
      final repository = _repository(
        (_) async => _json({
          'elements': [
            _relation(
              members: [
                {'type': 'way', 'ref': 1, 'role': '', 'geometry': _segmentA},
                {'type': 'way', 'ref': 2, 'role': '', 'geometry': _segmentB},
              ],
            ),
          ],
        }),
      );

      final trail = (await repository.getTrails(query: 'Almaty'))
          .singleWhere((trail) => trail.id == 'osm:relation:20');

      expect(trail.geometrySegments, hasLength(2));
      expect(trail.geometrySegments.first.first.latitude, 43.01);
      expect(trail.geometrySegments.last.first.latitude, 43.03);
    });

    // Арасына геометриясыз member келгенде де көршілес бөліктерді жалғастырып салмау шарты тексеріледі.
    test('disconnected relation members stay separate and geometry-less members are ignored', () async {
      final repository = _repository(
        (_) async => _json({
          'elements': [
            _relation(
              members: [
                {'type': 'way', 'ref': 1, 'role': '', 'geometry': _segmentA},
                {'type': 'way', 'ref': 9, 'role': ''},
                {'type': 'way', 'ref': 2, 'role': '', 'geometry': _segmentB},
              ],
            ),
          ],
        }),
      );

      final trail = (await repository.getTrails(query: 'Almaty'))
          .singleWhere((trail) => trail.id == 'osm:relation:20');

      expect(trail.geometrySegments, hasLength(2));
      expect(trail.geometry, isEmpty);
    });

    test(
      'backward member role reverses that member coordinate order',
      () async {
        final repository = _repository(
          (_) async => _json({
            'elements': [
              _relation(
                members: [
                  {
                    'type': 'way',
                    'ref': 1,
                    'role': 'backward',
                    'geometry': _segmentA,
                  },
                ],
              ),
            ],
          }),
        );

        final trail = (await repository.getTrails(query: 'Almaty'))
            .singleWhere((trail) => trail.id == 'osm:relation:20');

        expect(trail.geometrySegments.single.first.latitude, 43.02);
        expect(trail.geometrySegments.single.last.latitude, 43.01);
      },
    );

    test(
      'missing geometry still returns a valid mapped way location',
      () async {
        final repository = _repository(
          (_) async => _json({
            'elements': [_way(geometry: null)],
          }),
        );

        final trail = (await repository.getTrails(query: 'Mapped'))
            .singleWhere((trail) => trail.id == 'osm:way:10');

        expect(trail.geometrySegments, isEmpty);
        expect(trail.latitude, 43.015);
        expect(trail.longitude, 77.015);
      },
    );

    // Жарамсыз lat/lon нүктелері сегментке енбеуі және қисық сызық туғызбауы тиіс.
    test('invalid coordinates never enter route geometry', () async {
      final repository = _repository(
        (_) async => _json({
          'elements': [
            _way(
              geometry: const [
                {'lat': 43.01, 'lon': 77.01},
                {'lat': 91, 'lon': 77.02},
                {'lat': 43.02, 'lon': 77.02},
              ],
            ),
          ],
        }),
      );

      final trail = (await repository.getTrails(query: 'Mapped'))
          .singleWhere((trail) => trail.id == 'osm:way:10');

      expect(trail.geometrySegments, isEmpty);
      expect(trail.latitude, 43.015);
    });

    test('OSM ids are stable and distinguish relations from ways', () async {
      final repository = _repository(
        (_) async => _json({
          'elements': [_way(id: 20), _relation(id: 20)],
        }),
      );

      final trails = await repository.getTrails(query: 'Mapped');

      expect(trails.map((trail) => trail.id), contains('osm:way:20'));
      expect(trails.map((trail) => trail.id), contains('osm:relation:20'));
    });

    test('unknown or empty remote response has no remote results', () async {
      final repository = _repository((_) async => _json({'elements': []}));

      expect(await repository.getTrails(query: 'no curated match'), isEmpty);
    });
  });

  // Сұрау тобы endpoint жолын, POST body-ді, bounded query-ді және ID lookup-ты тексереді.
  group('Overpass requests and lookup', () {
    test(
      'search POST sends URL-encoded form data containing Overpass QL',
      () async {
        final repository = _repository((request) async {
          expect(request.method, 'POST');
          expect(request.url.host, 'maps.vk.com');
          expect(request.url.path, '/osm/tools/overpass/api/interpreter');
          expect(
            request.headers['content-type'],
            contains('application/x-www-form-urlencoded'),
          );
          expect(request.body, contains('data='));
          expect(request.bodyFields.keys, ['data']);
          expect(
            request.bodyFields['data'],
            contains('[out:json][timeout:25]'),
          );
          expect(request.headers['user-agent'], contains('HikeMate/1.0'));
          return _json({'elements': []});
        });

        await repository.getTrails(query: 'Furmanov');
      },
    );

    test('default configuration selects the verified VK interpreter', () {
      expect(Env.overpassHost, 'maps.vk.com');
      expect(Env.overpassPath, '/osm/tools/overpass/api/interpreter');
    });

    test('interpreter path remains configurable', () async {
      final repository = _repository((request) async {
        expect(request.url.path, '/custom/overpass');
        return _json({'elements': []});
      }, endpointPath: '/custom/overpass');
      await repository.getTrails(query: 'Kok Zhailau');
    });

    test(
      'search term is part of the Overpass name filter on the server',
      () async {
        String? sentQuery;
        final repository = _repository((request) async {
          sentQuery = request.bodyFields['data'];
          return _json({'elements': []});
        });

        await repository.getTrails(query: 'Furmanov');

        expect(sentQuery, contains('Furmanov'));
        expect(sentQuery, contains(r'^(name(:en|:ru|:kk)?|alt_name)$'));
        expect(sentQuery, contains('(43.10990,77.05567,43.18990,77.17567)'));
        expect(sentQuery, contains('out body geom center 50;'));
      },
    );

    test('Russian and Kazakh aliases include the canonical English name', () {
      expect(
        OverpassTrailRepository.canonicalSearchTerm('Кимасар'),
        'Kimasar Waterfall',
      );
      final query = OverpassTrailRepository.buildQuery('Кимасар');
      expect(query, contains('Кимасар'));
      expect(query, contains('Kimasar Waterfall'));
    });

    test(
      'empty initial search returns curated destinations without HTTP',
      () async {
        var requestCount = 0;
        final repository = _repository((_) async {
          requestCount++;
          return _json({'elements': []});
        });

        final trails = await repository.getTrails();

        expect(trails, hasLength(9));
        expect(
          trails.map((trail) => trail.id),
          FakeTrailRepository.destinations.map((trail) => trail.id),
        );
        expect(requestCount, 0);
      },
    );

    test('Kok Zhailau aliases build a small destination-centered filter', () {
      final trail = OverpassTrailRepository.matchingDestination('Kok Zhailau');
      expect(trail?.id, 'almaty-kok-zhailau');
      final query = OverpassTrailRepository.buildQuery('Kok Zhailau');
      expect(query, contains('(43.10239,76.94433,43.18239,77.06433)'));
      expect(query, contains('Kok-Zhailau Plateau'));
      expect(query, contains('Кок-Жайляу'));
      expect(query, contains('Көкжайлау'));
      expect(query, contains('Kok Zhailau'));
      expect(query, contains(r'^(name(:en|:ru|:kk)?|alt_name)$'));
      expect(query, contains(r'["route"~"^(hiking|foot)$"]'));
      expect(query, contains(r'["highway"~"^(path|footway|track|steps)$"]'));
    });

    test('each curated destination search uses its own coordinate bounds', () {
      for (final trail in FakeTrailRepository.destinations) {
        final query = OverpassTrailRepository.buildQuery(trail.name);
        expect(
          OverpassTrailRepository.matchingDestination(trail.name)?.id,
          trail.id,
        );
        expect(query, contains(_destinationBounds(trail)), reason: trail.name);
        expect(query, isNot(contains('(42.95,76.80,43.25,77.25)')));
      }
    });

    test('arbitrary search uses one small bounded central Almaty area', () {
      final query = OverpassTrailRepository.buildQuery('Medeu ridge');
      expect(query, contains('(43.06,76.97,43.14,77.07)'));
      expect(query, isNot(contains('(42.95,76.80,43.25,77.25)')));
    });

    test('offline search failure leaves curated catalogue visible', () async {
      var fail = false;
      final repository = _repository((_) async {
        if (fail) throw const SocketException('offline');
        return _json({'elements': []});
      });
      final model = TrailsModel(repository, searchDebounce: Duration.zero);
      await model.load();
      expect(model.trails, hasLength(9));

      fail = true;
      model.search('x');
      await model.load(search: 'Medeu unrelated query');

      expect(model.trails, hasLength(9));
      expect(model.error, contains('Curated destinations remain available'));
      model.dispose();
    });

    test(
      'search requests wait rather than overlap an active request',
      () async {
        final repository = _SerialTrailRepository();
        final model = TrailsModel(repository, searchDebounce: Duration.zero);
        final initial = model.load();
        await Future<void>.delayed(Duration.zero);
        final search = model.load(search: 'Kok Zhailau');
        await Future<void>.delayed(Duration.zero);
        expect(repository.requests, 1);
        repository.first.complete(FakeTrailRepository.destinations);
        await Future.wait([initial, search]);
        expect(repository.requests, 2);
        expect(repository.maxActive, 1);
        model.dispose();
      },
    );

    test('search regex metacharacters and quotes are escaped', () {
      final query = OverpassTrailRepository.buildQuery('peak".*\\name');
      expect(query, isNot(contains('peak".*\\name",i]')));
      expect(query, isNot(contains('\n);out')));
      expect(query, contains(r'[~"^(name(:en|:ru|:kk)?|alt_name)$"~"'));
    });

    test('search query is limited to 80 characters', () {
      expect(
        OverpassTrailRepository.normalizeSearchQuery('x' * 120),
        hasLength(80),
      );
      expect(
        OverpassTrailRepository.buildQuery('x' * 120),
        isNot(contains('x' * 81)),
      );
    });

    test('curated ids resolve without an Overpass request', () async {
      var requestCount = 0;
      final repository = _repository((_) async {
        requestCount++;
        return _json({'elements': []});
      });

      final trail = await repository.getTrailById('almaty-kok-zhailau');

      expect(trail?.name, 'Kok-Zhailau Plateau');
      expect(requestCount, 0);
    });

    test('getTrailById loads the exact relation by OSM id', () async {
      final repository = _repository((request) async {
        final query = request.bodyFields['data']!;
        expect(query, contains('relation(42);'));
        return _json({
          'elements': [
            _relation(
              id: 42,
              members: [
                {'type': 'way', 'ref': 1, 'role': '', 'geometry': _segmentA},
              ],
            ),
          ],
        });
      });

      final trail = await repository.getTrailById('osm:relation:42');

      expect(trail?.id, 'osm:relation:42');
      expect(trail?.geometrySegments, hasLength(1));
    });

    test('getTrailById loads the exact way by OSM id', () async {
      final repository = _repository((request) async {
        expect(request.bodyFields['data'], contains('way(10);'));
        return _json({
          'elements': [_way(id: 10)],
        });
      });

      expect((await repository.getTrailById('osm:way:10'))?.id, 'osm:way:10');
    });

    test(
      'unknown OSM id returns null without accepting malformed ids',
      () async {
        var requestCount = 0;
        final repository = _repository((_) async {
          requestCount++;
          return _json({'elements': []});
        });

        expect(await repository.getTrailById('osm:way:999'), isNull);
        expect(await repository.getTrailById('osm:way:999);out;'), isNull);
        expect(requestCount, 1);
      },
    );

    test('TripDetailRepository resolves an OSM-backed saved trip', () async {
      final trails = _repository(
        (_) async => _json({
          'elements': [_relation(id: 20)],
        }),
      );
      final tripDetails = TripDetailRepository(
        FakeTripRepository(
          initial: [
            const Trip(
              id: 'trip-osm',
              trailId: 'osm:relation:20',
              date: '2027-06-12',
              status: 'Planned',
            ),
          ],
        ),
        trails,
      );

      final joined = await tripDetails.get('trip-osm');

      expect(joined.trail.id, 'osm:relation:20');
    });
  });

  // Failure тобы server status, timeout, socket және malformed JSON-ның exception mapping-ін тексереді.
  group('Overpass failures', () {
    test('HTTP 400 becomes a useful query validation error', () async {
      final repository = _repository(
        (_) async => http.Response('bad query', 400),
      );
      await expectLater(
        repository.getTrails(query: 'Furmanov'),
        throwsA(isA<ValidationException>()),
      );
    });

    test('HTTP 429 is a retryable rate limit error, not validation', () async {
      final repository = _repository(
        (_) async => http.Response('rate limited', 429),
      );
      await expectLater(
        repository.getTrails(query: 'Furmanov'),
        throwsA(
          isA<RateLimitException>().having(
            (error) => error.message,
            'message',
            contains('wait a moment'),
          ),
        ),
      );
    });

    for (final status in [500, 502, 503, 504]) {
      test('HTTP $status preserves its server status code', () async {
        final repository = _repository(
          (_) async => http.Response('temporarily unavailable', status),
        );
        await expectLater(
          repository.getTrails(query: 'Furmanov'),
          throwsA(
            isA<ServerException>().having(
              (error) => error.statusCode,
              'statusCode',
              status,
            ),
          ),
        );
      });
    }

    test('network timeout becomes NoConnectionException', () async {
      final repository = _repository((_) async {
        await Future<void>.delayed(const Duration(milliseconds: 50));
        return _json({'elements': []});
      }, timeout: const Duration(milliseconds: 5));
      await expectLater(
        repository.getTrails(query: 'Furmanov'),
        throwsA(isA<NoConnectionException>()),
      );
    });

    test('socket failure becomes NoConnectionException', () async {
      final repository = _repository(
        (_) async => throw const SocketException('offline'),
      );
      await expectLater(
        repository.getTrails(query: 'Furmanov'),
        throwsA(isA<NoConnectionException>()),
      );
    });

    test('malformed JSON becomes BadResponseException', () async {
      final repository = _repository((_) async => http.Response('{bad', 200));
      await expectLater(
        repository.getTrails(query: 'Furmanov'),
        throwsA(isA<BadResponseException>()),
      );
    });

    test('Overpass query remark is surfaced as a response error', () async {
      final repository = _repository(
        (_) async => _json({'remark': 'runtime error', 'elements': []}),
      );
      await expectLater(
        repository.getTrails(query: 'Furmanov'),
        throwsA(
          isA<BadResponseException>().having(
            (error) => error.message,
            'message',
            contains('runtime error'),
          ),
        ),
      );
    });
  });
}
