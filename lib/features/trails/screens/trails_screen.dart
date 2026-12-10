import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/env.dart';
import '../../../core/widgets/common_views.dart';
import '../../trips/screens/trips_screen.dart';
import '../../trips/state/trips_model.dart';
import '../models/trail.dart';
import '../state/trails_model.dart';

const _forest = Color(0xFF173F35);

class TrailsScreen extends StatefulWidget {
  const TrailsScreen({super.key});
  @override
  State<TrailsScreen> createState() => _TrailsScreenState();
}

class _TrailsScreenState extends State<TrailsScreen> {
  final search = TextEditingController();
  String category = 'All';
  @override
  void dispose() {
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
              onChanged: (value) => context.read<TrailsModel>().search(value),
              decoration: InputDecoration(
                hintText: 'Search destinations',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  onPressed: () {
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
            child: Consumer<TrailsModel>(
              builder: (context, model, _) {
                if (model.loading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (model.error != null) {
                  return ErrorPanel(
                    message: model.error ?? 'Could not load destinations.',
                    retry: model.load,
                  );
                }
                final trails = model.trails
                    .where(
                      (trail) =>
                          category == 'All' || trail.category == category,
                    )
                    .toList();
                if (trails.isEmpty) {
                  return EmptyPanel(
                    message: model.query.trim().length == 1
                        ? 'Type at least two characters to search.'
                        : 'No destinations match your search.',
                    action: 'Clear search',
                    onPressed: () {
                      search.clear();
                      model.clearSearch();
                    },
                  );
                }
                return GridView.builder(
                  padding: const EdgeInsets.all(14),
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: constraints.maxWidth >= 600 ? 2 : 1,
                    mainAxisExtent: 250,
                    crossAxisSpacing: 14,
                    mainAxisSpacing: 14,
                  ),
                  itemCount: trails.length,
                  itemBuilder: (context, i) => TrailTile(trail: trails[i]),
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
  const TrailTile({required this.trail, super.key});
  final Trail trail;
  @override
  Widget build(BuildContext context) => Card(
    child: InkWell(
      borderRadius: BorderRadius.circular(18),
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute<void>(
          builder: (_) => TrailDetailsScreen(trail: trail),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.terrain, color: _forest),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    trail.name,
                    style: Theme.of(context).textTheme.titleLarge
                        ?.copyWith(fontWeight: FontWeight.bold),
                  ),
                ),
                const Icon(Icons.chevron_right),
              ],
            ),
            const SizedBox(height: 5),
            Text(trail.category, style: Theme.of(context).textTheme.labelLarge),
            const SizedBox(height: 8),
            Text(
              trail.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Wrap(
              spacing: 14,
              children: [
                if (trail.distanceKm != null)
                  Text('${trail.distanceKm!.toStringAsFixed(1)} km'),
                if (trail.elevationGainM != null)
                  Text('${trail.elevationGainM!.round()} m ascent'),
                if (trail.difficulty != null) Text(trail.difficulty!),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class TrailDetailsScreen extends StatelessWidget {
  const TrailDetailsScreen({
    required this.trail,
    this.showMapTiles = !Env.useFakes,
    super.key,
  });
  final Trail trail;
  final bool showMapTiles;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Destination details')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(trail.name, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 8),
        Text(trail.category, style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 12),
        Text(trail.description),
        const SizedBox(height: 18),
        if (trail.distanceKm != null ||
            trail.elevationGainM != null ||
            trail.difficulty != null ||
            trail.network != null)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Wrap(
                spacing: 18,
                runSpacing: 12,
                children: [
                  if (trail.distanceKm != null)
                    Text(
                      'Distance  ${trail.distanceKm!.toStringAsFixed(1)} km',
                    ),
                  if (trail.elevationGainM != null)
                    Text('Ascent  ${trail.elevationGainM!.round()} m'),
                  if (trail.difficulty != null)
                    Text('Difficulty  ${trail.difficulty}'),
                  if (trail.network != null) Text('Network  ${trail.network}'),
                ],
              ),
            ),
          ),
        if (trail.routeContext != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.directions_walk_outlined),
              title: const Text('Published route figures'),
              subtitle: Text(trail.routeContext!),
            ),
          ),
        TrailMapView(trail: trail, showTiles: showMapTiles),
        if (trail.geometrySegments.isEmpty)
          Card(
            child: ListTile(
              leading: const Icon(Icons.location_on_outlined),
              title: const Text('Destination location'),
              subtitle: Text(
                'Coordinates: ${trail.latitude.toStringAsFixed(5)}, ${trail.longitude.toStringAsFixed(5)}. No mapped route track was found.',
              ),
            ),
          ),
        if (trail.weather == null)
          const Card(
            child: ListTile(
              leading: Icon(Icons.cloud_off_outlined),
              title: Text('Weather not loaded'),
              subtitle: Text('No current weather data is available.'),
            ),
          )
        else
          Card(
            child: ListTile(
              leading: const Icon(Icons.wb_sunny_outlined),
              title: Text(
                '${trail.weather?.temperatureC?.round() ?? '—'}°C · ${trail.weather?.precipitationProbability ?? '—'}% precipitation',
              ),
              subtitle: Text('Wind ${trail.weather?.windSpeedKmh ?? '—'} km/h'),
            ),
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

/// Interactive OSM tile map with only source-provided route segments.
class TrailMapView extends StatelessWidget {
  static const tileUrlTemplate =
      'https://tile.openstreetmap.org/{z}/{x}/{y}.png';
  static const tileUserAgentPackageName = 'kz.bekzat.hike_mate';

  const TrailMapView({
    required this.trail,
    this.showTiles = !Env.useFakes,
    super.key,
  });
  final Trail trail;
  final bool showTiles;

  @override
  Widget build(BuildContext context) {
    final segmentPoints = trail.geometrySegments
        .where((segment) => segment.length >= 2)
        .map(
          (segment) => segment
              .map((point) => LatLng(point.latitude, point.longitude))
              .toList(growable: false),
        )
        .toList(growable: false);
    final allPoints = segmentPoints.expand((segment) => segment).toList();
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
              ),
              children: [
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
