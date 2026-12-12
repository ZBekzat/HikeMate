import '../../../core/api/api_client.dart';
import '../../../core/api/api_exception.dart';
import '../models/trip.dart';
import 'trip_repository.dart';

// Mixed Mode-та MockAPI-дің /trips коллекциясына GET, POST, PUT және DELETE сұрауларын орындайды.
class ApiTripRepository implements TripRepository {
  // Бір ApiClient беріледі; host пен timeout баптаулары composition root-та ортақ шешілген.
  const ApiTripRepository(this.client);
  final ApiClient client;
  static const _collectionPath = '/trips';

  @override
  // GET коллекциясын JSON тізімі ретінде тексеріп, әр элементті Trip-ке түрлендіреді.
  Future<List<Trip>> getTrips() async {
    final response = await client.get(_collectionPath);
    if (response is! List<Object?>) {
      throw const BadResponseException('Trips response must be a JSON array.');
    }
    return response.map(_parseTrip).toList(growable: false);
  }

  @override
  Future<Trip?> getTripById(String id) async => _parseTrip(
    // Жол сегментіндегі арнайы таңбалар encode болып, бөтен endpoint жолын құра алмайды.
    await client.get('$_collectionPath/${Uri.encodeComponent(id)}'),
    expectedId: id,
  );

  @override
  // POST кезінде id жіберілмейді: жаңа id-ні сервер өзі жасайды.
  Future<Trip> createTrip(Trip trip) async {
    final body = trip.toJson()..remove('id');
    final response = await client.post(_collectionPath, body);
    return _parseTrip(response);
  }

  @override
  // PUT белгілі id жазбасын толық жаңартып, жауапта сол id сақталғанын тексереді.
  Future<Trip> updateTrip(Trip trip) async {
    final response = await client.put(
      '$_collectionPath/${Uri.encodeComponent(trip.id)}',
      trip.toJson(),
    );
    return _parseTrip(response, expectedId: trip.id);
  }

  @override
  // DELETE сұрауы серверден сапар жазбасын жояды.
  Future<void> deleteTrip(String id) =>
      // DELETE-тің 204 бос жауабы үшін объект парсинг қажет емес.
      client.delete('$_collectionPath/${Uri.encodeComponent(id)}');

  // Сервер жауабындағы объект пен id-ді тексеріп, қате JSON-ды BadResponse қатесіне айналдырады.
  Trip _parseTrip(Object? value, {String? expectedId}) {
    if (value is! Map) {
      // Array/text жауабын Trip ретінде қабылдамай, бірдей домендік API қатесіне айналдырады.
      throw const BadResponseException('Trip response must be a JSON object.');
    }
    try {
      final json = Map<String, Object?>.from(value);
      final id = json['id'];
      if (id is! String || id.isEmpty) {
        throw const BadResponseException(
          'Trip response is missing its server ID.',
        );
      }
      if (expectedId != null && id != expectedId) {
        throw const BadResponseException(
          'Trip response ID does not match the requested record.',
        );
      }
      return Trip.fromJson(json);
    } on TypeError {
      throw const BadResponseException('Trip response has invalid fields.');
    } on FormatException {
      throw const BadResponseException('Trip response has invalid fields.');
    }
  }
}
