import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:hike_mate/features/account/data/auth_token_store.dart';
import 'package:hike_mate/features/account/data/fake_auth_repository.dart';
import 'package:hike_mate/features/account/state/auth_model.dart';
import 'package:hike_mate/features/trails/data/fake_trail_repository.dart';
import 'package:hike_mate/features/trails/data/fake_weather_repository.dart';
import 'package:hike_mate/features/trails/data/weather_repository.dart';
import 'package:hike_mate/features/trails/data/trail_repository.dart';
import 'package:hike_mate/features/trails/models/trail.dart';
import 'package:hike_mate/features/trails/screens/trails_screen.dart';
import 'package:hike_mate/features/trails/state/trails_model.dart';
import 'package:hike_mate/features/trips/data/fake_trip_repository.dart';
import 'package:hike_mate/features/trips/state/trips_model.dart';

class _TrailRepository implements TrailRepository {
  // Trails UI тестіне іздеу, loading және қатені қолдан жасалған repository береді.
  _TrailRepository({this.failure, this.pending});
  final Object? failure;
  final Completer<List<Trail>>? pending;
  final List<String> searches = [];

  @override
  Future<List<Trail>> getTrails({String query = ''}) {
    searches.add(query);
    if (pending != null) return pending!.future;
    if (failure != null) return Future.error(failure!);
    return Future.value(const []);
  }

  @override
  Future<Trail?> getTrailById(String id) async {
    return null;
  }

  @override
  Future<WeatherSummary?> getWeather(String trailId) async => null;
}

class _RetryTrailRepository implements TrailRepository {
  int requestCount = 0;

  @override
  Future<List<Trail>> getTrails({String query = ''}) async {
    requestCount++;
    if (requestCount == 1) throw Exception('offline');
    return [FakeTrailRepository.destinations.first];
  }

  @override
  Future<Trail?> getTrailById(String id) async => null;

  @override
  Future<WeatherSummary?> getWeather(String trailId) async => null;
}

class _GeometryTrailRepository implements TrailRepository {
  // ID lookup-ты бақылап, detail hydration-ның аяқталу сәтін тестке басқартады.
  _GeometryTrailRepository({this.pendingDetail, this.failure});
  final Completer<Trail?>? pendingDetail;
  final Object? failure;
  final List<String> requestedIds = [];

  @override
  Future<List<Trail>> getTrails({String query = ''}) async => const [];

  @override
  Future<Trail?> getTrailById(String id) {
    requestedIds.add(id);
    if (failure != null) return Future<Trail?>.error(failure!);
    if (pendingDetail != null) return pendingDetail!.future;
    return Future<Trail?>.value(null);
  }

  @override
  Future<WeatherSummary?> getWeather(String trailId) async => null;
}

Trail _trail({List<List<GeoPoint>>? segments}) => Trail(
  id: 'osm:relation:4',
  name: 'Mapped ridge route',
  category: 'Hiking route',
  description: 'A mapped OpenStreetMap route.',
  latitude: 43.02,
  longitude: 77.02,
  geometry: segments?.length == 1 ? segments!.single : const [],
  geometrySegments: segments,
  osmType: 'relation',
  osmId: 4,
);

Trail _wayTrail({List<List<GeoPoint>>? segments, bool detail = false}) => Trail(
  id: 'osm:way:1104366198',
  name: detail ? 'Hydrated way response' : 'Kok Zhailau OSM way',
  category: 'Mapped path segment',
  description: detail ? 'Detail response metadata' : 'Original search metadata',
  latitude: 43.14239,
  longitude: 77.00433,
  geometry: segments?.length == 1 ? segments!.single : const [],
  geometrySegments: segments,
  distanceKm: detail ? null : 12.3,
  osmType: 'way',
  osmId: 1104366198,
);

Widget _mapApp(Trail trail) => MaterialApp(
  home: Scaffold(body: TrailMapView(trail: trail, showTiles: false)),
);

// Test tree production Provider құрылымын сақтайды, ал барлық repository сыртқы желісіз жұмыс істейді.
Widget _detailsApp(Trail trail, TrailRepository repository) => MultiProvider(
  providers: [
    Provider<WeatherRepository>.value(value: const FakeWeatherRepository()),
    ChangeNotifierProvider(
      create: (_) => AuthModel(FakeAuthRepository(MemoryTokenStore())),
    ),
    ChangeNotifierProvider(
      create: (_) => TripsModel(FakeTripRepository(initial: []))..load(),
    ),
    ChangeNotifierProvider(create: (_) => TrailsModel(repository)..load()),
  ],
  child: MaterialApp(
    home: TrailDetailsScreen(trail: trail, showMapTiles: false),
  ),
);

