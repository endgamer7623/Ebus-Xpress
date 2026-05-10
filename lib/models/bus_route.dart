class BusRoute {
  final String origin;
  final String destination;
  final int fareUGX;
  final List<String> departureTimes;
  final List<String> returnTimes;
  final DateTime? lastUpdated;

  const BusRoute({
    required this.origin,
    required this.destination,
    required this.fareUGX,
    required this.departureTimes,
    required this.returnTimes,
    this.lastUpdated,
  });

  String get routeName => '$origin → $destination';
  String get reverseRouteName => '$destination → $origin';
  String get formattedFare => 'UGX ${fareUGX.toString().replaceAllMapped(
        RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
        (m) => '${m[1]},',
      )}';

  BusRoute copyWith({
    String? origin,
    String? destination,
    int? fareUGX,
    List<String>? departureTimes,
    List<String>? returnTimes,
    DateTime? lastUpdated,
  }) {
    return BusRoute(
      origin: origin ?? this.origin,
      destination: destination ?? this.destination,
      fareUGX: fareUGX ?? this.fareUGX,
      departureTimes: departureTimes ?? this.departureTimes,
      returnTimes: returnTimes ?? this.returnTimes,
      lastUpdated: lastUpdated ?? this.lastUpdated,
    );
  }
}
