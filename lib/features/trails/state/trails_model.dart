import 'dart:async';

import 'package:flutter/foundation.dart';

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
  bool loaded = false;
  bool loading = false;
  String? error;
  String query = '';
  Trail? selectedTrail;
  int _request = 0;
  Timer? _debounce;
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
    try {
      final result = await repository.getTrails(query: requestedQuery);
      if (ticket != _request || _disposed) return;
      trails = result;
      loaded = true;
      final knownById = {for (final trail in catalogue) trail.id: trail};
      for (final trail in result) {
        knownById[trail.id] = trail;
      }
      catalogue = knownById.values.toList(growable: false);
    } catch (e) {
      if (ticket != _request || _disposed) return;
      error = e.toString();
    } finally {
      if (ticket == _request && !_disposed) {
        loading = false;
        _notify();
      }
    }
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
