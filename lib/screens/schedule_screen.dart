import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../models/bus_route.dart';
import '../providers/schedule_provider.dart';
import '../theme/app_theme.dart';
import '../widgets/schedule_tile.dart';
import 'booking_screen.dart';

class ScheduleScreen extends StatefulWidget {
  final BusRoute? initialRoute;

  const ScheduleScreen({super.key, this.initialRoute});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen>
    with TickerProviderStateMixin {
  TabController? _tabController;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final provider = context.read<ScheduleProvider>();
    final routes = provider.routes;
    if (routes.isEmpty) return;

    int initialIndex = 0;
    if (widget.initialRoute != null) {
      final idx = routes.indexWhere(
        (r) =>
            r.origin == widget.initialRoute!.origin &&
            r.destination == widget.initialRoute!.destination,
      );
      if (idx >= 0) initialIndex = idx;
    }

    _tabController?.dispose();
    _tabController = TabController(
      length: routes.length,
      vsync: this,
      initialIndex: initialIndex,
    );
    _tabController!.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabController?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<ScheduleProvider>();

    return Scaffold(
      backgroundColor: AppTheme.background,
      appBar: AppBar(
        title: const Text('Live Schedule'),
        actions: [
          IconButton(
            icon: provider.isLoading
                ? const SizedBox(
                    width: 20,
                    height: 20,
                    child: CircularProgressIndicator(
                        color: Colors.white, strokeWidth: 2),
                  )
                : const Icon(Icons.refresh_rounded),
            onPressed:
                provider.isLoading ? null : () => provider.fetchSchedules(),
            tooltip: 'Refresh live data',
          ),
        ],
        bottom: provider.routes.isEmpty || _tabController == null
            ? null
            : TabBar(
                controller: _tabController,
                isScrollable: true,
                tabAlignment: TabAlignment.start,
                indicatorColor: Colors.white,
                indicatorWeight: 3,
                labelColor: Colors.white,
                unselectedLabelColor: Colors.white70,
                labelStyle: const TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 13,
                ),
                tabs: provider.routes
                    .map((r) => Tab(text: r.routeName))
                    .toList(),
              ),
      ),
      body: provider.isLoading && !provider.hasData
          ? _buildLoading()
          : provider.hasData && _tabController != null
              ? _buildScheduleView(provider)
              : _buildEmpty(provider),
    );
  }

  Widget _buildLoading() {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          _buildLiveIndicator(loading: true),
          const SizedBox(height: 16),
          ...List.generate(8, (_) => const ShimmerScheduleTile()),
        ],
      ),
    );
  }

  Widget _buildScheduleView(ScheduleProvider provider) {
    return TabBarView(
      controller: _tabController,
      children: provider.routes
          .map((route) => _RouteScheduleTab(route: route))
          .toList(),
    );
  }

  Widget _buildEmpty(ScheduleProvider provider) {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          const Icon(Icons.schedule_rounded, size: 64, color: AppTheme.textSecondary),
          const SizedBox(height: 16),
          const Text('No schedule data available',
              style: TextStyle(fontSize: 16, color: AppTheme.textPrimary)),
          const SizedBox(height: 20),
          ElevatedButton.icon(
            onPressed: provider.fetchSchedules,
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Load Schedules'),
          ),
        ],
      ),
    );
  }

  Widget _buildLiveIndicator({bool loading = false}) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppTheme.divider),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 8,
            height: 8,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: loading ? AppTheme.accent : Colors.green,
            ),
          ),
          const SizedBox(width: 6),
          Text(
            loading ? 'Fetching live data…' : 'Live data from ebusxpress.com',
            style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
          ),
        ],
      ),
    );
  }
}

class _RouteScheduleTab extends StatelessWidget {
  final BusRoute route;

  const _RouteScheduleTab({required this.route});

