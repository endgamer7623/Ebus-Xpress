import 'package:http/http.dart' as http;
import 'package:html/parser.dart' as html_parser;
import 'package:html/dom.dart';
import '../models/bus_route.dart';

class ScraperService {
  static const String _scheduleUrl =
      'https://ebusxpress.com/bus-schedule';

  Future<List<BusRoute>> fetchSchedules() async {
    try {
      final response = await http
          .get(
            Uri.parse(_scheduleUrl),
            headers: {
              'User-Agent':
                  'Mozilla/5.0 (Linux; Android 10; Mobile) AppleWebKit/537.36 '
                  '(KHTML, like Gecko) Chrome/120.0.0.0 Mobile Safari/537.36',
              'Accept':
                  'text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8',
              'Accept-Language': 'en-US,en;q=0.5',
            },
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final parsed = _parseSchedules(response.body);
        if (parsed.isNotEmpty) return parsed;
      }
    } catch (_) {}

    // Always return fallback data so the app works offline too
    return _fallbackSchedules();
  }

  List<BusRoute> _parseSchedules(String htmlContent) {
    final document = html_parser.parse(htmlContent);
    final bodyText = document.body?.text ?? '';

    if (!bodyText.contains('AM') && !bodyText.contains('PM')) {
      return [];
    }

    // Try parsing table-based schedules (common in WordPress schedule plugins)
    final tableRoutes = _parseFromTables(document);
    if (tableRoutes.isNotEmpty) return tableRoutes;

    // Try parsing heading-adjacent content
    final headingRoutes = _parseFromHeadings(document);
    if (headingRoutes.isNotEmpty) return headingRoutes;

    return [];
  }

  List<BusRoute> _parseFromTables(Document document) {
    final routes = <BusRoute>[];
    final timePattern = RegExp(r'\d{1,2}:\d{2}\s*[AP]M', caseSensitive: false);
    final tables = document.querySelectorAll('table');

    for (final table in tables) {
      final headerRow = table.querySelector('thead tr, tr:first-child');
      if (headerRow == null) continue;

      final headers = headerRow.querySelectorAll('th, td');
      if (headers.length < 2) continue;

      final cols = headers.map((h) => h.text.trim()).toList();

      // Look for columns that seem to be route directions
      for (var i = 0; i < cols.length; i++) {
        final col = cols[i];
        String? origin, destination;

        if (_isRoute(col, 'Jinja', 'Iganga')) {
          origin = 'Jinja';
          destination = 'Iganga';
        } else if (_isRoute(col, 'Iganga', 'Jinja')) {
          origin = 'Iganga';
          destination = 'Jinja';
        } else if (_isRoute(col, 'Jinja', 'Mbiko')) {
          origin = 'Jinja';
          destination = 'Mbiko';
        } else if (_isRoute(col, 'Mbiko', 'Jinja')) {
          origin = 'Mbiko';
          destination = 'Jinja';
        } else if (_isRoute(col, 'Jinja', 'Buwenge')) {
          origin = 'Jinja';
          destination = 'Buwenge';
        } else if (_isRoute(col, 'Buwenge', 'Jinja')) {
          origin = 'Buwenge';
          destination = 'Jinja';
        }

        if (origin == null) continue;

        final times = <String>[];
        final rows = table.querySelectorAll('tbody tr, tr');
        for (final row in rows) {
          final cells = row.querySelectorAll('td, th');
          if (i < cells.length) {
            final m = timePattern.firstMatch(cells[i].text.trim());
            if (m != null) times.add(m.group(0)!.trim());
          }
        }

        if (times.isNotEmpty) {
          routes.add(BusRoute(
            origin: origin,
            destination: destination!,
            fareUGX: _fareFor(origin, destination),
            departureTimes: times,
            returnTimes: const [],
            lastUpdated: DateTime.now(),
          ));
        }
      }
    }

    return routes;
  }

