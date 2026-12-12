import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/env.dart';
import '../../../core/widgets/common_views.dart';
import '../../trips/screens/trips_screen.dart';
import '../../trips/state/trips_model.dart';
import '../models/trail.dart';
import '../data/trail_repository.dart';
import '../models/weather_forecast.dart';
import '../data/weather_repository.dart';
import '../state/trail_weather_model.dart';
import '../data/overpass_trail_repository.dart';
import '../state/trails_model.dart';

const _forest = Color(0xFF173F35);

// Каталог санатына қарай түсінікті Material белгішесін таңдайды.
IconData _trailCategoryIcon(String category) =>
    switch (category.toLowerCase()) {
      'peak' => Icons.terrain,
      'waterfall' => Icons.water_drop_outlined,
      'lake' => Icons.water_outlined,
      'plateau' => Icons.landscape_outlined,
      'viewpoint' => Icons.visibility_outlined,
      'hiking route' => Icons.hiking,
      'foot route' => Icons.directions_walk_outlined,
      'mapped path segment' => Icons.route_outlined,
      _ => Icons.terrain,
    };

// Қашықтық, биіктік және күрделілік сияқты қысқа мәліметтерді бір стильде көрсетеді.
class _TrailMetric extends StatelessWidget {
  // Карточка және detail тақырыбы пайдаланатын белгі мен дайын мәтінді бір стильде салады.
  const _TrailMetric({required this.icon, required this.label});

  final IconData icon;
  final String label;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    return DecoratedBox(
      decoration: BoxDecoration(
        color: colors.secondaryContainer.withValues(alpha: 0.65),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 14, color: colors.onSecondaryContainer),
            const SizedBox(width: 5),
            Text(label, style: Theme.of(context).textTheme.labelSmall),
          ],
        ),
      ),
    );
  }
}

// Trails экраны іздеу, санат сүзгісі және каталог тізімін біріктіреді.
class TrailsScreen extends StatefulWidget {
  // Санат таңдауын және мәтін контроллерін экран өмірлік циклімен бірге ұстайтын StatefulWidget.
  const TrailsScreen({super.key});
  @override
  State<TrailsScreen> createState() => _TrailsScreenState();
}

