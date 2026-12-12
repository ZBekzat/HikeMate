import '../models/trail.dart';
import 'trail_repository.dart';

// Сынақ пен Fake Mode үшін желісіз TrailRepository іске асырылымы.
class FakeTrailRepository implements TrailRepository {
  FakeTrailRepository({this.delay = Duration.zero, this.failure});
  final Duration delay;
  // failure берілсе интерфейс қатесін offline сценарийінсіз-ақ тексеруге болады.
  final Object? failure;

  // Алматы маңындағы тоғыз тексерілген орынның каталог деректері осында сақталады.
  /// Destination pins curated for the Almaty mountain area. Route geometry is
  /// intentionally empty until a verified track is available.
  static const List<Trail> destinations = [
    // Координат pin үшін; қашықтық пен өрлеу сипаттамасы ғана бар, расталмаған GPS сызығы қосылмайды.
    Trail(
      id: 'almaty-kok-zhailau',
      name: 'Kok-Zhailau Plateau',
      category: 'Plateau',
      nameRu: 'Кок-Жайляу',
      nameKk: 'Көкжайлау',
      altName: 'Kok Zhailau',
      description: 'A broad mountain plateau between the Small and Big Almaty gorges, also known locally as Kөкжайлау.',
      latitude: 43.14239,
      longitude: 77.00433,
      distanceKm: 5.7,
      elevationGainM: 917,
      routeContext: 'One published GPS route from Ak-Bulak, one way; other route variants differ.',
      searchAliases: ['Кок-Жайлау', 'Көкжайлау'],
    ),
    // Furmanov үшін жарияланған бағыт өлшемдері жуық мән, сондықтан routeContext дерек шегін түсіндіреді.
    Trail(
      id: 'almaty-furmanov',
      name: 'Furmanov Peak',
      category: 'Peak',
      nameRu: 'Пик Фурманова',
      nameKk: 'Фурманов шыңы',
      altName: 'Furmanov',
      description: 'A popular summit above Medeu with wide views over the city and surrounding ranges. Summit elevation is about 3,053 m.',
      latitude: 43.14990,
      longitude: 77.11567,
      distanceKm: 14.5,
      elevationGainM: 1360,
      difficulty: 'Moderate–Hard',
      routeContext: 'Approximate return route from Medeu via Kimasar; published sources give a 14–15 km range.',
      searchAliases: ['Фурманова', 'Пик Фурманова'],
    ),
    // Сарқырамалардың атауы мен тілдік alias-тері локалдық іздеуді де қолдайды.
    Trail(
      id: 'almaty-butakovsky',
      name: 'Butakovsky Waterfall',
      category: 'Waterfall',
      nameRu: 'Бутаковский водопад',
      nameKk: 'Бутаков сарқырамасы',
      altName: 'Butakovka Waterfall',
      description:
          'A waterfall in Butakovka Gorge, with a cascade about 30 m high.',
      latitude: 43.17231,
      longitude: 77.11401,
      distanceKm: 5,
      elevationGainM: 370,
      difficulty: 'Easy',
      routeContext: 'Approximate return walk from the end of the paved road in Butakovka Gorge.',
      searchAliases: ['Бутаковский', 'Бутаковка', 'Бутаковский водопад'],
    ),
    Trail(
      id: 'almaty-gorelnik',
      name: 'Gorelnik Upper Waterfall',
      category: 'Waterfall',
      nameRu: 'Верхний водопад Горельник',
      nameKk: 'Горельник жоғарғы сарқырамасы',
      altName: 'Gorelnik Waterfall',
      description: 'The upper waterfall in Gorelnik side valley; the falls are around 2,400–2,500 m elevation.',
      latitude: 43.12051,
      longitude: 77.05399,
      distanceKm: 7.2,
      elevationGainM: 650,
      difficulty: 'Easy',
      routeContext: 'Approximate route from the forester’s house on the Medeu–Shymbulak road; published distance and ascent.',
      searchAliases: ['Горельник', 'верхний водопад Горельник'],
    ),
    Trail(
      id: 'almaty-kimasar',
      name: 'Kimasar Waterfall',
      category: 'Waterfall',
      nameRu: 'Водопад Кимасар',
      nameKk: 'Қимасар сарқырамасы',
      altName: 'Waterfall of Wishes',
      description: 'A small waterfall in Kimasar Gorge, also called the Waterfall of Wishes; about 5 m high.',
      latitude: 43.15810,
      longitude: 77.09825,
      difficulty: 'Easy',
      searchAliases: ['Кимасар', 'Кімасар', 'Водопад желаний'],
    ),
    Trail(
      id: 'almaty-big-almaty-lake',
      name: 'Big Almaty Lake',
      category: 'Lake',
      nameRu: 'Большое Алматинское озеро',
      nameKk: 'Үлкен Алматы көлі',
      altName: 'BAO',
      description: 'A high-altitude lake in the Big Almaty Gorge, at about 2,511 m elevation. Route distance depends on current access and trailhead.',
      latitude: 43.04661,
      longitude: 76.98357,
      searchAliases: ['Большое Алматинское озеро', 'БАО', 'Үлкен Алматы көлі'],
    ),
    Trail(
      id: 'almaty-kumbel',
      name: 'Kumbel Peak',
      category: 'Peak',
      nameRu: 'Пик Кумбель',
      nameKk: 'Күмбел шыңы',
      altName: 'Kumbel',
      description:
          'A high summit in the Kok-Zhailau range, about 3,280 m elevation.',
      latitude: 43.12016,
      longitude: 77.03074,
      distanceKm: 28,
      elevationGainM: 1987,
      difficulty: 'Hard',
      routeContext: 'Long return route from Ak-Bulak via Kok-Zhailau and Three Brothers; route-specific published figures.',
      searchAliases: ['Кумбель', 'Күмбел'],
    ),
    Trail(
      id: 'almaty-three-brothers',
      name: 'Three Brothers Viewpoint',
      category: 'Viewpoint',
      nameRu: 'Три брата',
      nameKk: 'Үш ағайынды',
      altName: 'Three Brothers',
      description: 'A trio of rocky formations and viewpoint at about 2,860 m elevation.',
      latitude: 43.127825,
      longitude: 77.013213,
      searchAliases: ['Три брата', 'Үш ағайынды'],
    ),
    Trail(
      id: 'almaty-panorama',
      name: 'Panorama Peak',
      category: 'Peak',
      nameRu: 'Пик Панорама',
      nameKk: 'Панорама шыңы',
      altName: 'Panorama',
      description: 'A high viewpoint above Medeu, with a summit elevation of about 3,260 m.',
      latitude: 43.142875,
      longitude: 77.116720,
      searchAliases: ['Панорама', 'Пик Панорама'],
    ),
  ];

