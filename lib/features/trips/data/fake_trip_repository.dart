import '../models/trip.dart';
import 'trip_repository.dart';

class FakeTripRepository implements TripRepository {
  FakeTripRepository({List<Trip>? initial, this.failure})
    : _trips =
          initial ??
          [
            const Trip(
              id: 'trip-1',
              trailId: 'almaty-kok-zhailau',
              date: '2027-06-12',
              status: 'Planned',
              notes: 'Start early.',
            ),
          ];
  final List<Trip> _trips;
  final Object? failure;
  int _nextId = 1;
  void _check() {
    if (failure case final e?) throw e;
  }

  @override
  Future<List<Trip>> getTrips() async {
    _check();
    return List.unmodifiable(_trips);
  }

  @override
  Future<Trip?> getTripById(String id) async {
    _check();
    for (final t in _trips) {
      if (t.id == id) return t;
    }
    return null;
  }

  @override
  Future<Trip> createTrip(Trip trip) async {
    _check();
    final created = trip.copyWith(id: 'new-${_nextId++}');
    _trips.add(created);
    return created;
  }

  @override
  Future<Trip> updateTrip(Trip trip) async {
    _check();
    final i = _trips.indexWhere((t) => t.id == trip.id);
    if (i < 0) throw TripNotFoundException('Trip ${trip.id} was not found.');
    _trips[i] = trip;
    return trip;
  }

  @override
  Future<void> deleteTrip(String id) async {
    _check();
    final index = _trips.indexWhere((t) => t.id == id);
    if (index < 0) {
      throw TripNotFoundException('Trip $id was not found.');
    }
    _trips.removeAt(index);
  }
}
