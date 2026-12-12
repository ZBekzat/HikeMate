import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hike_mate/features/trails/data/fake_trail_repository.dart';
import 'package:hike_mate/features/trails/models/trail.dart';
import 'package:hike_mate/features/trails/data/trail_repository.dart';
import 'package:hike_mate/features/trails/state/trails_model.dart';
import 'package:hike_mate/features/trips/data/fake_trip_repository.dart';
import 'package:hike_mate/features/trips/data/trip_detail_repository.dart';
import 'package:hike_mate/features/trips/data/trip_repository.dart';
import 'package:hike_mate/features/trips/models/trip.dart';
import 'package:hike_mate/features/trips/state/trips_model.dart';
import 'package:hike_mate/features/account/data/auth_token_store.dart';
import 'package:hike_mate/features/account/data/fake_auth_repository.dart';
import 'package:hike_mate/features/account/state/auth_model.dart';

class PendingTrailRepository implements TrailRepository {
  // Completer сұрауды тест өзі аяқтағанша күтіп, loading күйін уақытқа тәуелсіз тексереді.
  final Completer<List<Trail>> result = Completer<List<Trail>>();
  @override
  Future<List<Trail>> getTrails({String query = ''}) => result.future;
  @override
  Future<Trail?> getTrailById(String id) async => null;
  @override
  Future<WeatherSummary?> getWeather(String trailId) async => null;
}

class QueryControlledTrailRepository implements TrailRepository {
  // Әр query-дің жауап Completer-і және нақты start сигналы ескі/жаңа жауаптардың кезегін басқарады.
  final requests = <String, Completer<List<Trail>>>{};
  final requestStarted = <String, Completer<void>>{};

  Future<void> waitForRequest(String query) =>
      requestStarted.putIfAbsent(query, Completer<void>.new).future;

  @override
  Future<List<Trail>> getTrails({String query = ''}) {
    final signal = requestStarted.putIfAbsent(query, Completer<void>.new);
    if (!signal.isCompleted) signal.complete();
    return requests.putIfAbsent(query, Completer<List<Trail>>.new).future;
  }

  @override
  Future<Trail?> getTrailById(String id) async => null;
  @override
  Future<WeatherSummary?> getWeather(String trailId) async => null;
}

class BlockingAuthTokenStore implements AuthTokenStore {
  final Completer<String?> token = Completer<String?>();
  @override
  Future<String?> read() => token.future;
  @override
  Future<void> write(String value) async {}
  @override
  Future<void> clear() async {}
}

