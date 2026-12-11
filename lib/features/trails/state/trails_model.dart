import 'dart:async';

import 'package:flutter/foundation.dart';

import '../../../core/api/api_exception.dart';
import '../data/trail_repository.dart';
import '../models/trail.dart';

class TrailsModel extends ChangeNotifier {
  TrailsModel(
    this.repository, {
    this.searchDebounce = const Duration(milliseconds: 700),
  });
  final TrailRepository repository;
  final Duration searchDebounce;
  List<Trail> trails = [];
  List<Trail> catalogue = [];
  List<Trail> curatedTrails = [];
  bool loaded = false;
  bool loading = false;
  String? error;
  String query = '';
  Trail? selectedTrail;
  int _request = 0;
  Timer? _debounce;
  Future<void>? _activeRequest;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    _debounce?.cancel();
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load({String? search}) async {
    _debounce?.cancel();
    if (search != null) query = search;
    final ticket = ++_request;
    await _fetch(query, ticket);
  }

  void search(String value) {
    _debounce?.cancel();
    query = value;
    error = null;
    final ticket = ++_request;
    final normalized = value.trim();
    if (normalized.isEmpty) {
      unawaited(_fetch('', ticket));
      return;
    }
    if (normalized.length < 2) {
      trails = [];
      loading = false;
      _notify();
      return;
    }
    loading = true;
    _notify();
    _debounce = Timer(searchDebounce, () {
      unawaited(_fetch(normalized, ticket));
    });
  }

  Future<void> _fetch(String requestedQuery, int ticket) async {
    if (ticket == _request && !_disposed) {
      loading = true;
      error = null;
      _notify();
    }
    final activeRequest = _activeRequest;
    if (activeRequest != null) await activeRequest;
    if (ticket != _request || _disposed) return;
    final turn = Completer<void>();
    final turnFuture = turn.future;
    _activeRequest = turnFuture;
    try {
      final result = await repository.getTrails(query: requestedQuery);
      if (ticket != _request || _disposed) return;
      trails = result;
      loaded = true;
      if (requestedQuery.trim().isEmpty) {
        curatedTrails = result
            .where((trail) => trail.id.startsWith('almaty-'))
            .toList(growable: false);
      }
      final knownById = {for (final trail in catalogue) trail.id: trail};
      for (final trail in result) {
        knownById[trail.id] = trail;
      }
      catalogue = knownById.values.toList(growable: false);
    } catch (e) {
      if (ticket != _request || _disposed) return;
      error = _searchError(e);
      if (curatedTrails.isNotEmpty) {
        final needle = requestedQuery.trim().toLowerCase();
        final matches = curatedTrails
            .where((trail) {
              final names = <String>{
                trail.name,
                if (trail.nameRu != null) trail.nameRu!,
                if (trail.nameKk != null) trail.nameKk!,
                if (trail.altName != null) trail.altName!,
                ...trail.searchAliases,
              };
              return names.any((name) => name.toLowerCase().contains(needle));
            })
            .toList(growable: false);
        trails = matches.isEmpty ? curatedTrails : matches;
      }
    } finally {
      if (ticket == _request && !_disposed) {
        loading = false;
        _notify();
      }
      if (identical(_activeRequest, turnFuture)) _activeRequest = null;
      turn.complete();
    }
  }

  String _searchError(Object error) {
    if (error is RateLimitException) {
      return 'The Overpass service is rate-limiting searches. Curated destinations remain available; wait a little before retrying.';
    }
    if (error is ServerException) {
      return 'The Overpass server returned HTTP ${error.statusCode}. Curated destinations remain available; try again later.';
    }
    if (error is NoConnectionException) {
      return 'Could not reach the Overpass service. Curated destinations remain available; check the connection and retry.';
    }
    return '${error.toString()} Curated destinations remain available.';
  }

  Future<void> select(String id) async {
    selectedTrail = await repository.getTrailById(id);
    _notify();
  }

  void clearSearch() {
    _debounce?.cancel();
    query = '';
    unawaited(load(search: ''));
  }
}
