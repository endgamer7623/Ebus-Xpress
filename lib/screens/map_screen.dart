import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';
import 'package:permission_handler/permission_handler.dart';
import '../models/route_waypoints.dart';
import '../services/routing_service.dart';
import '../theme/app_theme.dart';

class MapScreen extends StatefulWidget {
  const MapScreen({super.key});

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen>
    with SingleTickerProviderStateMixin {
  final MapController _mapController = MapController();
  StreamSubscription<Position>? _positionSub;

  LatLng? _userPosition;
  double _userAccuracy = 0;
  bool _locating = false;
  bool _followUser = false;
  String? _locationError;

  RouteWaypoints? _selectedRoute;
  BusStop? _tappedStop;

  // Road-following polyline points keyed by route id.
  // Starts as empty — shows straight-line fallback until OSRM responds.
  Map<String, List<LatLng>> _roadPoints = {};
  bool _routesLoading = true;
  bool _routesFailed = false;

  late AnimationController _pulseCtrl;
  late Animation<double> _pulseAnim;

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _pulseAnim = Tween(begin: 0.4, end: 1.0).animate(
      CurvedAnimation(parent: _pulseCtrl, curve: Curves.easeInOut),
    );
    _requestAndStartLocation();
    _loadRoadRoutes();
  }

  @override
  void dispose() {
    _positionSub?.cancel();
    _pulseCtrl.dispose();
    super.dispose();
  }

  // ── Road routing ──────────────────────────────────────────────────────────

  Future<void> _loadRoadRoutes() async {
    if (!mounted) return;
    setState(() {
      _routesLoading = true;
      _routesFailed = false;
    });

    final result = await RoutingService.fetchAll();

    if (!mounted) return;
    final failed = result.values
        .toList()
        .asMap()
        .entries
        .any((e) => e.value == RouteWaypoints.all[e.key].points);

    setState(() {
      _roadPoints = result;
      _routesLoading = false;
      // Only flag failure if ALL routes fell back to straight lines
      _routesFailed = result.values.every(
        (pts) => RouteWaypoints.all
            .any((r) => r.points == pts),
      );
    });
  }

  /// Returns the best available points for a route:
  /// road-following if loaded, otherwise the static straight-line fallback.
  List<LatLng> _pointsFor(RouteWaypoints route) =>
      _roadPoints[route.id] ?? route.points;

  // ── Location ──────────────────────────────────────────────────────────────