void main() {
  // Бұл тест файл map қабаттарын, detail hydration және responsive Trails UI сценарийлерін тексереді.
  testWidgets('route map draws its actual polyline geometry', (tester) async {
    final trail = _trail(
      segments: const [
        [GeoPoint(43.01, 77.01), GeoPoint(43.02, 77.02)],
      ],
    );

    await tester.pumpWidget(_mapApp(trail));

    final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(layer.polylines, hasLength(1));
    expect(layer.polylines.single.points.first.latitude, 43.01);
    expect(layer.polylines.single.points.last.latitude, 43.02);
  });

  // Белгісіз аралықты жалғамай, әр сегментке жеке Polyline жасалады.
  testWidgets('disconnected route segments render as separate polylines', (
    tester,
  ) async {
    final trail = _trail(
      segments: const [
        [GeoPoint(43.01, 77.01), GeoPoint(43.02, 77.02)],
        [GeoPoint(43.04, 77.04), GeoPoint(43.05, 77.05)],
      ],
    );

    await tester.pumpWidget(_mapApp(trail));

    final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(layer.polylines, hasLength(2));
    expect(layer.polylines.first.points.last.latitude, 43.02);
    expect(layer.polylines.last.points.first.latitude, 43.04);
  });

  // Геометриясыз search way дәл OSM ID арқылы жүктеліп, шыққан сегменттер картаға беріледі.
  testWidgets('search way hydrates exact ID geometry and renders segments', (
    tester,
  ) async {
    final pending = Completer<Trail?>();
    final repository = _GeometryTrailRepository(pendingDetail: pending);
    final searchResult = _wayTrail();
    await tester.pumpWidget(_detailsApp(searchResult, repository));

    expect(repository.requestedIds, ['osm:way:1104366198']);
    expect(find.text('Loading route geometry'), findsOneWidget);
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MarkerLayer), findsOneWidget);

    pending.complete(
      _wayTrail(
        detail: true,
        segments: const [
          [GeoPoint(43.10, 77.00), GeoPoint(43.11, 77.01)],
          [GeoPoint(43.12, 77.02), GeoPoint(43.13, 77.03)],
        ],
      ),
    );
    await tester.pumpAndSettle();

    final scrollPosition = tester
        .state<ScrollableState>(find.byType(Scrollable).first)
        .position;
    scrollPosition.jumpTo(0);
    await tester.pumpAndSettle();
    expect(find.text('Kok Zhailau OSM way'), findsOneWidget);
    expect(find.text('12.3 km'), findsOneWidget);
    expect(find.text('Loading route geometry'), findsNothing);
    expect(find.text('Route geometry unavailable'), findsNothing);
    scrollPosition.jumpTo(200);
    await tester.pumpAndSettle();
    final layer = tester.widget<PolylineLayer>(find.byType(PolylineLayer));
    expect(layer.polylines, hasLength(2));
    expect(layer.polylines.first.points.first.latitude, 43.10);
    expect(layer.polylines.last.points.last.latitude, 43.13);

    // Rebuilding the screen must not start another detail lookup.
    // Экран қайта салынса да, бір Trail үшін екінші detail сұрауы басталмайды.
    await tester.pumpWidget(_detailsApp(searchResult, repository));
    expect(repository.requestedIds, ['osm:way:1104366198']);
  });

  // Search жауабында геометрия бар болса detail lookup қайталанбауы керек.
  testWidgets('way that already has geometry does not fetch it again', (
    tester,
  ) async {
    final repository = _GeometryTrailRepository();
    await tester.pumpWidget(
      _detailsApp(
        _wayTrail(
          segments: const [
            [GeoPoint(43.10, 77.00), GeoPoint(43.11, 77.01)],
          ],
        ),
        repository,
      ),
    );

    expect(repository.requestedIds, isEmpty);
    expect(find.byType(PolylineLayer), findsOneWidget);
  });

  // Curated pin OSM way болмағандықтан желілік геометрия толықтыруына түспейді.
  testWidgets('curated destination does not request route geometry', (
    tester,
  ) async {
    final repository = _GeometryTrailRepository();
    await tester.pumpWidget(
      _detailsApp(FakeTrailRepository.destinations.first, repository),
    );

    expect(repository.requestedIds, isEmpty);
    await tester.drag(find.byType(ListView).first, const Offset(0, -200));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(find.byType(PolylineLayer), findsNothing);
  });

  testWidgets(
    'failed way hydration preserves metadata and does not draw a line',
    (tester) async {
      final repository = _GeometryTrailRepository(
        failure: Exception('offline'),
      );
      final searchResult = _wayTrail();
      await tester.pumpWidget(_detailsApp(searchResult, repository));
      await tester.pumpAndSettle();

      expect(repository.requestedIds, ['osm:way:1104366198']);
      expect(find.text('Kok Zhailau OSM way'), findsOneWidget);
      expect(find.text('Original search metadata'), findsOneWidget);
      expect(find.text('12.3 km'), findsOneWidget);
      expect(find.text('Route geometry unavailable'), findsOneWidget);
      expect(find.textContaining('location marker'), findsOneWidget);
      await tester.drag(find.byType(ListView).first, const Offset(0, -200));
      await tester.pump(const Duration(milliseconds: 50));
      expect(find.byType(MarkerLayer), findsOneWidget);
      expect(find.byType(PolylineLayer), findsNothing);
    },
  );

  testWidgets('curated destination without geometry keeps a marker', (
    tester,
  ) async {
    await tester.pumpWidget(_mapApp(FakeTrailRepository.destinations.first));

    expect(find.byType(MarkerLayer), findsOneWidget);
    expect(find.byType(PolylineLayer), findsNothing);
  });

  // Картада © OpenStreetMap contributors жазуы тұрақты көрініп тұрады.
  testWidgets('map keeps visible OpenStreetMap attribution', (tester) async {
    await tester.pumpWidget(_mapApp(FakeTrailRepository.destinations.first));

    expect(find.text('© OpenStreetMap contributors'), findsOneWidget);
  });

  test('OpenStreetMap tile URL and application identifier are configured', () {
    expect(
      TrailMapView.tileUrlTemplate,
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
    );
    expect(TrailMapView.tileUserAgentPackageName, 'kz.bekzat.hike_mate');
    expect(
      TrailMapView(trail: FakeTrailRepository.destinations.first).showTiles,
      isTrue,
      reason: 'Fake Mode uses live map tiles while keeping data APIs offline.',
    );
  });

  testWidgets('curated cards show category icons and trail information only', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                for (final trail in FakeTrailRepository.destinations)
                  SizedBox(height: 230, child: TrailTile(trail: trail)),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    expect(find.byType(TrailTile), findsNWidgets(9));
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.terrain), findsNWidgets(3));
    expect(find.byIcon(Icons.water_drop_outlined), findsNWidgets(3));
    expect(find.byIcon(Icons.water_outlined), findsOneWidget);
    expect(find.byIcon(Icons.landscape_outlined), findsOneWidget);
    expect(find.byIcon(Icons.visibility_outlined), findsOneWidget);
    expect(find.text('Kok-Zhailau Plateau'), findsOneWidget);
    expect(find.text('5.7 km'), findsOneWidget);
    expect(find.text('917 m ascent'), findsOneWidget);
    expect(find.text('Moderate–Hard'), findsOneWidget);
  });

  testWidgets('route card categories have walking and path icons', (
    tester,
  ) async {
    Trail categoryTrail(String category) => Trail(
      id: 'test-${category.toLowerCase().replaceAll(' ', '-')}',
      name: category,
      category: category,
      description: 'A test route category.',
      latitude: 43.1,
      longitude: 77.0,
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: Column(
            children: [
              for (final category in const [
                'Hiking route',
                'Foot route',
                'Mapped path segment',
              ])
                SizedBox(
                  height: 150,
                  child: TrailTile(trail: categoryTrail(category)),
                ),
            ],
          ),
        ),
      ),
    );

    expect(find.byIcon(Icons.hiking), findsOneWidget);
    expect(find.byIcon(Icons.directions_walk_outlined), findsOneWidget);
    expect(find.byIcon(Icons.route_outlined), findsOneWidget);
    expect(find.byType(Image), findsNothing);
  });

  // Суретсіз карточкалар телефон мен кең экранда өлшемге сай орналасады.
  testWidgets('destination cards fit narrow and wide layouts without images', (
    tester,
  ) async {
    Future<void> renderAtWidth(double width) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: MediaQueryData(size: Size(width, 800)),
            child: Scaffold(
              body: SizedBox(
                height: 220,
                child: TrailTile(trail: FakeTrailRepository.destinations.first),
              ),
            ),
          ),
        ),
      );
    }

    await renderAtWidth(390);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.landscape_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);

    await renderAtWidth(1280);
    expect(find.byType(Image), findsNothing);
    expect(find.byIcon(Icons.landscape_outlined), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('detail explains when the curated pin has no mapped track', (
    tester,
  ) async {
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          Provider<WeatherRepository>.value(
            value: const FakeWeatherRepository(),
          ),
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider(
            create: (_) => TripsModel(FakeTripRepository(initial: []))..load(),
          ),
          ChangeNotifierProvider(
            create: (_) => TrailsModel(FakeTrailRepository())..load(),
          ),
        ],
        child: MaterialApp(
          home: TrailDetailsScreen(
            trail: FakeTrailRepository.destinations.first,
            showMapTiles: false,
          ),
        ),
      ),
    );

    expect(find.byType(ListView), findsOneWidget);
    expect(find.byType(Scrollable), findsOneWidget);
    expect(find.byType(Image), findsNothing);
    expect(find.text('Kok-Zhailau Plateau'), findsOneWidget);
    expect(find.text('Plateau'), findsOneWidget);
    expect(find.byIcon(Icons.landscape_outlined), findsOneWidget);
    expect(find.text('5.7 km'), findsOneWidget);
    expect(find.text('917 m ascent'), findsOneWidget);
    expect(
      find.textContaining('A broad mountain plateau between'),
      findsOneWidget,
    );
    final noTrackMessage = find.textContaining(
      'No mapped route track was found.',
    );
    for (
      var attempt = 0;
      attempt < 5 && noTrackMessage.evaluate().isEmpty;
      attempt++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(noTrackMessage, 100);
    expect(
      find.textContaining('No mapped route track was found.'),
      findsOneWidget,
    );
    expect(find.byType(MarkerLayer), findsOneWidget);
    final demoForecast = find.text('Demo forecast — not live data');
    for (
      var attempt = 0;
      attempt < 5 && demoForecast.evaluate().isEmpty;
      attempt++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(demoForecast, 120);
    expect(find.text('Demo forecast — not live data'), findsOneWidget);
    expect(find.text('Weather data by Open-Meteo.com'), findsOneWidget);
    expect(
      find.textContaining('Forecast is for this location.'),
      findsOneWidget,
    );
    final planButton = find.text('Plan a trip');
    for (
      var attempt = 0;
      attempt < 5 && planButton.evaluate().isEmpty;
      attempt++
    ) {
      await tester.drag(find.byType(ListView), const Offset(0, -300));
      await tester.pumpAndSettle();
    }
    await tester.scrollUntilVisible(planButton, 120);
    expect(planButton, findsOneWidget);
  });

  testWidgets(
    'trails screen debounces server search and suppresses one character',
    (tester) async {
      final repository = _TrailRepository();
      final model = TrailsModel(repository);
      await model.load();
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: model,
          child: const MaterialApp(home: TrailsScreen()),
        ),
      );

      await tester.enterText(find.byType(TextField), 'a');
      await tester.pump(const Duration(milliseconds: 800));
      expect(repository.searches, ['']);

      await tester.enterText(find.byType(TextField), 'almaty');
      await tester.pump(const Duration(milliseconds: 699));
      expect(repository.searches, ['']);
      await tester.pump(const Duration(milliseconds: 2));
      await tester.pump();

      expect(repository.searches, ['', 'almaty']);
    },
  );

  // Бір UI тест модельдің loading/error/empty/data күйлерін экран компоненттерімен тексереді.
  testWidgets('trails list displays loading, error, empty and data states', (
    tester,
  ) async {
    final pending = Completer<List<Trail>>();
    final repository = _TrailRepository(pending: pending);
    final model = TrailsModel(repository);
    final load = model.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: const MaterialApp(home: TrailsScreen()),
      ),
    );
    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    pending.complete([]);
    await load;
    await tester.pump();
    expect(find.text('No destinations match your search.'), findsOneWidget);

    final errorRepository = _TrailRepository(failure: Exception('offline'));
    final errorModel = TrailsModel(errorRepository);
    await errorModel.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: errorModel,
        child: const MaterialApp(home: TrailsScreen()),
      ),
    );
    await tester.pump();
    expect(find.textContaining('offline'), findsOneWidget);

    final dataModel = TrailsModel(FakeTrailRepository());
    await dataModel.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: dataModel,
        child: const MaterialApp(home: TrailsScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kok-Zhailau Plateau'), findsOneWidget);
  });

  testWidgets('Retry makes a new repository request', (tester) async {
    final repository = _RetryTrailRepository();
    final model = TrailsModel(repository);
    await model.load();
    await tester.pumpWidget(
      ChangeNotifierProvider.value(
        value: model,
        child: const MaterialApp(home: TrailsScreen()),
      ),
    );
    expect(find.textContaining('offline'), findsOneWidget);

    await tester.tap(find.text('Retry'));
    await tester.pumpAndSettle();

    expect(repository.requestCount, 2);
    expect(find.text('Kok-Zhailau Plateau'), findsOneWidget);
  });
}
