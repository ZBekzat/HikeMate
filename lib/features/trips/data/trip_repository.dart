import '../models/trip.dart';

abstract interface class TripRepository {
  Future<List<Trip>> getTrips();
  Future<Trip?> getTripById(String id);
  Future<Trip> createTrip(Trip trip);
  Future<Trip> updateTrip(Trip trip);
  Future<void> deleteTrip(String id);
}

class TripNotFoundException implements Exception {
  const TripNotFoundException(this.message);
  final String message;
  @override
  String toString() => message;
}
