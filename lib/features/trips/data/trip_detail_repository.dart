import '../../trails/data/trail_repository.dart';
import '../models/trip_with_trail.dart';
import 'trip_repository.dart';

// Екі репозиторийден сапар мен оның маршрутын тауып, деталь бетіне біріктіріп береді.
class TripDetailRepository {
  // Екі интерфейсті бөлек қабылдау Fake/live implementation-дерді бірдей composition етуге мүмкіндік береді.
  const TripDetailRepository(this.trips, this.trails);
  final TripRepository trips;
  final TrailRepository trails;
  // Алдымен Trip, содан кейін оның trailId мәнімен Trail іздейді; екеуі де міндетті.
  Future<TripWithTrail> get(String id) async {
    // Алдымен сапарды тауып, оның trailId арқылы бағытты іздейді; байланыс жоқ болса UI-д хамаарна.
    final trip = await trips.getTripById(id);
    if (trip == null) {
      throw const TripNotFoundException('This trip is gone.');
    }
    final trail = await trails.getTrailById(trip.trailId);
    if (trail == null) {
      throw TripNotFoundException('Trail no longer in catalogue.');
    }
    return TripWithTrail(trip: trip, trail: trail);
  }
}
