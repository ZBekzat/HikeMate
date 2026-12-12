import '../models/trip.dart';

// CRUD (қосу, оқу, жаңарту, жою) операцияларының ортақ келісімі; экрандар серверді тікелей шақырмайды.
abstract interface class TripRepository {
  // Тізім мен нақты ID lookup; жоқ ID null қайтаруы мүмкін.
  Future<List<Trip>> getTrips();
  Future<Trip?> getTripById(String id);
  // create сервер жасаған id бар нұсқаны қайтарып, UI тізіміне сол жазба қосылады.
  Future<Trip> createTrip(Trip trip);
  // update/delete болмаған ID-ні домен қатесі ретінде илтейді.
  Future<Trip> updateTrip(Trip trip);
  Future<void> deleteTrip(String id);
}

// Сұралған сапар жазбасы репозиторийден табылмағанын білдіретін домен қатесі.
class TripNotFoundException implements Exception {
  const TripNotFoundException(this.message);
  final String message;
  @override
  String toString() => message;
}
