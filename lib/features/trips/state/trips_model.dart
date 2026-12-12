import 'package:flutter/foundation.dart';

import '../data/trip_repository.dart';
import '../models/trip.dart';

// Сапарлар тізімін және жүктеу, сақтау, қате күйлерін басқаратын ортақ Provider моделі.
// ChangeNotifier өзгерістері экрандардың қайта салынуына себеп болады.
class TripsModel extends ChangeNotifier {
  // UI-дан асинхронды CRUD сұрауын бөліп, экрандарға бірдей loading/save/error күйін ұсынады.
  TripsModel(this.repository);
  final TripRepository repository;
  // trips — соңғы сәтті тізім; қате болғанда ол босатылмай, бұрынғы мән сақталады.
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
    // Экран жабылғаннан кейін бітетін async операция listener-лерді шақырмауы керек.
    if (!_disposed) notifyListeners();
  }

  // Репозиторийден ағымдағы сапарларды оқып, loading/error мәндерін жаңартады.
  Future<void> load() async {
    // Fetch басталғанда қате мәтінін тазалап, индикаторды хабарлайды.
    loading = true;
    error = null;
    _notify();
    try {
      trips = await repository.getTrips();
      if (_disposed) return;
    } catch (e) {
      // Қате UI-ға сақталады; finally loading-ті бәрібір аяқтайды.
      error = e.toString();
    } finally {
      loading = false;
      _notify();
    }
  }

  // Қайталанған сақтау әрекетін тежеп, сервер қайтарған жаңа сапарды тізімге қосады.
  Future<Trip?> create(Trip trip) async {
    // Батырманы басқанша екінші save басталса, duplicate CRUD сұрауы бөгеледі.
    if (saving) return null;
    saving = true;
    _notify();
    try {
      final t = await repository.createTrip(trip);
      // Репозиторийдің қайтарған жазбасында шын сервер ID болуы мүмкін.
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

  // Өзгерген жазбаны репозиторийге жіберіп, жергілікті тізімдегі нұсқасын ауыстырады.
  Future<Trip?> update(Trip trip) async {
    if (saving) return null;
    saving = true;
    _notify();
    try {
      final t = await repository.updateTrip(trip);
      // Тек сол ID-ді ауыстырады және detail-де таңдалған нұсқаны да жаңартады.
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

  // Жою сәтті аяқталғаннан кейін ғана сапарды интерфейстегі тізімнен алып тастайды.
  Future<void> delete(String id) async {
    if (saving) return;
    saving = true;
    _notify();
    try {
      await repository.deleteTrip(id);
      // Сервер сәтті растаған соң ғана жергілікті жол өшеді; қатеде ескі тізім сақталады.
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
