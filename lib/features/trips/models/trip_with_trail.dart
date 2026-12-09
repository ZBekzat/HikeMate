import '../../trails/models/trail.dart';
import 'trip.dart';

class TripWithTrail {
  const TripWithTrail({required this.trip, required this.trail});
  final Trip trip;
  final Trail trail;
}