class _TrailsScreenState extends State<TrailsScreen> {
  // TextField контроллері экран жабылғанда dispose арқылы босатылады.
  final search = TextEditingController();
  // Санат таңдауы тек UI сүзгісі; серверге ол емес, мәтіндік query барады.
  String category = 'All';
  @override
  void dispose() {
    // Контроллер экран жабылғанда босатылады, сонда оның ішкі listener-лері қалмайды.
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Almaty mountain destinations'),
      actions: [
        IconButton(
          onPressed: () => context.read<TrailsModel>().load(),
          icon: const Icon(Icons.refresh),
        ),
      ],
    ),
    body: LayoutBuilder(
      builder: (context, constraints) => Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 8, 18, 6),
            child: TextField(
              controller: search,
              maxLength: 80,
              // Әр өзгеріс TrailsModel-ге беріледі; 700 мс debounce-ті модель өзі орындайды.
              onChanged: (value) => context.read<TrailsModel>().search(value),
              decoration: InputDecoration(
                hintText: 'Search destinations',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  onPressed: () {
                    // Контроллер мен TrailsModel query мәнін бірге тазарту экрандағы іздеуді синхрондайды.
                    search.clear();
                    context.read<TrailsModel>().clearSearch();
                  },
                  icon: const Icon(Icons.clear),
                ),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(16),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          if (!Env.useFakes)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 18, vertical: 4),
              child: Text(
                'Online route searches use a small destination area or a limited central Almaty area.',
              ),
            ),
          // Санат чиптері тек осы экрандағы көрсетілетін тізімді сүзеді.
          FilterRow(
            values: const [
              'All',
              'Plateau',
              'Peak',
              'Waterfall',
              'Lake',
              'Viewpoint',
              'Hiking route',
              'Foot route',
              'Mapped path segment',
            ],
            selected: category,
            onSelect: (value) => setState(() => category = value),
          ),
          Expanded(
            // Consumer модель күйі өзгергенде жүктеу, қате не жаңа нәтижені қайта салады.
            child: Consumer<TrailsModel>(
              builder: (context, model, _) {
                // Бірінші жүктеу жүріп, каталог бос кезде әзірге spinner ғана көрінеді.
                if (model.loading && model.trails.isEmpty) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (model.error != null && model.trails.isEmpty) {
                  // Бастапқы fetch қатесі кезінде ErrorPanel жаңа жүктеуді қайта бастауға мүмкіндік береді.
                  return ErrorPanel(
                    message: model.error ?? 'Could not load destinations.',
                    retry: model.load,
                  );
                }
                // Репозиторий нәтижелерін таңдалған санатпен экранда қосымша сүзеді.
                final trails = model.trails
                    .where(
                      (trail) =>
                          category == 'All' || trail.category == category,
                    )
                    .toList();
                return Column(
                  children: [
                    if (model.loading) const LinearProgressIndicator(),
                    // Бұрынғы нәтиже барда қате banner ретінде көрініп, қолдағы деректі өшірмейді.
                    if (model.error != null)
                      MaterialBanner(
                        content: Text(model.error!),
                        actions: [
                          TextButton(
                            onPressed: model.load,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    Expanded(
                      // Нөл нәтиже мен нақты data үшін бөлек көрініс көрсетіледі.
                      child: trails.isEmpty
                          ? EmptyPanel(
                              message: model.query.trim().length == 1
                                  ? 'Type at least two characters to search.'
                                  : (!Env.useFakes &&
                                            model.query.trim().isNotEmpty &&
                                            OverpassTrailRepository.matchingDestination(
                                                  model.query,
                                                ) ==
                                                null
                                        ? 'No routes matched in the limited central Almaty search area. Try a curated destination name or alias.'
                                        : 'No destinations match your search.'),
                              action: 'Clear search',
                              onPressed: () {
                                search.clear();
                                model.clearSearch();
                              },
                            )
                          : GridView.builder(
                              // Lazy builder тек қажет карточкаларды құрып, үлкен каталогта ресурсты үнемдейді.
                              padding: const EdgeInsets.all(14),
                              gridDelegate:
                                  SliverGridDelegateWithFixedCrossAxisCount(
                                    crossAxisCount: constraints.maxWidth >= 600
                                        ? 2
                                        : 1,
                                    mainAxisExtent: constraints.maxWidth >= 600
                                        ? 240
                                        : 220,
                                    crossAxisSpacing: 14,
                                    mainAxisSpacing: 14,
                                  ),
                              itemCount: trails.length,
                              itemBuilder: (context, i) =>
                                  TrailTile(trail: trails[i]),
                            ),
                    ),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

class TrailTile extends StatelessWidget {
  // Trail-ді атау, қысқа сипаттама және бар физикалық өлшемдерімен ықшам карточкаға түрлендіреді.
  const TrailTile({required this.trail, super.key});
  final Trail trail;
  @override
  // Карточка атауды, сипаттаманы және модельде бар маршрут мәліметтерін көрсетеді.
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      // Бүкіл таңдалған модель detail экранына беріледі, сондықтан бастапқы мәлімет қайта ізделмейді.
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TrailDetailsScreen(trail: trail),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    color: Theme.of(context).colorScheme.primaryContainer,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: SizedBox.square(
                    dimension: 46,
                    child: Icon(
                      _trailCategoryIcon(trail.category),
                      color: Theme.of(context).colorScheme.primary,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        trail.name,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.titleMedium
                            ?.copyWith(fontWeight: FontWeight.bold),
                      ),
                      Text(
                        trail.category,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.labelLarge?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              trail.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const SizedBox(height: 8),
            Wrap(
              spacing: 7,
              runSpacing: 5,
              children: [
                if (trail.distanceKm != null)
                  _TrailMetric(
                    icon: Icons.route_outlined,
                    label: '${trail.distanceKm!.toStringAsFixed(1)} km',
                  ),
                if (trail.elevationGainM != null)
                  _TrailMetric(
                    icon: Icons.trending_up,
                    label: '${trail.elevationGainM!.round()} m ascent',
                  ),
                if (trail.difficulty != null)
                  _TrailMetric(
                    icon: Icons.speed_outlined,
                    label: trail.difficulty!,
                  ),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class TrailDetailsScreen extends StatefulWidget {
  // StatefulWidget қажет: карта геометриясы экран ашылғаннан кейін асинхронды толықтырылуы мүмкін.
  const TrailDetailsScreen({
    required this.trail,
    this.showMapTiles = true,
    super.key,
  });
  // Алғашқы іздеу жауабындағы Trail бірден көрсетіледі, қосымша сұрау тек нақты way-ге арналған.
  final Trail trail;
  final bool showMapTiles;

  @override
  State<TrailDetailsScreen> createState() => _TrailDetailsScreenState();
}

// Деталь экранында жетіспейтін OSM way геометриясын бір рет жүктеп, қалған мәліметті сақтайды.
class _TrailDetailsScreenState extends State<TrailDetailsScreen> {
  // Бастапқы атрибуттар өзгермей, геометрия келгенде ғана detail көшірмесін жаңартады.
  late Trail _displayTrail = widget.trail;
  // Бір state өмірінде қайталанған build кезінде duplicate OSM lookup жібермеу жалаушалары.
  bool _geometryLoadStarted = false;
  bool _geometryLoading = false;
  bool _geometryUnavailable = false;

  @override
  void didChangeDependencies() {
    // Provider-ден репозиторийді оқуға болатын lifecycle сәтінде geometry hydration басталады.
    super.didChangeDependencies();
    _loadMissingWayGeometry();
  }

  @override
  void didUpdateWidget(covariant TrailDetailsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.trail.id != widget.trail.id) {
      // Сол экран объектісі басқа Trail алғанда алдыңғы жолдың жүктеу күйін жаңадан бастайды.
      _displayTrail = widget.trail;
      _geometryLoadStarted = false;
      _geometryLoading = false;
      _geometryUnavailable = false;
      _loadMissingWayGeometry();
    }
  }

  bool _isOsmWay(Trail trail) =>
      trail.osmType == 'way' || trail.id.startsWith('osm:way:');

  // Тек геометриясы жоқ OSM way үшін сұрау жасайды; curated орындарға желілік сұрау жібермейді.
  void _loadMissingWayGeometry() {
    final trail = widget.trail;
    if (_geometryLoadStarted ||
        !_isOsmWay(trail) ||
        trail.geometrySegments.isNotEmpty) {
      // Curated орындар мен track-і бар way үшін қосымша detail сұрауы қажет емес.
      return;
    }
    _geometryLoadStarted = true;
    _geometryLoading = true;
    unawaited(_hydrateGeometry(context.read<TrailsModel>().repository, trail));
  }

  // Деталь сұрауы сәтсіз болса да бастапқы Trail метадерегі мен карта маркері өзгеріссіз қалады.
  Future<void> _hydrateGeometry(
    TrailRepository repository,
    Trail original,
  ) async {
    try {
      // Нақты ID бойынша lookup тек бір рет жасалады, await біткен соң mounted setState-ті қорғайды.
      final detailed = await repository.getTrailById(original.id);
      if (!mounted) return;
      if (detailed == null ||
          detailed.id != original.id ||
          !detailed.geometrySegments.any((segment) => segment.length >= 2)) {
        setState(() {
          _geometryLoading = false;
          _geometryUnavailable = true;
        });
        return;
      }
      setState(() {
        _geometryLoading = false;
        // Detail жауабынан тек жол бөліктері алынады, search metadata-сы бастапқы Trail-де сақталады.
        _displayTrail = original.copyWithGeometryFrom(detailed);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _geometryLoading = false;
        _geometryUnavailable = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final trail = _displayTrail;
    return Scaffold(
      appBar: AppBar(title: const Text('Destination details')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      DecoratedBox(
                        decoration: BoxDecoration(
                          color: Theme.of(context).colorScheme.primaryContainer,
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: SizedBox.square(
                          dimension: 54,
                          child: Icon(
                            _trailCategoryIcon(trail.category),
                            size: 28,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                        ),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              trail.name,
                              style: Theme.of(context).textTheme.headlineSmall,
                            ),
                            const SizedBox(height: 3),
                            Text(
                              trail.category,
                              style: Theme.of(context).textTheme.titleMedium
                                  ?.copyWith(
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurfaceVariant,
                                  ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (trail.distanceKm != null ||
                      trail.elevationGainM != null ||
                      trail.difficulty != null ||
                      trail.network != null) ...[
                    const SizedBox(height: 16),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        if (trail.distanceKm != null)
                          _TrailMetric(
                            icon: Icons.route_outlined,
                            label: '${trail.distanceKm!.toStringAsFixed(1)} km',
                          ),
                        if (trail.elevationGainM != null)
                          _TrailMetric(
                            icon: Icons.trending_up,
                            label: '${trail.elevationGainM!.round()} m ascent',
                          ),
                        if (trail.difficulty != null)
                          _TrailMetric(
                            icon: Icons.speed_outlined,
                            label: trail.difficulty!,
                          ),
                        if (trail.network != null)
                          _TrailMetric(
                            icon: Icons.hub_outlined,
                            label: trail.network!,
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(height: 16),
          Text(trail.description),
          const SizedBox(height: 18),
          if (trail.routeContext != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.directions_walk_outlined),
                title: const Text('Published route figures'),
                subtitle: Text(trail.routeContext!),
              ),
            ),
          if (_geometryLoading)
            const Card(
              child: ListTile(
                leading: SizedBox.square(
                  dimension: 24,
                  child: CircularProgressIndicator(strokeWidth: 2),
                ),
                title: Text('Loading route geometry'),
                subtitle: Text('Showing the mapped way location meanwhile.'),
              ),
            ),
          if (_geometryUnavailable)
            const Card(
              child: ListTile(
                leading: Icon(Icons.route_outlined),
                title: Text('Route geometry unavailable'),
                subtitle: Text(
                  'The mapped way line could not be loaded. Its location marker and trail details are still available.',
                ),
              ),
            ),
          TrailMapView(trail: trail, showTiles: widget.showMapTiles),
          if (!_geometryLoading &&
              !_geometryUnavailable &&
              trail.geometrySegments.isEmpty)
            Card(
              child: ListTile(
                leading: const Icon(Icons.location_on_outlined),
                title: const Text('Destination location'),
                subtitle: Text(
                  'Coordinates: ${trail.latitude.toStringAsFixed(5)}, ${trail.longitude.toStringAsFixed(5)}. No mapped route track was found.',
                ),
              ),
            ),
          ChangeNotifierProvider(
            create: (context) =>
                TrailWeatherModel(context.read<WeatherRepository>())
                  ..load(trail),
            child: const TrailWeatherSection(),
          ),
          FilledButton.icon(
            onPressed: context.watch<TripsModel>().saving
                ? null
                : () => Navigator.push(
                    context,
                    MaterialPageRoute<void>(
                      builder: (_) => TripFormScreen(trailId: trail.id),
                    ),
                  ),
            icon: const Icon(Icons.add),
            label: const Text('Plan a trip'),
          ),
        ],
      ),
    );
  }
}

/// Interactive OSM tile map with only source-provided route segments.
class TrailWeatherSection extends StatelessWidget {
  // Өз модель күйін тыңдап, forecast мәндерін бар-жоғына қарай шартты түрде көрсетеді.
  const TrailWeatherSection({super.key});
  @override
  // Consumer ағымдағы, сағаттық және күндік болжам күйіне сай ауа райы бөлімін салады.
  Widget build(BuildContext context) => Consumer<TrailWeatherModel>(
    builder: (context, model, _) {
      // Ағымдағы, сағаттық және күндік бөлімдер бір жауап объектісінен тәуелсіз оқылады.
      final f = model.forecast;
      final w = f?.current;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Weather forecast',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: 'Refresh weather',
                onPressed: model.loading ? null : model.refresh,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),
          if (model.loading && f == null) const LinearProgressIndicator(),
          // Қате сақталған алдыңғы болжамды міндетті түрде өшірмей, Retry әрекетін ұсынады.
          if (model.error != null)
            Card(
              child: ListTile(
                title: const Text('Weather unavailable'),
                subtitle: Text(model.error!),
                trailing: TextButton(
                  onPressed: model.retry,
                  child: const Text('Retry'),
                ),
              ),
            ),
          if (f == null && !model.loading && model.error == null)
            const Text('Live weather requires mixed mode.'),
          if (f?.isDemo == true) const Text('Demo forecast — not live data'),
          // Nullable өлшемдер жоқ болса бос орынбасар мәтінімен беріліп, бүкіл карта құламайды.
          if (w != null)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(
                          WeatherCode.icon(w.weatherCode, isDay: w.isDay),
                          size: 36,
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(WeatherCode.description(w.weatherCode)),
                        ),
                        Text(
                          '${w.temperatureC?.round() ?? '—'}°C',
                          style: Theme.of(context).textTheme.headlineMedium,
                        ),
                      ],
                    ),
                    Wrap(
                      spacing: 14,
                      runSpacing: 8,
                      children: [
                        Text(
                          'Feels like ${w.apparentTemperatureC?.round() ?? '—'}°C',
                        ),
                        Text('Humidity ${w.relativeHumidity ?? '—'}%'),
                        Text('Precipitation ${w.precipitationMm ?? '—'} mm'),
                        Text('Wind ${w.windSpeedKmh ?? '—'} km/h'),
                        Text('Gusts ${w.windGustsKmh ?? '—'} km/h'),
                        Text('Direction ${w.windDirectionDegrees ?? '—'}°'),
                      ],
                    ),
                    Text(
                      'Updated ${w.time?.toLocal().toString().substring(0, 16) ?? f!.retrievedAt.toLocal().toString().substring(0, 16)}',
                    ),
                    if (f!.elevationM != null)
                      Text('API elevation: ${f.elevationM!.round()} m'),
                  ],
                ),
              ),
            ),
          // Сағаттық деректен өтіп кеткен уақытты сүзеді де, жақын сегіз жазбамен шектейді.
          if (f != null && f.hourly.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Next hours',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    ...f.hourly
                        .where(
                          (h) =>
                              h.time == null || h.time!.isAfter(DateTime.now()),
                        )
                        .take(8)
                        .map(
                          (h) => ListTile(
                            dense: true,
                            leading: Icon(WeatherCode.icon(h.weatherCode)),
                            title: Text(
                              h.time?.toLocal().toString().substring(0, 16) ??
                                  'Forecast hour',
                            ),
                            trailing: Text(
                              '${h.temperatureC?.round() ?? '—'}° · ${h.precipitationProbability ?? '—'}%',
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          // Үш күндік блок сервер ретін сақтап, ең көбі үш күнді көрсетеді.
          if (f != null && f.daily.isNotEmpty)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Three-day forecast',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    ...f.daily
                        .take(3)
                        .map(
                          (d) => ListTile(
                            dense: true,
                            leading: Icon(WeatherCode.icon(d.weatherCode)),
                            title: Text(
                              d.date?.toLocal().toString().substring(0, 10) ??
                                  'Forecast day',
                            ),
                            subtitle: Text(
                              WeatherCode.description(d.weatherCode),
                            ),
                            trailing: Text(
                              '${d.temperatureMinC?.round() ?? '—'}° / ${d.temperatureMaxC?.round() ?? '—'}°\n${d.precipitationProbabilityMax ?? '—'}% · ${d.windSpeedMaxKmh?.round() ?? '—'} km/h',
                            ),
                          ),
                        ),
                  ],
                ),
              ),
            ),
          if (f != null)
            const Text(
              'Forecast is for this location. Conditions may vary with elevation and along the route.',
            ),
          TextButton.icon(
            onPressed: () => launchUrl(Uri.parse('https://open-meteo.com/')),
            icon: const Icon(Icons.open_in_new),
            label: const Text('Weather data by Open-Meteo.com'),
          ),
          const Text(
            'Creative Commons Attribution 4.0 International (CC BY 4.0)',
          ),
        ],
      );
    },
  );
}

// OSM тайлдарын, берілген маршрут бөліктерін және таңдалған орын маркерін картада көрсетеді.
class TrailMapView extends StatelessWidget {
  // Trail-ден tile картасын, шынайы сегмент сызықтарын және орын маркерін құратын таза виджет.
  static const tileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const tileUserAgentPackageName = 'kz.bekzat.hike_mate';

  const TrailMapView({required this.trail, this.showTiles = true, super.key});
  final Trail trail;
  final bool showTiles;

  @override
  Widget build(BuildContext context) {
    // Әр сегмент жеке polyline болып қалады, сондықтан арадағы белгісіз жол ойдан қосылмайды.
    // Екі нүктеден қысқа сегмент маршрут сызығы ретінде жарамсыз; орын маркері бөлек көрсетіледі.
    final segmentPoints = trail.geometrySegments
        .where((segment) => segment.length >= 2)
        .map(
          (segment) => segment
              .map((point) => LatLng(point.latitude, point.longitude))
              .toList(growable: false),
        )
        .toList(growable: false);
    final allPoints = segmentPoints.expand((segment) => segment).toList();
    // Геометриясы болса камера барлық бөлікті қамтиды, болмаса бастапқы орталық pin координаты болады.
    final cameraFit = allPoints.length >= 2
        ? CameraFit.bounds(
            bounds: LatLngBounds.fromPoints(allPoints),
            padding: const EdgeInsets.all(36),
          )
        : null;

    return SizedBox(
      height: 320,
      child: ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Stack(
          children: [
            FlutterMap(
              options: MapOptions(
                initialCenter: LatLng(trail.latitude, trail.longitude),
                initialZoom: 13,
                initialCameraFit: cameraFit,
                backgroundColor: Theme.of(context)
                    .colorScheme
                    .surfaceContainerHighest,
              ),
              children: [
                // Тек қалыпты көрініп тұрған тайлдар сұралады; төмендегі жазу дереккөзді атайды.
                // showTiles тек карта тайлын басқарады; marker мен полилиниялар офлайн да салынуы мүмкін.
                if (showTiles)
                  TileLayer(
                    urlTemplate: tileUrlTemplate,
                    userAgentPackageName: tileUserAgentPackageName,
                  )
                else
                  ColoredBox(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                  ),
                // Әр бөлік жеке Polyline болып қалады, олардың арасына ойдан байланыс салынбайды.
                if (segmentPoints.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      for (final points in segmentPoints)
                        Polyline(
                          points: points,
                          color: _forest,
                          strokeWidth: 4,
                        ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    Marker(
                      point: LatLng(trail.latitude, trail.longitude),
                      width: 42,
                      height: 42,
                      child: const Icon(
                        Icons.location_on,
                        color: _forest,
                        size: 40,
                      ),
                    ),
                  ],
                ),
              ],
            ),
            Positioned(
              right: 4,
              bottom: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.9),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
                  child: Text(
                    '© OpenStreetMap contributors',
                    style: TextStyle(fontSize: 11, color: Colors.black87),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
