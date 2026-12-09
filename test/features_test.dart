import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:hike_mate/features/trails/data/fake_trail_repository.dart';
import 'package:hike_mate/features/trails/models/trail.dart';
import 'package:hike_mate/features/trails/data/trail_repository.dart';
import 'package:hike_mate/features/trails/state/trails_model.dart';
import 'package:hike_mate/features/trips/data/fake_trip_repository.dart';
import 'package:hike_mate/features/trips/data/trip_detail_repository.dart';
import 'package:hike_mate/features/trips/models/trip.dart';
import 'package:hike_mate/features/trips/state/trips_model.dart';
import 'package:hike_mate/features/account/data/auth_token_store.dart';
import 'package:hike_mate/features/account/data/fake_auth_repository.dart';
import 'package:hike_mate/features/account/state/auth_model.dart';

class PendingTrailRepository implements TrailRepository {
  final Completer<List<Trail>> result = Completer<List<Trail>>();
  @override
  Future<List<Trail>> getTrails({String query = ''}) => result.future;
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
  group('Trails', () {
    test('fake catalogue has deterministic demo data', () async {
      final repo = FakeTrailRepository();
      expect((await repo.getTrails()).length, 8);
      expect((await repo.getTrails()).first.name, 'Alpine Lake Loop');
    });
    test('search returns matching trails', () async {
      final results = await FakeTrailRepository().getTrails(query: 'pine');
      expect(
        results.map((trail) => trail.name),
        contains('Pine Ridge Traverse'),
      );
    });
    test('model loads data state', () async {
      final model = TrailsModel(FakeTrailRepository());
      await model.load();
      expect(model.loading, isFalse);
      expect(model.trails, hasLength(8));
      expect(model.error, isNull);
    });
    test('model exposes loading while the request is pending', () async {
      final repository = PendingTrailRepository();
      final model = TrailsModel(repository);
      final pending = model.load();
      expect(model.loading, isTrue);
      repository.result.complete(FakeTrailRepository.demoTrails);
      await pending;
      expect(model.loading, isFalse);
    });
    test('model exposes repository error', () async {
      final model = TrailsModel(
        FakeTrailRepository(failure: Exception('offline')),
      );
      await model.load();
      expect(model.error, contains('offline'));
    });
    test('model exposes empty search state', () async {
      final model = TrailsModel(FakeTrailRepository());
      await model.load(search: 'no such trail');
      expect(model.trails, isEmpty);
    });
    test('trail serializes geometry', () {
      final t = FakeTrailRepository.demoTrails.first;
      expect(Trail.fromJson(t.toJson()).geometry, hasLength(3));
    });
  });
  group('Trips', () {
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
    test('model surfaces repository error', () async {
      final model = TripsModel(
        FakeTripRepository(failure: Exception('unavailable')),
      );
      await model.load();
      expect(model.error, contains('unavailable'));
    });
  });
  group('Account', () {
    test('valid login persists a session', () async {
      final store = MemoryTokenStore();
      final repo = FakeAuthRepository(store);
      expect(
        (await repo.login('hiker@example.com', 'hike123')).email,
        'hiker@example.com',
      );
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
