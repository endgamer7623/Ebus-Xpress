import 'package:flutter/material.dart';
import '../models/bus_route.dart';
import '../services/scraper_service.dart';

class ScheduleProvider extends ChangeNotifier {
  final ScraperService _scraper = ScraperService();

  List<BusRoute> _routes = [];
  bool _isLoading = false;
  String? _error;
  DateTime? _lastFetched;
  bool _isLiveData = false;

  List<BusRoute> get routes => _routes;
  bool get isLoading => _isLoading;
  String? get error => _error;
  DateTime? get lastFetched => _lastFetched;
  bool get hasData => _routes.isNotEmpty;
  bool get isLiveData => _isLiveData;

  List<String> get allLocations {
    final locs = <String>{};
    for (final r in _routes) {
      locs.add(r.origin);
      locs.add(r.destination);
    }
    final list = locs.toList()..sort();
    return list;
  }

  Future<void> fetchSchedules() async {
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      final fetched = await _scraper.fetchSchedules();
      _routes = fetched;
      _lastFetched = DateTime.now();
      // Detect if live parsing succeeded (live data won't use the exact known
      // fallback timestamp — this is a heuristic)
      _isLiveData = fetched.any((r) => r.lastUpdated != null);
      _error = null;
    } catch (e) {
      _error = 'Unable to refresh. Showing cached schedule.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  List<BusRoute> routesFrom(String origin) =>
      _routes.where((r) => r.origin == origin).toList();

  BusRoute? findRoute(String origin, String destination) {
    for (final r in _routes) {
      if (r.origin == origin && r.destination == destination) return r;
    }
    return null;
  }

  // Returns the paired reverse route for a given route
  BusRoute? reverseOf(BusRoute route) =>
      findRoute(route.destination, route.origin);
}