  // Сынақтарда кешігуді немесе желі қатесін қайталауға мүмкіндік береді.
  Future<void> _wait() async {
    // Жасанды кідіріс тек тесттерге асинхронды UI күйін көрсету үшін беріледі.
    if (delay > Duration.zero) await Future<void>.delayed(delay);
    if (failure case final error?) throw error;
  }

  @override
  // Бос сұрауда барлық орындарды, ал мәтін енгізілгенде атаулар мен баламаларға сайларын береді.
  Future<List<Trail>> getTrails({String query = ''}) async {
    await _wait();
    final q = query.trim().toLowerCase();
    if (q.isEmpty) return destinations;
    return destinations
        .where((trail) {
          return trail.name.toLowerCase().contains(q) ||
              trail.nameRu?.toLowerCase().contains(q) == true ||
              trail.nameKk?.toLowerCase().contains(q) == true ||
              trail.altName?.toLowerCase().contains(q) == true ||
              trail.searchAliases.any(
                (alias) => alias.toLowerCase().contains(q),
              );
        })
        .toList(growable: false);
  }

  @override
  Future<Trail?> getTrailById(String id) async {
    await _wait();
    // Каталог ішінде ID бірегей, табылмаса null — жаңа объект ойлап жасалмайды.
    for (final trail in destinations) {
      if (trail.id == id) return trail;
    }
    return null;
  }

  @override
  Future<WeatherSummary?> getWeather(String trailId) async {
    // Demo Trail ауа райын ұстаса ғана қайтарады; forecast UI үшін бөлек WeatherRepository қолданылады.
    await _wait();
    final trail = await getTrailById(trailId);
    return trail?.weather;
  }
}