void main() {
  // Trails тобы каталог, локал іздеу, модель күйлері, геометрия JSON-ы және ескірген жауап қорғанысын тексереді.
  group('Trails', () {
    // Fake repository желісіз болса да қолданатын тоғыз curated орынның тұрақтылығын бекітеді.
    test('fake catalogue has deterministic Almaty destinations', () async {
      final repo = FakeTrailRepository();
      expect((await repo.getTrails()).length, 9);
      expect((await repo.getTrails()).first.name, 'Kok-Zhailau Plateau');
    });
    // Қазақша атау да балама іздеу мәтіні ретінде дұрыс элементті табуы керек.
    test('search returns matching trails', () async {
      final results = await FakeTrailRepository().getTrails(query: 'Кимасар');
      expect(results.single.id, 'almaty-kimasar');
    });
    // Сәтті load соңында spinner тоқтап, каталог дерегі error-гүй қолжетімді болады.
    test('model loads data state', () async {
      final model = TrailsModel(FakeTrailRepository());
      await model.load();
      expect(model.loading, isFalse);
      expect(model.trails, hasLength(9));
      expect(model.error, isNull);
    });
    // Басқарылатын Future жауап бермей тұрғанда loading=true болуын көрсетеді.
    test('model exposes loading while the request is pending', () async {
      final repository = PendingTrailRepository();
      final model = TrailsModel(repository);
      final pending = model.load();
      expect(model.loading, isTrue);
      repository.result.complete(FakeTrailRepository.destinations);
      await pending;
      expect(model.loading, isFalse);
    });
    // Ескі repository шақыруы аяқталмайынша жаңасы басталмайды; кейін тек жаңа нәтиже күйге енеді.
    test(
      'new debounced search response cannot be overwritten by an old response',
      () async {
        final repository = QueryControlledTrailRepository();
        final model = TrailsModel(repository, searchDebounce: Duration.zero);
        final newerSettled = Completer<void>();
        void listener() {
          if (!model.loading &&
              model.trails.length == 1 &&
              !newerSettled.isCompleted) {
            newerSettled.complete();
          }
        }

        model.addListener(listener);

        try {
          model.search('older');
          await repository.waitForRequest('older');

          model.search('newer');
          // Let the zero-duration debounce fire. The newer request must queue
          // behind the older repository call that is still pending.
          await Future<void>.delayed(Duration.zero);
          expect(repository.requestStarted.containsKey('newer'), isFalse);

          final newerTrail = FakeTrailRepository.destinations.last;
          repository.requests['older']!.complete(
            FakeTrailRepository.destinations,
          );
          await repository.waitForRequest('newer');
          repository.requests['newer']!.complete([newerTrail]);
          await newerSettled.future;

          expect(model.trails, [newerTrail]);
          expect(model.loading, isFalse);
        } finally {
          model.removeListener(listener);
          model.dispose();
        }
      },
    );
    test('model exposes repository error', () async {
      final model = TrailsModel(
        FakeTrailRepository(failure: Exception('offline')),
      );
      await model.load();
      expect(model.error, contains('offline'));
    });
    test('model exposes empty search state', () async {
      final model = TrailsModel(FakeTrailRepository());
      await model.load(search: 'no such destination');
      expect(model.trails, isEmpty);
    });
    // JSON round-trip маршруттың бос геометриясын және nullable weather-ді жоғалтпайтынын тексереді.
    test('trail serializes geometry', () {
      final t = FakeTrailRepository.destinations.first;
      final decoded = Trail.fromJson(t.toJson());
      expect(decoded.geometry, isEmpty);
      expect(decoded.category, t.category);
      expect(decoded.weather, isNull);
    });
    // Curated pin координаттарының дәлдігін, ID бірегейлігін және расталмаған track жоқтығын бекітеді.
    test(
      'catalogue pins have exact coordinates, unique ids, and no tracks',
      () {
        final destinations = FakeTrailRepository.destinations;
        expect(destinations.map((trail) => trail.id).toSet(), hasLength(9));
        expect(destinations.every((trail) => trail.geometry.isEmpty), isTrue);
        expect(destinations.every((trail) => trail.weather == null), isTrue);
        expect(
          destinations.map(
            (trail) => [trail.id, trail.latitude, trail.longitude],
          ),
          [
            ['almaty-kok-zhailau', 43.14239, 77.00433],
            ['almaty-furmanov', 43.14990, 77.11567],
            ['almaty-butakovsky', 43.17231, 77.11401],
            ['almaty-gorelnik', 43.12051, 77.05399],
            ['almaty-kimasar', 43.15810, 77.09825],
            ['almaty-big-almaty-lake', 43.04661, 76.98357],
            ['almaty-kumbel', 43.12016, 77.03074],
            ['almaty-three-brothers', 43.127825, 77.013213],
            ['almaty-panorama', 43.142875, 77.116720],
          ],
        );
      },
    );
  });
  // Trips тобы fake CRUD, detail-ге trail қосу, missing reference және модель күйін тексереді.
  group('Trips', () {
    // Бір жазбаға create/read/update/delete қолданып, FakeTripRepository тізімге әсерін тексереді.
    test('fake repository create update delete', () async {
      final repo = FakeTripRepository(initial: []);
      final t = await repo.createTrip(
        const Trip(
          id: '',
          trailId: 'demo-2',
          date: '2027-05-01',
          status: 'Planned',
        ),
      );
      expect((await repo.getTrips()).length, 1);
      final edited = t.copyWith(status: 'Completed');
      await repo.updateTrip(edited);
      expect((await repo.getTripById(t.id))?.status, 'Completed');
      await repo.deleteTrip(t.id);
      expect(await repo.getTrips(), isEmpty);
    });
    test('missing trip reports not found', () async {
      final repo = FakeTripRepository(initial: []);
      expect(
        () => repo.updateTrip(
          const Trip(
            id: 'missing',
            trailId: 'x',
            date: '2027-01-01',
            status: 'Planned',
          ),
        ),
        throwsA(isA<Exception>()),
      );
    });
    // TripsModel репозиторий берген жаңа сапарды интерфейс тізіміне қосуы тиіс.
    test('model creates trip', () async {
      final model = TripsModel(FakeTripRepository(initial: []));
      await model.load();
      await model.create(
        const Trip(
          id: '',
          trailId: 'demo-1',
          date: '2027-01-01',
          status: 'Planned',
        ),
      );
      expect(model.trips, hasLength(1));
    });
    test('model updates trip', () async {
      final model = TripsModel(FakeTripRepository());
      await model.load();
      final updated = model.trips.first.copyWith(status: 'Completed');
      await model.update(updated);
      expect(model.trips.first.status, 'Completed');
    });
    test('model deletes trip', () async {
      final model = TripsModel(FakeTripRepository());
      await model.load();
      await model.delete(model.trips.first.id);
      expect(model.trips, isEmpty);
    });
    // Екі fake repository-ден trip.trailId-тай сәйкес Trail-ді жинайтынын тексереді.
    test('TripWithTrail repository composes the matching trail', () async {
      final repo = TripDetailRepository(
        FakeTripRepository(),
        FakeTrailRepository(),
      );
      final result = await repo.get('trip-1');
      expect(result.trip.trailId, result.trail.id);
    });
    test('join reports missing trail', () async {
      final trips = FakeTripRepository(
        initial: [
          const Trip(
            id: 'x',
            trailId: 'missing',
            date: '2027-01-01',
            status: 'Planned',
          ),
        ],
      );
      expect(
        () => TripDetailRepository(trips, FakeTrailRepository()).get('x'),
        throwsA(isA<Exception>()),
      );
    });
    test(
      'legacy demo trip reports its trail is no longer in catalogue',
      () async {
        final trips = FakeTripRepository(
          initial: [
            const Trip(
              id: 'legacy',
              trailId: 'demo-1',
              date: '2027-01-01',
              status: 'Planned',
            ),
          ],
        );
        expect(
          () =>
              TripDetailRepository(trips, FakeTrailRepository()).get('legacy'),
          throwsA(
            isA<TripNotFoundException>().having(
              (error) => error.message,
              'message',
              'Trail no longer in catalogue.',
            ),
          ),
        );
      },
    );
    test('model surfaces repository error', () async {
      final model = TripsModel(
        FakeTripRepository(failure: Exception('unavailable')),
      );
      await model.load();
      expect(model.error, contains('unavailable'));
    });
  });
  // Account тобы demo login, persistent token абстракциясы, restore, logout және loading gate-ті тексереді.
  group('Account', () {
    // MemoryTokenStore platform plugin-сіз login-нен кейін токен жазылғанын тексеруге мүмкіндік береді.
    test('valid login persists a session', () async {
      final store = MemoryTokenStore();
      final repo = FakeAuthRepository(store);
      final user = await repo.login('hiker@example.com', 'hike123');
      expect(user.email, 'hiker@example.com');
      expect(user.name, 'Bekzat Aidarkhan');
      expect(await store.read(), 'fake-session-token');
    });
    test('invalid login has a useful error', () async {
      final repo = FakeAuthRepository(MemoryTokenStore());
      expect(
        () => repo.login('wrong@example.com', 'badpass'),
        throwsA(isA<Exception>()),
      );
    });
    test('model restores an existing fake session', () async {
      final store = MemoryTokenStore()..token = 'fake-session-token';
      final model = AuthModel(FakeAuthRepository(store));
      await model.restore();
      expect(model.user?.email, 'hiker@example.com');
    });
    // Бірдей store-ды жаңа модельге беру қолданба процессі қайта қосылғанын имитациялайды.
    test(
      'new model restores a session persisted by a previous login',
      () async {
        final store = MemoryTokenStore();
        await FakeAuthRepository(store).login('hiker@example.com', 'hike123');

        final restartedModel = AuthModel(FakeAuthRepository(store));
        await restartedModel.restore();

        expect(await store.read(), 'fake-session-token');
        expect(restartedModel.user?.email, 'hiker@example.com');
      },
    );
    test('logout clears session and user', () async {
      final store = MemoryTokenStore()..token = 'fake-session-token';
      final model = AuthModel(FakeAuthRepository(store));
      await model.restore();
      await model.logout();
      expect(model.user, isNull);
      expect(await store.read(), isNull);
    });
    // Logout-тан кейін қайта жасалған модель бос қоймада authenticated күйді таппауы керек.
    test('a new model does not restore a session after logout', () async {
      final store = MemoryTokenStore();
      final firstModel = AuthModel(FakeAuthRepository(store));
      expect(await firstModel.login('hiker@example.com', 'hike123'), isTrue);
      await firstModel.logout();

      final restartedModel = AuthModel(FakeAuthRepository(store));
      await restartedModel.restore();

      expect(await store.read(), isNull);
      expect(restartedModel.user, isNull);
    });
    test(
      'session gate remains loading until token restoration completes',
      () async {
        final store = BlockingAuthTokenStore();
        final model = AuthModel(FakeAuthRepository(store));
        final restoration = model.restore();

        expect(model.loading, isTrue);
        store.token.complete(null);
        await restoration;

        expect(model.loading, isFalse);
        expect(model.user, isNull);
      },
    );
    test('model reports failed login', () async {
      final model = AuthModel(FakeAuthRepository(MemoryTokenStore()));
      expect(await model.login('x', 'bad'), isFalse);
      expect(model.error, contains('incorrect'));
    });
  });
}
