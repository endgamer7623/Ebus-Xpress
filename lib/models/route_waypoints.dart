import 'package:flutter/material.dart';
import 'package:latlong2/latlong.dart';

class BusStop {
  final String name;
  final LatLng position;

  const BusStop({required this.name, required this.position});
}

class RouteWaypoints {
  final String id;
  final String origin;
  final String destination;
  final Color color;
  final List<LatLng> points;
  final List<BusStop> stops;

  const RouteWaypoints({
    required this.id,
    required this.origin,
    required this.destination,
    required this.color,
    required this.points,
    required this.stops,
  });

  String get name => '$origin → $destination';
  String get reverseName => '$destination → $origin';

  static const List<RouteWaypoints> all = [
    RouteWaypoints(
      id: 'jinja_iganga',
      origin: 'Jinja',
      destination: 'Iganga',
      color: Color(0xFF1565C0),
      points: [
        LatLng(0.4236, 33.2042), // Jinja (Clive)
        LatLng(0.4340, 33.2190),
        LatLng(0.4600, 33.2620),
        LatLng(0.5050, 33.3180),
        LatLng(0.5480, 33.3810),
        LatLng(0.5810, 33.4310),
        LatLng(0.6097, 33.4688), // Iganga
      ],
      stops: [
        BusStop(name: 'Jinja (Clive)', position: LatLng(0.4236, 33.2042)),
        BusStop(name: 'Bugembe', position: LatLng(0.4600, 33.2620)),
        BusStop(name: 'Kakira', position: LatLng(0.5050, 33.3180)),
        BusStop(name: 'Iganga', position: LatLng(0.6097, 33.4688)),
      ],
    ),
    RouteWaypoints(
      id: 'jinja_mbiko',
      origin: 'Jinja',
      destination: 'Mbiko',
      color: Color(0xFF2E7D32),
      points: [
        LatLng(0.4236, 33.2042), // Jinja (Clive)
        LatLng(0.4310, 33.2000),
        LatLng(0.4400, 33.1920),
        LatLng(0.4500, 33.1860), // Mbiko
      ],
      stops: [
        BusStop(name: 'Jinja (Clive)', position: LatLng(0.4236, 33.2042)),
        BusStop(name: 'Walukuba', position: LatLng(0.4350, 33.1980)),
        BusStop(name: 'Mbiiko', position: LatLng(0.4500, 33.1860)),
      ],
    ),
    RouteWaypoints(
      id: 'jinja_buwenge',
      origin: 'Jinja',
      destination: 'Buwenge',
      color: Color(0xFFE65100),
      points: [
        LatLng(0.4236, 33.2042), // Jinja (Clive)
        LatLng(0.4480, 33.1980),
        LatLng(0.4720, 33.1850),
        LatLng(0.4980, 33.1800),
        LatLng(0.5317, 33.1758), // Buwenge
      ],
      stops: [
        BusStop(name: 'Jinja (Clive)', position: LatLng(0.4236, 33.2042)),
        BusStop(name: 'Bugembe Jn.', position: LatLng(0.4480, 33.1980)),
        BusStop(name: 'Nalufenya', position: LatLng(0.4980, 33.1800)),
        BusStop(name: 'Buwenge', position: LatLng(0.5317, 33.1758)),
      ],
    ),
  ];

  // Centre of all routes — near Jinja
  static const LatLng mapCenter = LatLng(0.4800, 33.2800);
}
