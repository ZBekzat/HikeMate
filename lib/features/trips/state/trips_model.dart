import 'package:flutter/foundation.dart';

import '../data/trip_repository.dart';
import '../models/trip.dart';

class TripsModel extends ChangeNotifier {
  TripsModel(this.repository);
  final TripRepository repository;
  List<Trip> trips = [];
  bool loading = false, saving = false;
  String? error;
  Trip? selectedTrip;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load() async {
    loading = true;
    error = null;
    _notify();
    try {
      trips = await repository.getTrips();
      if (_disposed) return;
    } catch (e) {
      error = e.toString();
    } finally {
      loading = false;
      _notify();
    }
  }

  Future<Trip?> create(Trip trip) async {
    if (saving) return null;
    saving = true;
    _notify();
    try {
      final t = await repository.createTrip(trip);
      if (_disposed) return t;
      trips = [...trips, t];
      return t;
    } catch (e) {
      error = e.toString();
      rethrow;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<Trip?> update(Trip trip) async {
    if (saving) return null;
    saving = true;
    _notify();
    try {
      final t = await repository.updateTrip(trip);
      if (_disposed) return t;
      trips = trips.map((x) => x.id == t.id ? t : x).toList();
      if (selectedTrip?.id == t.id) selectedTrip = t;
      return t;
    } catch (e) {
      error = e.toString();
      rethrow;
    } finally {
      saving = false;
      _notify();
    }
  }

  Future<void> delete(String id) async {
    if (saving) return;
    saving = true;
    _notify();
    try {
      await repository.deleteTrip(id);
      if (_disposed) return;
      trips = trips.where((t) => t.id != id).toList();
    } catch (e) {
      error = e.toString();
      rethrow;
    } finally {
      saving = false;
      _notify();
    }
  }
}
