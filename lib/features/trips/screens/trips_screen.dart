import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/common_views.dart';
import '../../trails/models/trail.dart';
import '../../trails/state/trails_model.dart';
import '../../trips/data/trip_detail_repository.dart';
import '../models/trip.dart';
import '../state/trips_model.dart';

class MyTripsScreen extends StatefulWidget {
  const MyTripsScreen({super.key});
  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> {
  String filter = 'All';
  @override
  Widget build(BuildContext context) {
    final operationInFlight = context.watch<TripsModel>().saving;
    return Scaffold(
      appBar: AppBar(
        title: const Text('My trips'),
        actions: [
          IconButton(
            onPressed: () => context.read<TripsModel>().load(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: operationInFlight
            ? null
            : () => Navigator.push(
                context,
                MaterialPageRoute<void>(builder: (_) => const TripFormScreen()),
              ),
        icon: const Icon(Icons.add),
        label: const Text('Plan trip'),
      ),
      body: LayoutBuilder(
        builder: (context, constraints) => Column(
          children: [
            FilterRow(
              values: ['All', ...Trip.statuses],
              selected: filter,
              onSelect: (v) => setState(() => filter = v),
            ),
            Expanded(
              child: Consumer<TripsModel>(
                builder: (context, model, _) {
                  if (model.loading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (model.error != null) {
                    return ErrorPanel(
                      message: model.error ?? 'Could not load trips.',
                      retry: model.load,
                    );
                  }
                  final trips = model.trips
                      .where((t) => filter == 'All' || t.status == filter)
                      .toList();
                  if (trips.isEmpty) {
                    return EmptyPanel(
                      message:
                          'No trips here yet. Start planning your next hike.',
                      action: 'Create trip',
                      enabled: !model.saving,
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute<void>(
                          builder: (_) => const TripFormScreen(),
                        ),
                      ),
                    );
                  }
                  if (constraints.maxWidth >= 600) {
                    return GridView.builder(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 40,
                        vertical: 16,
                      ),
                      gridDelegate:
                          const SliverGridDelegateWithFixedCrossAxisCount(
                            crossAxisCount: 2,
                            mainAxisExtent: 100,
                            crossAxisSpacing: 16,
                            mainAxisSpacing: 12,
                          ),
                      itemCount: trips.length,
                      itemBuilder: (context, i) => TripTile(trip: trips[i]),
                    );
                  }
                  return ListView.builder(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 12,
                    ),
                    itemCount: trips.length,
                    itemBuilder: (context, i) => TripTile(trip: trips[i]),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TripTile extends StatelessWidget {
  const TripTile({required this.trip, super.key});
  final Trip trip;
  @override
  Widget build(BuildContext context) {
    final trailsModel = context.watch<TrailsModel>();
    final trails = trailsModel.catalogue.where((t) => t.id == trip.trailId);
    final trail = trails.isEmpty ? null : trails.first;
    return Card(
      child: ListTile(
        leading: const Icon(Icons.hiking),
        title: Text(
          trail?.name ??
              (trip.trailId.startsWith('osm:')
                  ? 'Saved OpenStreetMap trail'
                  : trailsModel.loaded
                  ? 'Trail no longer in catalogue'
                  : 'Loading trail…'),
        ),
        subtitle: Text('${trip.date} · ${trip.status}'),
        trailing: const Icon(Icons.chevron_right),
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(
            builder: (_) => TripDetailsScreen(tripId: trip.id),
          ),
        ),
      ),
    );
  }
}

class TripFormScreen extends StatefulWidget {
  const TripFormScreen({this.trip, this.trailId, super.key});
  final Trip? trip;
  final String? trailId;
  @override
  State<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends State<TripFormScreen> {
  final form = GlobalKey<FormState>();
  late String? trailId = widget.trip?.trailId ?? widget.trailId;
  late String status = widget.trip?.status ?? 'Planned';
  late DateTime date =
      DateTime.tryParse(widget.trip?.date ?? '') ??
      DateTime.now().add(const Duration(days: 1));
  late final notes = TextEditingController(text: widget.trip?.notes ?? '');
  Trail? _resolvedSelectedTrail;
  bool _startedTrailLookup = false;
  bool _trailLookupFailed = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_startedTrailLookup) return;
    _startedTrailLookup = true;
    final selectedId = trailId;
    if (selectedId == null) return;
    final trailsModel = context.read<TrailsModel>();
    if (trailsModel.catalogue.any((trail) => trail.id == selectedId)) return;
    unawaited(_resolveSelectedTrail(trailsModel, selectedId));
  }

  Future<void> _resolveSelectedTrail(
    TrailsModel trailsModel,
    String selectedId,
  ) async {
    try {
      final trail = await trailsModel.repository.getTrailById(selectedId);
      if (mounted && trail != null) {
        setState(() => _resolvedSelectedTrail = trail);
      }
    } catch (_) {
      if (mounted) setState(() => _trailLookupFailed = true);
    }
  }

  @override
  void dispose() {
    notes.dispose();
    super.dispose();
  }

  String get formattedDate =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  Future<void> save(TripsModel model) async {
    final selectedTrailId = trailId;
    if (!(form.currentState?.validate() ?? false) || selectedTrailId == null) {
      return;
    }
    final trip = Trip(
      id: widget.trip?.id ?? '',
      trailId: selectedTrailId,
      date: formattedDate,
      status: status,
      notes: notes.text.trim().isEmpty ? null : notes.text.trim(),
      createdAt: widget.trip?.createdAt,
    );
    try {
      if (widget.trip == null) {
        await model.create(trip);
      } else {
        await model.update(trip);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final trailsModel = context.watch<TrailsModel>();
    final availableTrails = trailsModel.catalogue.toList();
    if (_resolvedSelectedTrail != null &&
        !availableTrails.any(
          (trail) => trail.id == _resolvedSelectedTrail!.id,
        )) {
      availableTrails.add(_resolvedSelectedTrail!);
    }
    final trailItems = availableTrails
        .map(
          (trail) => DropdownMenuItem(value: trail.id, child: Text(trail.name)),
        )
        .toList();
    if (trailId != null &&
        !availableTrails.any((trail) => trail.id == trailId)) {
      trailItems.add(
        DropdownMenuItem(
          value: trailId,
          enabled: false,
          child: Text(
            _trailLookupFailed
                ? 'Saved trail could not be loaded'
                : trailsModel.loaded
                ? 'Trail no longer in catalogue'
                : 'Loading saved trail…',
          ),
        ),
      );
    }
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.trip == null ? 'Plan a trip' : 'Edit trip'),
      ),
      body: Form(
        key: form,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            DropdownButtonFormField<String>(
              initialValue: trailId,
              decoration: const InputDecoration(
                labelText: 'Trail',
                border: OutlineInputBorder(),
              ),
              items: trailItems,
              onChanged: (v) => setState(() => trailId = v),
              validator: (v) => v == null ? 'Choose a trail.' : null,
            ),
            const SizedBox(height: 14),
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Date'),
              subtitle: Text(formattedDate),
              trailing: const Icon(Icons.calendar_month),
              onTap: () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: date,
                  firstDate: DateTime(2000),
                  lastDate: DateTime.now().add(const Duration(days: 3650)),
                );
                if (picked != null) setState(() => date = picked);
              },
            ),
            DropdownButtonFormField<String>(
              initialValue: status,
              decoration: const InputDecoration(
                labelText: 'Status',
                border: OutlineInputBorder(),
              ),
              items: Trip.statuses
                  .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                  .toList(),
              onChanged: (v) {
                if (v != null) status = v;
              },
              validator: (v) =>
                  Trip.statuses.contains(v) ? null : 'Choose a status.',
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: notes,
              maxLines: 4,
              decoration: const InputDecoration(
                labelText: 'Notes (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 20),
            Consumer<TripsModel>(
              builder: (context, model, _) => FilledButton(
                onPressed: model.saving ? null : () => save(model),
                child: model.saving
                    ? const CircularProgressIndicator()
                    : Text(
                        widget.trip == null ? 'Create trip' : 'Save changes',
                      ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class TripDetailsScreen extends StatelessWidget {
  const TripDetailsScreen({required this.tripId, super.key});
  final String tripId;
  Future<void> remove(BuildContext context, Trip trip) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Delete trip?'),
        content: const Text('This cannot be undone.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true || !context.mounted) return;
    try {
      await context.read<TripsModel>().delete(trip.id);
      if (context.mounted) Navigator.pop(context);
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final tripsVersion = context.watch<TripsModel>().trips;
    final operationInFlight = context.watch<TripsModel>().saving;
    return FutureBuilder(
      key: ObjectKey(tripsVersion),
      future: context.read<TripDetailRepository>().get(tripId),
      builder: (context, snapshot) {
        final joined = snapshot.data;
        return Scaffold(
          appBar: AppBar(
            title: const Text('Trip details'),
            actions: [
              if (joined != null)
                IconButton(
                  tooltip: 'Edit',
                  onPressed: operationInFlight
                      ? null
                      : () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                            builder: (_) => TripFormScreen(trip: joined.trip),
                          ),
                        ),
                  icon: const Icon(Icons.edit),
                ),
              if (joined != null)
                IconButton(
                  tooltip: 'Delete',
                  onPressed: operationInFlight
                      ? null
                      : () => remove(context, joined.trip),
                  icon: const Icon(Icons.delete_outline),
                ),
            ],
          ),
          body: snapshot.connectionState == ConnectionState.waiting
              ? const Center(child: CircularProgressIndicator())
              : snapshot.hasError
              ? Center(child: Text(snapshot.error.toString()))
              : ListView(
                  padding: const EdgeInsets.all(20),
                  children: [
                    Text(
                      joined?.trail.name ?? 'Trail unavailable',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(joined?.trail.description ?? ''),
                    ListTile(
                      leading: const Icon(Icons.calendar_month),
                      title: Text(joined?.trip.date ?? ''),
                      subtitle: const Text('Planned date'),
                    ),
                    ListTile(
                      leading: const Icon(Icons.flag_outlined),
                      title: Text(joined?.trip.status ?? ''),
                      subtitle: const Text('Trip status'),
                    ),
                    if (joined?.trip.notes != null)
                      ListTile(
                        leading: const Icon(Icons.notes),
                        title: Text(joined?.trip.notes ?? ''),
                      ),
                    Text(
                      'Mapped route segments: ${joined?.trail.geometrySegments.length ?? 0}',
                    ),
                    Text(
                      'Route geometry points: ${joined?.trail.geometrySegments.fold<int>(0, (count, segment) => count + segment.length) ?? 0}',
                    ),
                  ],
                ),
        );
      },
    );
  }
}
