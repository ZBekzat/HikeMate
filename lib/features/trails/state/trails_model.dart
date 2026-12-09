import 'package:flutter/foundation.dart';

import '../data/trail_repository.dart';
import '../models/trail.dart';

class TrailsModel extends ChangeNotifier {
  TrailsModel(this.repository);
  final TrailRepository repository;
  List<Trail> trails = [];
  bool loading = false;
  String? error;
  String query = '';
  Trail? selectedTrail;
  int _request = 0;
  bool _disposed = false;
  @override
  void dispose() {
    _disposed = true;
    super.dispose();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> load({String? search}) async {
    if (search != null) query = search;
    final ticket = ++_request;
    loading = true;
    error = null;
    _notify();
    try {
      final result = await repository.getTrails(query: query);
      if (ticket != _request || _disposed) return;
      trails = result;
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
    load(search: '');
  }
}
