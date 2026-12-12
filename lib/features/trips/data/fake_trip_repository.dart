import '../models/trip.dart';
import 'trip_repository.dart';

// Fake Mode пен сынақтарға арналған, желісіз CRUD репозиторийі.
class FakeTripRepository implements TripRepository {
  // Initial арқылы арнайы күй береді, ал әдепкі demo жазба қолданбаны бастапқыда бос көрсетпейді.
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
  // Жеке тізім репозиторий өзгерістерін сынақта бақылауға мүмкіндік береді.
  final List<Trip> _trips;
  final Object? failure;
  int _nextId = 1;
  // Қажет болса, сынақтағы қате сценарийін әр операцияда қайталайды.
  void _check() {
    if (failure case final e?) throw e;
  }

  @override
  Future<List<Trip>> getTrips() async {
    // Көшірме берілмейді, оның орнына өзгермейтін көрініс — сыртқы код тізімді бұза алмайды.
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
    // Fake ортада сервер жоқ болғандықтан детерминдік жергілікті ID беріледі.
    _check();
    final created = trip.copyWith(id: 'new-${_nextId++}');
    _trips.add(created);
    return created;
  }

  @override
  Future<Trip> updateTrip(Trip trip) async {
    // Индекс табылмаса жалған insert жасамай, нақты not-found жағдайын көрсетеді.
    _check();
    final i = _trips.indexWhere((t) => t.id == trip.id);
    if (i < 0) throw TripNotFoundException('Trip ${trip.id} was not found.');
    _trips[i] = trip;
    return trip;
  }

  @override
  Future<void> deleteTrip(String id) async {
    // Сәйкес жазба табылып, өшкеннен кейін ғана Future сәтті аяқталады.
    _check();
    final index = _trips.indexWhere((t) => t.id == id);
    if (index < 0) {
      throw TripNotFoundException('Trip $id was not found.');
    }
    _trips.removeAt(index);
  }
}