  Future<void> _requestAndStartLocation() async {
    setState(() {
      _locating = true;
      _locationError = null;
    });

    final status = await Permission.locationWhenInUse.request();
    if (!status.isGranted) {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationError =
              'Location permission denied. Enable it in Settings to see your position.';
        });
      }
      return;
    }

    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      if (mounted) {
        setState(() {
          _locating = false;
          _locationError = 'Location services are disabled on this device.';
        });
      }
      return;
    }

    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 10),
        ),
      );
      _onPositionUpdate(pos);
    } catch (_) {}

    _positionSub = Geolocator.getPositionStream(
      locationSettings: const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      ),
    ).listen(_onPositionUpdate, onError: (_) {});

    if (mounted) setState(() => _locating = false);
  }

  void _onPositionUpdate(Position pos) {
    if (!mounted) return;
    final ll = LatLng(pos.latitude, pos.longitude);
    setState(() {
      _userPosition = ll;
      _userAccuracy = pos.accuracy;
    });
    if (_followUser) {
      _mapController.move(ll, _mapController.camera.zoom);
    }
    _detectNearestRoute(ll);
  }

  void _centerOnUser() {
    if (_userPosition == null) return;
    setState(() => _followUser = true);
    _mapController.move(_userPosition!, 14);
  }

  void _detectNearestRoute(LatLng userPos) {
    if (_selectedRoute != null) return;
    const dist = Distance();
    RouteWaypoints? closest;
    double minDist = double.infinity;

    for (final route in RouteWaypoints.all) {
      for (final stop in route.stops) {
        final d = dist.as(LengthUnit.Meter, userPos, stop.position);
        if (d < minDist) {
          minDist = d;
          closest = route;
        }
      }
    }
    if (closest != null && minDist < 5000) {
      setState(() => _selectedRoute = closest);
    }
  }

  // ── Helpers ───────────────────────────────────────────────────────────────

  List<RouteWaypoints> get _visibleRoutes =>
      _selectedRoute == null ? RouteWaypoints.all : [_selectedRoute!];

  String _distanceLabel(LatLng? userPos, BusStop stop) {
    if (userPos == null) return '';
    const d = Distance();
    final meters = d.as(LengthUnit.Meter, userPos, stop.position);
    if (meters < 1000) return '${meters.toStringAsFixed(0)} m';
    return '${(meters / 1000).toStringAsFixed(1)} km';
  }

  // ── Build ─────────────────────────────────────────────────────────────────

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.background,
      body: Stack(
        children: [
          _buildMap(),
          _buildTopBar(),
          if (_locationError != null) _buildErrorBanner(),
          _buildRouteChips(),
          // Road-route loading indicator (subtle, non-blocking)
          if (_routesLoading) _buildRouteLoadingBadge(),
          if (_routesFailed) _buildRouteRetryBadge(),
          _buildBottomSheet(),
          _buildLocateButton(),
        ],
      ),
    );
  }

  Widget _buildMap() {
    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: RouteWaypoints.mapCenter,
        initialZoom: 11,
        onTap: (_, __) => setState(() {
          _tappedStop = null;
          _followUser = false;
        }),
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.example.ebus_xpress',
          tileDisplay: const TileDisplay.fadeIn(),
        ),
        // ── Road-following polylines ─────────────────────────────────────
        PolylineLayer(
          polylines: _visibleRoutes.map((r) {
            final pts = _pointsFor(r);
            return Polyline(
              points: pts,
              color: r.color,
              strokeWidth: 4.5,
              borderColor: Colors.white,
              borderStrokeWidth: 1.5,
            );
          }).toList(),
        ),
        // User accuracy ring
        if (_userPosition != null)
          CircleLayer(
            circles: [
              CircleMarker(
                point: _userPosition!,
                radius: _userAccuracy.clamp(20, 300),
                useRadiusInMeter: true,
                color: Colors.blue.withValues(alpha: 0.15),
                borderColor: Colors.blue.withValues(alpha: 0.4),
                borderStrokeWidth: 1,
              ),
            ],
          ),
        // Bus-stop markers
        MarkerLayer(
          markers: [
            ..._visibleRoutes.expand(
              (r) => r.stops.map(
                (stop) => Marker(
                  point: stop.position,
                  width: 36.w,
                  height: 36.h,
                  child: GestureDetector(
                    onTap: () => setState(() => _tappedStop = stop),
                    child: _StopMarker(
                      color: r.color,
                      isSelected: _tappedStop == stop,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        // User dot
        if (_userPosition != null)
          MarkerLayer(
            markers: [
              Marker(
                point: _userPosition!,
                width: 24.w,
                height: 24.h,
                child: AnimatedBuilder(
                  animation: _pulseAnim,
                  builder: (_, __) => Container(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: Colors.blue,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.blue.withValues(alpha: _pulseAnim.value),
                          blurRadius: 12,
                          spreadRadius: 2,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        const RichAttributionWidget(
          attributions: [
            TextSourceAttribution('© OpenStreetMap contributors'),
          ],
        ),
      ],
    );
  }

  // ── Road-route status badges ───────────────────────────────────────────────

  Widget _buildRouteLoadingBadge() {
    return Positioned(
      bottom: 130.h,
      left: 16.w,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.10),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: 12.w,
              height: 12.h,
              child: CircularProgressIndicator(
                strokeWidth: 1.8,
                color: AppTheme.primary,
              ),
            ),
            SizedBox(width: 6.w),
            Text(
              'Loading road routes…',
              style: TextStyle(
                fontSize: 11.sp,
                color: AppTheme.textSecondary,
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteRetryBadge() {
    return Positioned(
      bottom: 130.h,
      left: 16.w,
      child: GestureDetector(
        onTap: _loadRoadRoutes,
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(20.r),
            border: Border.all(color: Colors.orange.shade300),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.refresh_rounded,
                  size: 13.sp, color: Colors.orange.shade700),
              SizedBox(width: 5.w),
              Text(
                'Tap to reload road routes',
                style: TextStyle(
                  fontSize: 11.sp,
                  color: Colors.orange.shade700,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTopBar() {
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      child: Container(
        padding: EdgeInsets.only(
          top: MediaQuery.of(context).padding.top + 8.h,
          left: 16.w,
          right: 16.w,
          bottom: 12.h,
        ),
        decoration: BoxDecoration(
          color: AppTheme.primary,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(Icons.map_rounded, color: Colors.white, size: 22.sp),
            SizedBox(width: 10.w),
            Text(
              'Route Map',
              style: TextStyle(
                color: Colors.white,
                fontSize: 18.sp,
                fontWeight: FontWeight.w800,
              ),
            ),
            const Spacer(),
            // Show road-route status icon in app bar
            if (_routesLoading)
              Padding(
                padding: EdgeInsets.only(right: 8.w),
                child: SizedBox(
                  width: 16.w,
                  height: 16.h,
                  child: const CircularProgressIndicator(
                    color: Colors.white70,
                    strokeWidth: 1.8,
                  ),
                ),
              )
            else if (!_routesFailed)
              Padding(
                padding: EdgeInsets.only(right: 8.w),
                child: Tooltip(
                  message: 'Road-following routes active',
                  child: Icon(Icons.route_rounded,
                      color: Colors.white70, size: 18.sp),
                ),
              ),
            if (_locating)
              SizedBox(
                width: 18.w,
                height: 18.h,
                child: const CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildErrorBanner() {
    return Positioned(
      top: MediaQuery.of(context).padding.top + 70.h,
      left: 16.w,
      right: 16.w,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: Colors.orange.shade700,
          borderRadius: BorderRadius.circular(10.r),
        ),
        child: Row(
          children: [
            Icon(Icons.warning_rounded, color: Colors.white, size: 18.sp),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                _locationError!,
                style: TextStyle(color: Colors.white, fontSize: 12.sp),
              ),
            ),
            GestureDetector(
              onTap: _requestAndStartLocation,
              child: Icon(Icons.refresh_rounded,
                  color: Colors.white, size: 18.sp),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteChips() {
    final topPad = MediaQuery.of(context).padding.top +
        (_locationError != null ? 130.h : 72.h);

    return Positioned(
      top: topPad,
      left: 0,
      right: 0,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 12.w),
        child: Row(
          children: [
            _RouteChip(
              label: 'All Routes',
              color: AppTheme.textSecondary,
              selected: _selectedRoute == null,
              onTap: () {
                setState(() => _selectedRoute = null);
                _mapController.move(RouteWaypoints.mapCenter, 11);
              },
            ),
            SizedBox(width: 8.w),
            ...RouteWaypoints.all.map(
              (r) => Padding(
                padding: EdgeInsets.only(right: 8.w),
                child: _RouteChip(
                  label: r.name,
                  color: r.color,
                  selected: _selectedRoute?.id == r.id,
                  onTap: () {
                    setState(() {
                      _selectedRoute = r;
                      _tappedStop = null;
                    });
                    final pts = _pointsFor(r);
                    final mid = pts[pts.length ~/ 2];
                    _mapController.move(mid, 12);
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBottomSheet() {
    if (_tappedStop != null) return _buildStopCard(_tappedStop!);
    if (_selectedRoute != null) return _buildRouteInfoCard(_selectedRoute!);
    return _buildLegendCard();
  }

  Widget _buildStopCard(BusStop stop) {
    final dist = _distanceLabel(_userPosition, stop);
    return Positioned(
      bottom: 20.h,
      left: 16.w,
      right: 16.w,
      child: _BottomCard(
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.12),
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.directions_bus_rounded,
                  color: AppTheme.primary, size: 22.sp),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    stop.name,
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  if (dist.isNotEmpty)
                    Text(
                      '$dist away',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                ],
              ),
            ),
            GestureDetector(
              onTap: () => setState(() => _tappedStop = null),
              child: Icon(Icons.close_rounded,
                  color: AppTheme.textSecondary, size: 20.sp),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteInfoCard(RouteWaypoints route) {
    return Positioned(
      bottom: 20.h,
      left: 16.w,
      right: 16.w,
      child: _BottomCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 12.w,
                  height: 12.h,
                  decoration: BoxDecoration(
                    color: route.color,
                    shape: BoxShape.circle,
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    route.name,
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                ),
                // Road-route indicator
                if (_roadPoints.containsKey(route.id))
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: AppTheme.primary.withValues(alpha: 0.10),
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.route_rounded,
                            size: 11.sp, color: AppTheme.primary),
                        SizedBox(width: 3.w),
                        Text(
                          'Road',
                          style: TextStyle(
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w700,
                            color: AppTheme.primary,
                          ),
                        ),
                      ],
                    ),
                  ),
                SizedBox(width: 6.w),
                Text(
                  '${route.stops.length} stops',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),
            SizedBox(
              height: 36.h,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: route.stops.length,
                separatorBuilder: (_, __) => Padding(
                  padding: EdgeInsets.symmetric(horizontal: 4.w),
                  child: Icon(Icons.arrow_forward_ios_rounded,
                      size: 11.sp, color: AppTheme.textSecondary),
                ),
                itemBuilder: (_, i) {
                  final stop = route.stops[i];
                  final dist = _distanceLabel(_userPosition, stop);
                  return Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        stop.name,
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: route.color,
                        ),
                      ),
                      if (dist.isNotEmpty)
                        Text(
                          dist,
                          style: TextStyle(
                            fontSize: 10.sp,
                            color: AppTheme.textSecondary,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLegendCard() {
    return Positioned(
      bottom: 20.h,
      left: 16.w,
      right: 16.w,
      child: _BottomCard(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'Bus Routes',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w700,
                    color: AppTheme.textPrimary,
                  ),
                ),
                const Spacer(),
                if (!_routesLoading && !_routesFailed)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.route_rounded,
                          size: 12.sp, color: AppTheme.primary),
                      SizedBox(width: 4.w),
                      Text(
                        'Road-following',
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: AppTheme.primary,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            SizedBox(height: 8.h),
            ...RouteWaypoints.all.map(
              (r) => Padding(
                padding: EdgeInsets.only(bottom: 6.h),
                child: Row(
                  children: [
                    Container(
                      width: 28.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: r.color,
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Text(
                      r.name,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: AppTheme.textPrimary,
                      ),
                    ),
                    const Spacer(),
                    Text(
                      '${r.stops.length} stops',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: AppTheme.textSecondary,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildLocateButton() {
    return Positioned(
      bottom: 130.h,
      right: 16.w,
      child: Column(
        children: [
          _MapButton(
            icon: _followUser
                ? Icons.my_location_rounded
                : Icons.location_searching_rounded,
            color: _followUser ? AppTheme.primary : Colors.white,
            iconColor: _followUser ? Colors.white : AppTheme.primary,
            onTap: () {
              if (_userPosition == null) {
                _requestAndStartLocation();
              } else {
                _centerOnUser();
              }
            },
            tooltip: 'My Location',
          ),
          SizedBox(height: 8.h),
          _MapButton(
            icon: Icons.zoom_in_rounded,
            color: Colors.white,
            iconColor: AppTheme.textPrimary,
            onTap: () => _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom + 1,
            ),
            tooltip: 'Zoom in',
          ),
          SizedBox(height: 4.h),
          _MapButton(
            icon: Icons.zoom_out_rounded,
            color: Colors.white,
            iconColor: AppTheme.textPrimary,
            onTap: () => _mapController.move(
              _mapController.camera.center,
              _mapController.camera.zoom - 1,
            ),
            tooltip: 'Zoom out',
          ),
        ],
      ),
    );
  }
}

// ── Reusable widgets ───────────────────────────────────────────────────────

class _StopMarker extends StatelessWidget {
  final Color color;
  final bool isSelected;

  const _StopMarker({required this.color, required this.isSelected});

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      width: isSelected ? 28.w : 20.w,
      height: isSelected ? 28.h : 20.h,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: isSelected ? color : Colors.white,
        border: Border.all(color: color, width: isSelected ? 0 : 2.5),
        boxShadow: [
          BoxShadow(
            color: color.withValues(alpha: 0.35),
            blurRadius: isSelected ? 8 : 4,
            spreadRadius: isSelected ? 2 : 0,
          ),
        ],
      ),
      child: isSelected
          ? Icon(Icons.directions_bus_rounded,
              color: Colors.white, size: 14.sp)
          : null,
    );
  }
}

class _RouteChip extends StatelessWidget {
  final String label;
  final Color color;
  final bool selected;
  final VoidCallback onTap;

  const _RouteChip({
    required this.label,
    required this.color,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
        decoration: BoxDecoration(
          color: selected ? color : Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: 0.12),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
          border: Border.all(
            color: selected ? color : Colors.grey.shade300,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : AppTheme.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _BottomCard extends StatelessWidget {
  final Widget child;

  const _BottomCard({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.12),
            blurRadius: 16,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: child,
    );
  }
}

class _MapButton extends StatelessWidget {
  final IconData icon;
  final Color color;
  final Color iconColor;
  final VoidCallback onTap;
  final String tooltip;

  const _MapButton({
    required this.icon,
    required this.color,
    required this.iconColor,
    required this.onTap,
    required this.tooltip,
  });

  @override
  Widget build(BuildContext context) {
    return Tooltip(
      message: tooltip,
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          width: 44.w,
          height: 44.h,
          decoration: BoxDecoration(
            color: color,
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.15),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Icon(icon, color: iconColor, size: 20.sp),
        ),
      ),
    );
  }
}
