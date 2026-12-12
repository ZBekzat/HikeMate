import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../../../core/widgets/common_views.dart';
import '../../trails/models/trail.dart';
import '../../trails/state/trails_model.dart';
import '../../trips/data/trip_detail_repository.dart';
import '../models/trip.dart';
import '../state/trips_model.dart';

// Сақталған сапарларды көрсетіп, мәртебе бойынша сүзуге және жаңа жоспар ашуға мүмкіндік береді.
class MyTripsScreen extends StatefulWidget {
  // Сүзгі мәні экранға тиесілі болғандықтан, таңдалған мәртебені StatefulWidget күйі ұстайды.
  const MyTripsScreen({super.key});
  @override
  State<MyTripsScreen> createState() => _MyTripsScreenState();
}

class _MyTripsScreenState extends State<MyTripsScreen> {
  // 'All' барлық сапарды көрсетеді, басқа мән Trip.status-қа дәл салыстырылады.
  String filter = 'All';
  @override
  Widget build(BuildContext context) {
    // saving күйін бақылау FAB пен өшіру әрекеттерін қатар сұраудан қорғайды.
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
                  // Жүктеу мен қате күйлері тізім сүзгісіне дейін шешіліп, пайдаланушыға анық көрініс береді.
                  if (model.loading) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  if (model.error != null) {
                    return ErrorPanel(
                      message: model.error ?? 'Could not load trips.',
                      retry: model.load,
                    );
                  }
                  // Статус сүзгісі тек көрсетілімге әсер етеді; модельдегі жазбалар өзгермейді.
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
                  // Кең экранда тор, тар телефонда тік тізім қолданылады.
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
  // Сапар карточкасы маршрут атауын бөлек TrailsModel-ден тауып, күн-күйімен бірге көрсетеді.
  const TripTile({required this.trip, super.key});
  final Trip trip;
  @override
  Widget build(BuildContext context) {
    // trailId арқылы каталогтағы атауды табады; каталог жүктелмесе уақытша атау көрсетіледі.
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
  // Бір экран жаңа және бар сапарға қолданылады; trip null болуы режимді анықтайды.
  const TripFormScreen({this.trip, this.trailId, super.key});
  final Trip? trip;
  final String? trailId;
  @override
  State<TripFormScreen> createState() => _TripFormScreenState();
}

class _TripFormScreenState extends State<TripFormScreen> {
  // GlobalKey Form-ның validate циклін шақыруға және қателерді дұрыс өріспен байланыстыруға керек.
  final form = GlobalKey<FormState>();
  // Алдын ала таңдалған бағыт пен бастапқы жоспар параметрлері форманың бастапқы мәні болады.
  late String? trailId = widget.trip?.trailId ?? widget.trailId;
  late String status = widget.trip?.status ?? 'Planned';
  late DateTime date =
      DateTime.tryParse(widget.trip?.date ?? '') ??
      DateTime.now().add(const Duration(days: 1));
  late final notes = TextEditingController(text: widget.trip?.notes ?? '');
  Trail? _resolvedSelectedTrail;
  // Каталогта жоқ ескі OSM бағытын бір рет lookup жасап, таңдаулы қатарға қосады.
  bool _startedTrailLookup = false;
  bool _trailLookupFailed = false;

  @override
  // Өңделіп жатқан сапардың trailId каталогта жоқ болса, маршрут дерегін репозиторийден іздейді.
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

  // Сақталған OSM маршруттары ағымдағы каталогта болмаса да таңдалғанын көрсетуге тырысады.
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
    // Notes контроллері осы State-ке тиесілі, сондықтан экран жабылғанда босатылады.
    notes.dispose();
    super.dispose();
  }

  String get formattedDate =>
      '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
  // Форманы тексеріп, жаңа Trip жасап, create не update шақыруын таңдайды.
  Future<void> save(TripsModel model) async {
    final selectedTrailId = trailId;
    if (!(form.currentState?.validate() ?? false) || selectedTrailId == null) {
      // Validator немесе маршрут таңдауы өтпесе CRUD сұрауы мүлде орындалмайды.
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
      // Сол Trip объект пішіні қолданылады; id бар-жоғына қарай create/update таңдалады.
      if (widget.trip == null) {
        await model.create(trip);
      } else {
        await model.update(trip);
      }
      if (mounted) Navigator.pop(context);
    } catch (error) {
      // Сақтау қатесі экранды жаппай Snackbar арқылы көрсетіліп, енгізілген мәтін сақталады.
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.toString())));
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    // Каталогта табылған немесе lookup арқылы шешілген маршруттар dropdown көзі болады.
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
                // DatePicker жабылғанша await күтіп, тек пайдаланушы нақты күн таңдаса күйін өзгертеді.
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
                // null таңдауы status-ты өшірмеуі үшін тек нақты мән қабылданады.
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
              // Сақтау аяқталғанда Consumer батырманы қайта қосып, loading белгісін жояды.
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
  // ID-мен асинхронды joined detail оқиды; модель өзгерсе FutureBuilder қайта сұрайды.
  const TripDetailsScreen({required this.tripId, super.key});
  final String tripId;
  // Жою қайтымсыз болғандықтан, сервер/модельге өтпей тұрып пайдаланушы растауын сұрайды.
  Future<void> remove(BuildContext context, Trip trip) async {
    final confirmed = await showDialog<bool>(
      // Пайдаланушы бас тартса dialog null/false береді де, жою орындалмай деталь беті қалады.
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
      // Сервер сәтті өшірсе ғана detail pop; қате болса Snackbar көрсетіледі.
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
  // TripDetailRepository біріктірген сапар мен маршрутты көрсетіп, өңдеу/жою батырмаларын ұсынады.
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
