import '../../trails/models/trail.dart';
import 'trip.dart';

// Сапар жазбасын оның trailId арқылы табылған Trail дерегімен біріктіреді.
class TripWithTrail {
  // Detail репозиторийі екі дерек көзін жинап, UI-ға сәйкестігін тексерілген жұп береді.
  const TripWithTrail({required this.trip, required this.trail});
  // Trip жоспар/күнді, Trail ал маршрут атауы мен координатты ұстайды.
  final Trip trip;
  final Trail trail;
}
