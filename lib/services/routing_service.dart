import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';
import '../models/route_waypoints.dart';

/// Fetches road-following polylines from the free OSRM public API.
///
/// OSRM uses OpenStreetMap road data — no API key required.
/// Rate limit: be reasonable (don't hammer on every rebuild).
/// For production consider self-hosting: https://project-osrm.org
class RoutingService {
  static const String _base = 'https://router.project-osrm.org/route/v1/driving';

  /// Fetches a road-snapped polyline for a full [RouteWaypoints] by chaining
  /// all its stops together in one OSRM request.
  ///
  /// Returns the decoded list of [LatLng] points, or the original straight-line
  /// [route.points] as a fallback if the request fails.
  static Future<List<LatLng>> fetchForRoute(RouteWaypoints route) async {
    try {
      // Build coordinate string: lon,lat;lon,lat;...
      final coords = route.stops
          .map((s) => '${s.position.longitude},${s.position.latitude}')
          .join(';');

      final uri = Uri.parse(
        '$_base/$coords'
        '?overview=full'
        '&geometries=geojson'
        '&steps=false',
      );

      final response = await http
          .get(uri, headers: {'User-Agent': 'EBusXpress/1.0'})
          .timeout(const Duration(seconds: 10));

      if (response.statusCode != 200) return route.points;

      final data = jsonDecode(response.body) as Map<String, dynamic>;

      if (data['code'] != 'Ok') return route.points;

      final routes = data['routes'] as List;
      if (routes.isEmpty) return route.points;

      final geometry = routes[0]['geometry'] as Map<String, dynamic>;
      final coordinates = geometry['coordinates'] as List;

      return coordinates
          .map((c) => LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()))
          .toList();
    } catch (_) {
      // Network error, timeout, parse error — fall back gracefully
      return route.points;
    }
  }

  /// Fetches road routes for all [RouteWaypoints.all] in parallel.
  /// Returns a map of route id → road-following points.
  static Future<Map<String, List<LatLng>>> fetchAll() async {
    final futures = RouteWaypoints.all.map(
      (r) async => MapEntry(r.id, await fetchForRoute(r)),
    );
    final entries = await Future.wait(futures);
    return Map.fromEntries(entries);
  }
}
