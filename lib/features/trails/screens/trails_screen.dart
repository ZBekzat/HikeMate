import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/common_views.dart';
import '../../trips/screens/trips_screen.dart';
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
  String difficulty = 'All';
  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Find your trail'),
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
              onChanged: (value) =>
                  context.read<TrailsModel>().load(search: value),
              decoration: InputDecoration(
                hintText: 'Search trails',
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
            values: const ['All', 'Easy', 'Moderate', 'Hard'],
            selected: difficulty,
            onSelect: (v) => setState(() => difficulty = v),
          ),
          Expanded(
            child: Consumer<TrailsModel>(
              builder: (context, model, _) {
                if (model.loading) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (model.error != null) {
                  return ErrorPanel(
                    message: model.error ?? 'Could not load trails.',
                    retry: model.load,
                  );
                }
                final trails = model.trails
                    .where(
                      (t) => difficulty == 'All' || difficulty == t.difficulty,
                    )
                    .toList();
                if (trails.isEmpty) {
                  return EmptyPanel(
                    message: 'No trails match your search.',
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
                    mainAxisExtent: 190,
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
            const SizedBox(height: 10),
            Text(
              trail.description,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
            const Spacer(),
            Wrap(
              spacing: 14,
              children: [
                Text('${trail.distanceKm?.toStringAsFixed(1) ?? '—'} km'),
                Text('${trail.elevationGainM?.round() ?? '—'} m ascent'),
                Text(trail.difficulty ?? 'Unrated'),
              ],
            ),
          ],
        ),
      ),
    ),
  );
}

class TrailDetailsScreen extends StatelessWidget {
  const TrailDetailsScreen({required this.trail, super.key});
  final Trail trail;
  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Trail details')),
    body: ListView(
      padding: const EdgeInsets.all(20),
      children: [
        Text(trail.name, style: Theme.of(context).textTheme.headlineMedium),
        const SizedBox(height: 12),
        Text(trail.description),
        const SizedBox(height: 18),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(18),
            child: Wrap(
              spacing: 18,
              runSpacing: 12,
              children: [
                Text(
                  'Distance  ${trail.distanceKm?.toStringAsFixed(1) ?? '—'} km',
                ),
                Text('Ascent  ${trail.elevationGainM?.round() ?? '—'} m'),
                Text('Difficulty  ${trail.difficulty ?? 'Unavailable'}'),
                Text('Network  ${trail.network ?? 'Unavailable'}'),
              ],
            ),
          ),
        ),
        if (trail.geometry.length > 1)
          SizedBox(
            height: 240,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(18),
              child: FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(trail.latitude, trail.longitude),
                  initialZoom: 11,
                ),
                children: [
                  Container(
                    color: Theme.of(context)
                        .colorScheme
                        .surfaceContainerHighest,
                  ),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: trail.geometry
                            .map(
                              (point) =>
                                  LatLng(point.latitude, point.longitude),
                            )
                            .toList(),
                        color: _forest,
                        strokeWidth: 4,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        Card(
          child: ListTile(
            leading: const Icon(Icons.map_outlined),
            title: Text(
              'Demo route · ${trail.geometry.length} geometry points',
            ),
            subtitle: Text(
              'Approx. geometry length ${trail.geometryLengthKm.toStringAsFixed(1)} km. External map tiles are not needed.',
            ),
          ),
        ),
        if (trail.weather != null)
          Card(
            child: ListTile(
              leading: const Icon(Icons.wb_sunny_outlined),
              title: Text(
                '${trail.weather?.temperatureC?.round() ?? '—'}°C · ${trail.weather?.precipitationProbability ?? '—'}% precipitation',
              ),
              subtitle: Text(
                'Demo weather · wind ${trail.weather?.windSpeedKmh ?? '—'} km/h',
              ),
            ),
          ),
        FilledButton.icon(
          onPressed: () => Navigator.push(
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
