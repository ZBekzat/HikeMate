import '../../trails/data/trail_repository.dart';
import '../models/trip_with_trail.dart';
import 'trip_repository.dart';

class TripDetailRepository {
  const TripDetailRepository(this.trips, this.trails);
  final TripRepository trips;
  final TrailRepository trails;
  Future<TripWithTrail> get(String id) async {
    final trip = await trips.getTripById(id);
    if (trip == null) {
      throw const TripNotFoundException('This trip is gone.');
    }
    final trail = await trails.getTrailById(trip.trailId);
    if (trail == null) {
      throw TripNotFoundException(
        'The trail linked to this trip is unavailable.',
      );
    }
    return TripWithTrail(trip: trip, trail: trail);
  }
}