  List<BusRoute> _parseFromHeadings(Document document) {
    final routes = <BusRoute>[];
    final timePattern = RegExp(r'\d{1,2}:\d{2}\s*[AP]M', caseSensitive: false);
    final headings = document.querySelectorAll('h1,h2,h3,h4,h5,strong,b');

    for (final heading in headings) {
      final text = heading.text.trim();
      String? origin, destination;

      if (_isRoute(text, 'Jinja', 'Iganga')) {
        origin = 'Jinja';
        destination = 'Iganga';
      } else if (_isRoute(text, 'Iganga', 'Jinja')) {
        origin = 'Iganga';
        destination = 'Jinja';
      } else if (_isRoute(text, 'Jinja', 'Mbiko')) {
        origin = 'Jinja';
        destination = 'Mbiko';
      } else if (_isRoute(text, 'Mbiko', 'Jinja')) {
        origin = 'Mbiko';
        destination = 'Jinja';
      } else if (_isRoute(text, 'Jinja', 'Buwenge')) {
        origin = 'Jinja';
        destination = 'Buwenge';
      } else if (_isRoute(text, 'Buwenge', 'Jinja')) {
        origin = 'Buwenge';
        destination = 'Jinja';
      }

      if (origin == null) continue;

      final times = <String>[];
      Element? next = heading.nextElementSibling;
      int depth = 0;
      while (next != null && depth < 6) {
        final matches = timePattern.allMatches(next.text);
        times.addAll(matches.map((m) => m.group(0)!.trim()));
        next = next.nextElementSibling;
        depth++;
        if (times.length > 5) break;
      }

      if (times.isNotEmpty) {
        routes.add(BusRoute(
          origin: origin,
          destination: destination!,
          fareUGX: _fareFor(origin, destination),
          departureTimes: times,
          returnTimes: const [],
          lastUpdated: DateTime.now(),
        ));
      }
    }

    return routes;
  }

  bool _isRoute(String text, String a, String b) {
    final lower = text.toLowerCase();
    return lower.contains(a.toLowerCase()) && lower.contains(b.toLowerCase());
  }

  int _fareFor(String origin, String destination) {
    if ({origin, destination}.containsAll(['Jinja', 'Mbiko'])) return 1000;
    return 3000;
  }

  List<BusRoute> _fallbackSchedules() => [
        BusRoute(
          origin: 'Jinja',
          destination: 'Iganga',
          fareUGX: 3000,
          departureTimes: [
            '6:30 AM',
            '8:30 AM',
            '10:30 AM',
            '1:30 PM',
            '3:30 PM',
            '5:30 PM',
            '6:30 PM',
          ],
          returnTimes: [
            '6:30 AM',
            '7:00 AM',
            '9:00 AM',
            '11:00 AM',
            '1:30 PM',
            '4:00 PM',
            '6:00 PM',
            '7:00 PM',
            '8:00 PM',
          ],
          lastUpdated: DateTime.now(),
        ),
        BusRoute(
          origin: 'Jinja',
          destination: 'Mbiko',
          fareUGX: 1000,
          departureTimes: [
            '6:30 AM',
            '7:00 AM',
            '7:30 AM',
            '8:00 AM',
            '8:30 AM',
            '9:00 AM',
            '9:30 AM',
            '10:00 AM',
            '10:30 AM',
            '4:30 PM',
            '5:30 PM',
            '6:00 PM',
            '7:00 PM',
            '7:30 PM',
            '8:30 PM',
            '9:00 PM',
          ],
          returnTimes: [
            '6:00 AM',
            '6:30 AM',
            '7:00 AM',
            '7:30 AM',
            '8:00 AM',
            '8:30 AM',
            '9:00 AM',
            '9:30 AM',
            '10:00 AM',
            '10:30 AM',
            '4:30 PM',
            '5:00 PM',
            '6:00 PM',
            '6:30 PM',
            '7:30 PM',
            '8:00 PM',
          ],
          lastUpdated: DateTime.now(),
        ),
        BusRoute(
          origin: 'Jinja',
          destination: 'Buwenge',
          fareUGX: 3000,
          departureTimes: [
            '6:30 AM',
            '8:00 AM',
            '9:00 AM',
            '3:00 PM',
            '5:30 PM',
            '7:00 PM',
            '8:00 PM',
          ],
          returnTimes: [
            '6:30 AM',
            '8:00 AM',
            '10:00 AM',
            '2:00 PM',
            '6:00 PM',
          ],
          lastUpdated: DateTime.now(),
        ),
      ];
}