  String? _findNextDeparture() {
    final now = TimeOfDay.now();
    final nowMinutes = now.hour * 60 + now.minute;

    for (final t in route.departureTimes) {
      final parsed = _parseTime(t);
      if (parsed != null && parsed > nowMinutes) return t;
    }
    return null;
  }

  int? _parseTime(String timeStr) {
    try {
      final clean = timeStr.trim().toUpperCase();
      final isPM = clean.contains('PM');
      final isAM = clean.contains('AM');
      final digits = clean.replaceAll(RegExp(r'[^0-9:]'), '');
      final parts = digits.split(':');
      if (parts.length < 2) return null;
      int h = int.parse(parts[0]);
      final m = int.parse(parts[1]);
      if (isPM && h != 12) h += 12;
      if (isAM && h == 12) h = 0;
      return h * 60 + m;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final nextDeparture = _findNextDeparture();
    final provider = context.read<ScheduleProvider>();
    final returnRoute = provider.reverseOf(route);

    return RefreshIndicator(
      color: AppTheme.primary,
      onRefresh: provider.fetchSchedules,
      child: SingleChildScrollView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildRouteHeader(context),
            const SizedBox(height: 16),
            if (route.lastUpdated != null) _buildLastUpdated(),
            const SizedBox(height: 16),
            _buildDirectionSection(
              title: route.routeName,
              times: route.departureTimes,
              nextDeparture: nextDeparture,
              context: context,
            ),
            if (returnRoute != null || route.returnTimes.isNotEmpty) ...[
              const SizedBox(height: 24),
              _buildDirectionSection(
                title: returnRoute?.routeName ?? route.reverseRouteName,
                times: returnRoute?.departureTimes ?? route.returnTimes,
                nextDeparture: null,
                context: context,
                isReturn: true,
              ),
            ],
            const SizedBox(height: 24),
            _buildBookButton(context),
          ],
        ),
      ),
    );
  }

  Widget _buildRouteHeader(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [AppTheme.primary, AppTheme.primaryLight],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  route.routeName,
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  '${route.departureTimes.length} departures daily',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.85),
                    fontSize: 13,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Colors.white.withValues(alpha: 0.2),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Text(
              route.formattedFare,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLastUpdated() {
    final timeStr = DateFormat('d MMM y, h:mm a').format(route.lastUpdated!);
    return Row(
      children: [
        const Icon(Icons.sync_rounded, size: 14, color: AppTheme.textSecondary),
        const SizedBox(width: 4),
        Text(
          'Scraped: $timeStr',
          style: const TextStyle(fontSize: 12, color: AppTheme.textSecondary),
        ),
      ],
    );
  }

  Widget _buildDirectionSection({
    required String title,
    required List<String> times,
    required String? nextDeparture,
    required BuildContext context,
    bool isReturn = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Icon(
              isReturn
                  ? Icons.arrow_back_rounded
                  : Icons.arrow_forward_rounded,
              size: 18,
              color: AppTheme.primary,
            ),
            const SizedBox(width: 8),
            Text(
              title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w700,
                color: AppTheme.textPrimary,
              ),
            ),
            const Spacer(),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
              decoration: BoxDecoration(
                color: AppTheme.primary.withValues(alpha: 0.1),
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text(
                '${times.length} trips',
                style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w600,
                  color: AppTheme.primary,
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        ...times.asMap().entries.map(
              (e) => ScheduleTile(
                index: e.key,
                time: e.value,
                isNextDeparture: e.value == nextDeparture,
              ),
            ),
      ],
    );
  }

  Widget _buildBookButton(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton.icon(
        onPressed: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => ChangeNotifierProvider.value(
              value: context.read<ScheduleProvider>(),
              child: BookingScreen(
                preselectedOrigin: route.origin,
                preselectedDestination: route.destination,
              ),
            ),
          ),
        ),
        icon: const Icon(Icons.bookmark_add_rounded),
        label: Text('Book ${route.routeName}'),
      ),
    );
  }
}
