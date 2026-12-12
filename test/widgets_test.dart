import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:hike_mate/features/account/data/auth_token_store.dart';
import 'package:hike_mate/features/account/data/fake_auth_repository.dart';
import 'package:hike_mate/features/account/state/auth_model.dart';
import 'package:hike_mate/features/trails/data/fake_trail_repository.dart';
import 'package:hike_mate/features/trails/state/trails_model.dart';
import 'package:hike_mate/features/trails/screens/trails_screen.dart';
import 'package:hike_mate/features/trips/data/fake_trip_repository.dart';
import 'package:hike_mate/features/trips/data/trip_detail_repository.dart';
import 'package:hike_mate/features/trips/models/trip.dart';
import 'package:hike_mate/features/trips/state/trips_model.dart';
import 'package:hike_mate/features/trips/screens/trips_screen.dart';
import 'package:hike_mate/main.dart';

class PendingTokenStore implements AuthTokenStore {
  // Қалпына келтіруді тест аяқтағанша ұстап, Login-нің ерте жыпылықтамауын тексеруге қолданылады.
  final Completer<String?> token = Completer<String?>();
  @override
  Future<String?> read() => token.future;
  @override
  Future<void> write(String value) async {}
  @override
  Future<void> clear() async {}
}

// Widget tree production Provider құрылымын сақтайды, бірақ тест сыртқы API-лерді іске қоспайды.
Widget testApp({
  required Widget child,
  required AuthModel auth,
  List<Trip> trips = const [],
}) => MultiProvider(
  providers: [
    ChangeNotifierProvider.value(value: auth),
    ChangeNotifierProvider(
      create: (_) => TrailsModel(FakeTrailRepository())..load(),
    ),
    ChangeNotifierProvider(
      create: (_) => TripsModel(FakeTripRepository(initial: trips))..load(),
    ),
    Provider(
      create: (context) => TripDetailRepository(
        context.read<TripsModel>().repository,
        context.read<TrailsModel>().repository,
      ),
    ),
  ],
  child: MaterialApp(home: child),
);

void main() {
  // AuthGate тесттері сессия жоқ және restore аяқталмаған екі бастапқы сценарийді салыстырады.
  testWidgets('auth gate presents login when no session exists', (
    tester,
  ) async {
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await auth.restore();
    await tester.pumpWidget(testApp(child: const AuthGate(), auth: auth));
    expect(find.text('HikeMate'), findsOneWidget);
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('auth gate waits for session restoration before showing login', (
    tester,
  ) async {
    final tokenStore = PendingTokenStore();
    final auth = AuthModel(FakeAuthRepository(tokenStore));
    final restoration = auth.restore();
    await tester.pumpWidget(testApp(child: const AuthGate(), auth: auth));

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(find.text('Sign in'), findsNothing);

    tokenStore.token.complete(null);
    await restoration;
    await tester.pump();
    expect(find.text('Sign in'), findsOneWidget);
  });

  testWidgets('trails screen renders catalogue data', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(testApp(child: const TrailsScreen(), auth: auth));
    await tester.pumpAndSettle();
    expect(find.text('Almaty mountain destinations'), findsOneWidget);
    expect(find.text('Kok-Zhailau Plateau'), findsOneWidget);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  // Ені шектен асқанда каталог екі карточкалы GridView болуы керек.
  testWidgets('trails screen adapts to wide layout', (tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(testApp(child: const TrailsScreen(), auth: auth));
    await tester.pumpAndSettle();
    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 2);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  // Телефон енінде бір баған қолдану карточка мәтіндерінің қысылуын азайтады.
  testWidgets('trails screen uses one column below 600 pixels', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(testApp(child: const TrailsScreen(), auth: auth));
    await tester.pumpAndSettle();
    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 1);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  // Сапарлар тізімі кең layout-та grid нұсқасын таңдайды.
  testWidgets('my trips screen adapts to wide layout', (tester) async {
    tester.view.physicalSize = const Size(900, 900);
    tester.view.devicePixelRatio = 1;
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(
      testApp(
        child: const MyTripsScreen(),
        auth: auth,
        trips: const [
          Trip(
            id: 'trip-1',
            trailId: 'almaty-kok-zhailau',
            date: '2027-06-12',
            status: 'Planned',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(GridView), findsOneWidget);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  testWidgets('my trips screen uses a list below 600 pixels', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(
      testApp(
        child: const MyTripsScreen(),
        auth: auth,
        trips: const [
          Trip(
            id: 'trip-1',
            trailId: 'almaty-kok-zhailau',
            date: '2027-06-12',
            status: 'Planned',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(ListView), findsWidgets);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  // Қауіпті әрекет батырмасы бірден жоймай, растау dialog-ын ашады.
  testWidgets('trip deletion asks for confirmation', (tester) async {
    tester.view.physicalSize = const Size(420, 900);
    tester.view.devicePixelRatio = 1;
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(
      testApp(
        child: const MyTripsScreen(),
        auth: auth,
        trips: const [
          Trip(
            id: 'trip-1',
            trailId: 'almaty-kok-zhailau',
            date: '2027-06-12',
            status: 'Planned',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kok-Zhailau Plateau'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Delete'));
    await tester.pumpAndSettle();
    expect(find.text('Delete trip?'), findsOneWidget);
    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
  });

  // Екі fake repository бір сапар мен оның бағытын detail экранда байланыстыратынын тексереді.
  testWidgets('trip details displays its joined trail', (tester) async {
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(
      testApp(
        child: const TripDetailsScreen(tripId: 'trip-1'),
        auth: auth,
        trips: const [
          Trip(
            id: 'trip-1',
            trailId: 'almaty-kok-zhailau',
            date: '2027-06-12',
            status: 'Planned',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Kok-Zhailau Plateau'), findsOneWidget);
    expect(find.text('Route geometry points: 0'), findsOneWidget);
  });

  testWidgets('trip details explains a removed legacy trail', (tester) async {
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    await tester.pumpWidget(
      testApp(
        child: const TripDetailsScreen(tripId: 'legacy'),
        auth: auth,
        trips: const [
          Trip(
            id: 'legacy',
            trailId: 'demo-1',
            date: '2027-06-12',
            status: 'Planned',
          ),
        ],
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Trail no longer in catalogue.'), findsOneWidget);
  });

  // Қажетті маршрут таңдалмаса Form validator сақтау әрекетін тоқтатуы тиіс.
  testWidgets('trip form validates trail field', (tester) async {
    final auth = AuthModel(FakeAuthRepository(MemoryTokenStore()));
    final trips = TripsModel(FakeTripRepository(initial: []));
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: auth),
          ChangeNotifierProvider.value(value: trips),
          ChangeNotifierProvider(
            create: (_) => TrailsModel(FakeTrailRepository())..load(),
          ),
        ],
        child: const MaterialApp(home: TripFormScreen()),
      ),
    );
    await tester.tap(find.text('Create trip'));
    await tester.pumpAndSettle();
    expect(find.text('Choose a trail.'), findsOneWidget);
  });
}
