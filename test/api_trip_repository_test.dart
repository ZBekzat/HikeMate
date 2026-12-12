import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:hike_mate/core/api/api_client.dart';
import 'package:hike_mate/core/api/api_exception.dart';
import 'package:hike_mate/core/storage/secure_store.dart';
import 'package:hike_mate/features/trips/data/api_trip_repository.dart';
import 'package:hike_mate/features/trips/models/trip.dart';

const _tripOne = <String, Object?>{
  // Бір JSON үлгісін GET, nullable мән және өзгертілетін өріс тесттері қайталап қолданады.
  'id': 'server-1',
  'trailId': 'demo-1',
  'date': '2027-06-12',
  'status': 'Planned',
  'notes': 'Bring water',
  'createdAt': '2027-01-02T10:30:00Z',
};

// MockClient сыртқы MockAPI орнына әр HTTP Request-ті ұстап, сценарийді қайталанымды етеді.
ApiTripRepository _repository(
  Future<http.Response> Function(http.Request request) handler,
) => ApiTripRepository(
  ApiClient(
    MockClient(handler),
    host: 'mockapi.test',
    secureStore: SecureStore(),
  ),
);

http.Response _json(Object? body, {int status = 200}) => http.Response(
  jsonEncode(body),
  status,
  headers: const {'content-type': 'application/json'},
);

void main() {
  // Топтағы сценарийлер сервердің CRUD contract-ын және API қатесін Trip моделіне айналдыруды тексереді.
  // GET list екі жазбаны оқып, server order мен статус өзгерісін сақтайды.
  test('GET list parses multiple Trip records', () async {
    final repository = _repository((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/trips');
      return _json([
        _tripOne,
        {..._tripOne, 'id': 'server-2', 'status': 'Completed'},
      ]);
    });

    final trips = await repository.getTrips();

    expect(trips, hasLength(2));
    expect(trips.map((trip) => trip.id), ['server-1', 'server-2']);
    expect(trips.last.status, 'Completed');
  });

  test('GET list handles an empty array', () async {
    final repository = _repository((_) async => _json([]));
    expect(await repository.getTrips(), isEmpty);
  });

  test('GET by ID parses one Trip', () async {
    final repository = _repository((request) async {
      expect(request.method, 'GET');
      expect(request.url.path, '/trips/server-1');
      return _json(_tripOne);
    });

    final trip = await repository.getTripById('server-1');

    expect(trip?.id, 'server-1');
    expect(trip?.trailId, 'demo-1');
  });

  // Missing resource status API қабатында NotFoundException болып шығуы керек.
  test('GET by ID surfaces a 404 as NotFoundException', () async {
    final repository = _repository(
      (_) async => _json({'message': 'missing'}, status: 404),
    );
    await expectLater(
      repository.getTripById('missing'),
      throwsA(isA<NotFoundException>()),
    );
  });

  // POST payload ID жібермейді; тек жауаптағы server ID жаңа модельге қабылданады.
  test('POST omits a client ID and keeps the server generated ID', () async {
    final repository = _repository((request) async {
      expect(request.method, 'POST');
      expect(request.url.path, '/trips');
      expect(request.headers.containsKey('Authorization'), isFalse);
      final body = jsonDecode(request.body) as Map<String, Object?>;
      expect(body.containsKey('id'), isFalse);
      expect(body['status'], 'Planned');
      return _json({...body, 'id': 'mockapi-42', 'createdAt': 'server-time'});
    });

    final created = await repository.createTrip(
      const Trip(
        id: 'client-generated-id',
        trailId: 'demo-1',
        date: '2027-06-12',
        status: 'Planned',
      ),
    );

    expect(created.id, 'mockapi-42');
    expect(created.createdAt, 'server-time');
  });

  test('PUT updates a record and preserves its existing ID', () async {
    final repository = _repository((request) async {
      expect(request.method, 'PUT');
      expect(request.url.path, '/trips/server-1');
      final body = jsonDecode(request.body) as Map<String, Object?>;
      expect(body['id'], 'server-1');
      expect(body['status'], 'Completed');
      return _json({...body, 'notes': 'Updated'});
    });

    final updated = await repository.updateTrip(
      const Trip(
        id: 'server-1',
        trailId: 'demo-1',
        date: '2027-06-12',
        status: 'Completed',
      ),
    );

    expect(updated.id, 'server-1');
    expect(updated.notes, 'Updated');
  });

  // HTTP 204-те JSON body жоқ екенін ескеріп, DELETE аяқталғанын ғана күтеді.
  test('DELETE accepts a successful empty 204 response', () async {
    final repository = _repository((request) async {
      expect(request.method, 'DELETE');
      expect(request.url.path, '/trips/server-1');
      return http.Response('', 204);
    });

    await expectLater(repository.deleteTrip('server-1'), completes);
  });

  test('nullable notes and createdAt are parsed', () async {
    final repository = _repository(
      (_) async => _json({
        'id': 'nullable-1',
        'trailId': 'demo-3',
        'date': '2027-07-01',
        'status': 'Cancelled',
        'notes': null,
        'createdAt': null,
      }),
    );

    final trip = await repository.getTripById('nullable-1');

    expect(trip?.notes, isNull);
    expect(trip?.createdAt, isNull);
    expect(trip?.status, 'Cancelled');
  });

  // Синтаксисі бұзылған server body normal API error түріне айналуы тиіс.
  test('malformed JSON becomes BadResponseException', () async {
    final repository = _repository(
      (_) async => http.Response('{bad json', 200),
    );

    await expectLater(
      repository.getTrips(),
      throwsA(isA<BadResponseException>()),
    );
  });

  test('server errors retain their status code', () async {
    final repository = _repository(
      (_) async => _json({'message': 'unavailable'}, status: 503),
    );

    await expectLater(
      repository.getTrips(),
      throwsA(
        isA<ServerException>().having(
          (error) => error.statusCode,
          'statusCode',
          503,
        ),
      ),
    );
  });
}
