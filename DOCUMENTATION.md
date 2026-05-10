# E-Bus Xpress — Technical Documentation

> Deep-dive reference for developers working on the E-Bus Xpress Flutter application.
> For quick-start instructions see [README.md](README.md).

---

## Table of Contents

1. [Architecture Overview](#1-architecture-overview)
2. [Project Structure](#2-project-structure)
3. [Entry Point](#3-entry-point)
4. [Models](#4-models)
5. [State Management](#5-state-management)
6. [Services](#6-services)
7. [Screens](#7-screens)
8. [Widgets](#8-widgets)
9. [Theme System](#9-theme-system)
10. [Navigation Flow](#10-navigation-flow)
11. [External APIs Reference](#11-external-apis-reference)
12. [Error Handling & Resilience](#12-error-handling--resilience)
13. [Build & Deployment](#13-build--deployment)
14. [Testing](#14-testing)
15. [Known Limitations & Roadmap](#15-known-limitations--roadmap)

---

## 1. Architecture Overview

The application follows a **layered architecture** with clean separation between UI, state, business logic, and external I/O.

```
┌──────────────────────────────────────────────────────┐
│  UI Layer                                            │
│  screens/  +  widgets/  +  theme/                   │
│  (Flutter widgets, animations, navigation)           │
└──────────────────┬───────────────────────────────────┘
                   │ reads / calls
┌──────────────────▼───────────────────────────────────┐
│  State Layer                                         │
│  providers/schedule_provider.dart                    │
│  (ChangeNotifier — single source of truth for        │
│   schedule data, loading state, and errors)          │
└──────────────────┬───────────────────────────────────┘
                   │ calls
┌──────────────────▼───────────────────────────────────┐
│  Service Layer                                       │
│  services/scraper_service.dart                       │
│  services/booking_service.dart                       │
│  services/routing_service.dart                       │
│  (Pure Dart — HTTP, HTML parsing, JSON decoding)     │
└──────────────────┬───────────────────────────────────┘
                   │ HTTP
┌──────────────────▼───────────────────────────────────┐
│  External Systems                                    │
│  ebusxpress.com  |  OSRM API  |  OpenStreetMap tiles │
└──────────────────────────────────────────────────────┘
```

**Key design decisions:**

- Services are stateless pure-Dart classes. They perform I/O and return results — they never hold state or call `notifyListeners`.
- `ScheduleProvider` is the only `ChangeNotifier` in the app. Booking state is transient and lives directly in `BookingScreen`'s local `StatefulWidget` state.
- Models are immutable value objects. `BusRoute` provides a `copyWith` for deriving modified copies.
- Route waypoint data (GPS coordinates) is hardcoded as a `static const` list in `RouteWaypoints` since it changes rarely and requires no network call.

---

## 2. Project Structure

```
ebus_xpress/
├── lib/
│   ├── main.dart
│   ├── theme/
│   │   └── app_theme.dart
│   ├── models/
│   │   ├── bus_route.dart
│   │   ├── booking.dart
│   │   └── route_waypoints.dart
│   ├── providers/
│   │   └── schedule_provider.dart
│   ├── services/
│   │   ├── scraper_service.dart
│   │   ├── booking_service.dart
│   │   └── routing_service.dart
│   ├── screens/
│   │   ├── splash_screen.dart
│   │   ├── home_screen.dart
│   │   ├── schedule_screen.dart
│   │   ├── booking_screen.dart
│   │   ├── booking_confirmation_screen.dart
│   │   └── map_screen.dart
│   └── widgets/
│       ├── app_bottom_nav.dart
│       ├── route_card.dart
│       └── schedule_tile.dart
├── assets/
│   └── images/
│       ├── ebus_logo.png
│       ├── bg_img.png
│       └── widget_img.png
├── android/
├── ios/
├── web/
├── windows/
├── test/
│   └── widget_test.dart
├── pubspec.yaml
└── analysis_options.yaml
```

---

## 3. Entry Point

**File:** [lib/main.dart](lib/main.dart)

```
main()
 ├── WidgetsFlutterBinding.ensureInitialized()
 ├── FlutterNativeSplash.preserve()      — holds native splash until Flutter is ready
 ├── SystemChrome.setPreferredOrientations([portraitUp, portraitDown])
 ├── SystemChrome.setSystemUIOverlayStyle(transparent status bar, light icons)
 └── runApp(EBusXpressApp)

EBusXpressApp (StatelessWidget)
 └── ScreenUtilInit(designSize: 412×917)
      └── ChangeNotifierProvider(ScheduleProvider()..fetchSchedules())
           └── MaterialApp(theme: AppTheme.theme, home: SplashScreen)
```

`ScheduleProvider()..fetchSchedules()` triggers the first network request immediately when the provider is created, before the user sees any screen other than the splash.

---

## 4. Models

### 4.1 BusRoute

**File:** [lib/models/bus_route.dart](lib/models/bus_route.dart)

Represents a single directional bus route with its schedule.

| Field | Type | Description |
|-------|------|-------------|
| `origin` | `String` | Departure city name (e.g. `"Jinja"`) |
| `destination` | `String` | Arrival city name (e.g. `"Iganga"`) |
| `fareUGX` | `int` | One-way fare in Ugandan Shillings |
| `departureTimes` | `List<String>` | Departure time strings (e.g. `"6:30 AM"`) |
| `returnTimes` | `List<String>` | Return time strings |
| `lastUpdated` | `DateTime?` | Timestamp of last data fetch; `null` for fallback data |

**Computed properties:**

| Property | Returns |
|----------|---------|
| `routeName` | `"Jinja → Iganga"` |
| `reverseRouteName` | `"Iganga → Jinja"` |
| `formattedFare` | `"UGX 3,000"` (comma-formatted) |

**`copyWith`:** Returns a new `BusRoute` with any subset of fields overridden.

---

### 4.2 Booking

**File:** [lib/models/booking.dart](lib/models/booking.dart)

Immutable value object for a booking form submission.

| Field | Type | Description |
|-------|------|-------------|
| `stageName` | `String` | Passenger's boarding stage (origin) |
| `pickupLocation` | `String` | Destination |
| `passengers` | `int` | Number of seats (1–10) |
| `travelDate` | `DateTime` | Date of travel |
| `name` | `String` | Passenger full name |
| `phone` | `String` | Phone number |

**Computed property — `whatsAppMessage`:**

Returns a URL-encoded string pre-formatted as a WhatsApp message:

```
Hello E-Bus Xpress,

I would like to book a seat:
From: <stageName>
To: <pickupLocation>
Passengers: <passengers>
Date: DD/MM/YYYY
Name: <name>
Phone: <phone>
```

---

### 4.3 RouteWaypoints and BusStop

**File:** [lib/models/route_waypoints.dart](lib/models/route_waypoints.dart)

Contains GPS data for the map and is fully static — no network calls.

**`BusStop`**

| Field | Type | Description |
|-------|------|-------------|
| `name` | `String` | Display name of the stop |
| `position` | `LatLng` | GPS coordinates |

**`RouteWaypoints`**

| Field | Type | Description |
|-------|------|-------------|
| `id` | `String` | Unique route identifier (e.g. `"jinja_iganga"`) |
| `origin` | `String` | Route origin name |
| `destination` | `String` | Route destination name |
| `color` | `Color` | Polyline color on the map |
| `points` | `List<LatLng>` | Intermediate GPS waypoints (straight-line fallback) |
| `stops` | `List<BusStop>` | Named stops with exact GPS positions |

**Static routes defined in `RouteWaypoints.all`:**

| ID | Route | Color | Stops |
|----|-------|-------|-------|
| `jinja_iganga` | Jinja → Iganga | Blue `#1565C0` | Jinja (Clive), Bugembe, Kakira, Iganga |
| `jinja_mbiko` | Jinja → Mbiko | Green `#2E7D32` | Jinja (Clive), Walukuba, Mbiiko |
| `jinja_buwenge` | Jinja → Buwenge | Orange `#E65100` | Jinja (Clive), Bugembe Jn., Nalufenya, Buwenge |

**`RouteWaypoints.mapCenter`:** `LatLng(0.4800, 33.2800)` — geographic center used as the initial map camera position.

---

## 5. State Management

**File:** [lib/providers/schedule_provider.dart](lib/providers/schedule_provider.dart)

`ScheduleProvider extends ChangeNotifier` is the only application-level state container.

### State shape

| Property | Type | Description |
|----------|------|-------------|
| `routes` | `List<BusRoute>` | All fetched/fallback routes |
| `isLoading` | `bool` | True while a fetch is in progress |
| `error` | `String?` | Error message; `null` when no error |
| `lastFetched` | `DateTime?` | Timestamp of last successful fetch |
| `hasData` | `bool` | Computed — `routes.isNotEmpty` |
| `isLiveData` | `bool` | True when at least one route has a `lastUpdated` timestamp (heuristic for live vs fallback data) |
| `allLocations` | `List<String>` | Sorted deduplicated list of all origins and destinations |

### Methods

**`fetchSchedules()`**

1. Sets `_isLoading = true`, clears `_error`, calls `notifyListeners`.
2. Calls `ScraperService.fetchSchedules()`.
3. On success: stores routes, records `lastFetched`, detects live data heuristic.
4. On exception: sets `_error = "Unable to refresh. Showing cached schedule."`.
5. Always sets `_isLoading = false` in `finally` and calls `notifyListeners`.

**`routesFrom(String origin)`** — Filters `_routes` to those with a matching origin.

**`findRoute(String origin, String destination)`** — Returns the first route matching both fields, or `null`.

**`reverseOf(BusRoute route)`** — Convenience wrapper: calls `findRoute(route.destination, route.origin)`.

### Lifecycle

The provider is created at app startup (`main.dart`) and `fetchSchedules()` is called immediately via the cascade operator (`..`). Widgets that call `fetchSchedules()` again (e.g. the refresh button on ScheduleScreen) trigger a re-fetch and the provider notifies all listeners.

---

## 6. Services

### 6.1 ScraperService

**File:** [lib/services/scraper_service.dart](lib/services/scraper_service.dart)

Fetches and parses bus schedules from the E-Bus Xpress website.

**Endpoint:** `GET https://ebusxpress.com/bus-schedule`
**Timeout:** 20 seconds
**User-Agent:** Mobile Chrome on Android (avoids desktop-only layouts)

#### Parsing strategy

The HTML page can present schedule data in two formats depending on which WordPress plugin is active. The service tries both in order:

1. **Table-based parsing (`_parseFromTables`):** Scans all `<table>` elements. For each table it reads the header row to detect route direction columns (e.g. "Jinja – Iganga"), then extracts times from each matching column using the regex `\d{1,2}:\d{2}\s*[AP]M`.

2. **Heading-adjacent parsing (`_parseFromHeadings`):** Scans `h1–h5`, `<strong>`, and `<b>` elements for route direction text, then reads time values from the next few sibling elements.

Both strategies use `_isRoute(text, a, b)` which performs a case-insensitive substring check for both city names.

**Fare mapping (`_fareFor`):**

| Route pair | Fare (UGX) |
|-----------|-----------|
| Jinja ↔ Mbiko | 1,000 |
| All others | 3,000 |

**Fallback schedules (`_fallbackSchedules`):**

Hardcoded schedules for all three routes are returned when:
- The HTTP request fails or times out.
- The parsed result is empty.
- The status code is not 200.

Fallback data includes `lastUpdated: DateTime.now()` — `ScheduleProvider` distinguishes live from fallback data by checking whether any route's `lastUpdated` is non-null after parsing (see provider heuristic note).

---

### 6.2 BookingService

**File:** [lib/services/booking_service.dart](lib/services/booking_service.dart)

Submits booking form data to the E-Bus Xpress WordPress website via Elementor Pro's AJAX handler.

**Endpoint:** `POST https://ebusxpress.com/wp-admin/admin-ajax.php`
**Content-Type:** `application/x-www-form-urlencoded`
**Timeout:** 20 seconds

> The canonical domain (`ebusxpress.com`, no `www`) must be used. A `www` request triggers a 301 redirect that strips the POST body, causing a silent failure.

#### Form field mapping

The website uses Elementor Pro form field IDs that do not match the app's display names. `BookingService` handles the translation:

| App name | Website field key | Example value |
|----------|------------------|--------------|
| Stage name (origin) | `form_fields[field_302ba33]` | `"Jinja(Clive)"` |
| Pickup location (destination) | `form_fields[car_type]` | `"Iganga"` |
| Passengers | `form_fields[field_d101542]` | `"2"` |
| Travel date | `form_fields[pickup_date]` | `"2026-05-15"` |
| Name | `form_fields[field_40ab81e]` | `"John Doe"` |
| Phone | `form_fields[phone_number]` | `"0701234567"` |

**Location name mapping (`_locationMap`):**

| App display name | Website option value |
|-----------------|---------------------|
| `"Jinja"` | `"Jinja(Clive)"` |
| `"Mbiko"` | `"Mbiiko"` (note double-i) |
| `"Iganga"` | `"Iganga"` |
| `"Buwenge"` | `"Buwenge"` |

#### Response parsing

The Elementor Pro handler returns JSON:

```json
{ "success": true,  "data": { "message": "Your booking has been received." } }
{ "success": false, "data": { "message": "...", "errors": { ... } } }
```

`_parseResponse` handles:
- Normal JSON with `success: true/false`.
- Errors inside `data.errors` (Map or List).
- Non-JSON bodies — falls back to string matching `"success":true` or `"successfully"`.

#### Return type

```dart
enum BookingStatus { success, failed, networkError }

class BookingResult {
  final BookingStatus status;
  final String message;
}
```

Network exceptions (timeout, socket, connection) map to `BookingStatus.networkError`. HTTP 4xx/5xx map to `BookingStatus.failed`.

---

### 6.3 RoutingService

**File:** [lib/services/routing_service.dart](lib/services/routing_service.dart)

Fetches road-following polylines from the free OSRM public API to replace the straight-line route waypoints on the map.

**API:** `GET https://router.project-osrm.org/route/v1/driving/{coordinates}`
**Parameters:** `overview=full&geometries=geojson&steps=false`
**Timeout:** 10 seconds
**Auth:** None required

#### How it works

1. For a given `RouteWaypoints`, the stops are chained into a single OSRM coordinate string (`lon,lat;lon,lat;...`).
2. The response GeoJSON `coordinates` array is decoded from `[longitude, latitude]` pairs into `List<LatLng>`.
3. On any failure (network, timeout, non-200, `code != "Ok"`, parse error) the original `route.points` straight-line fallback is returned.

**`fetchAll()`** calls `fetchForRoute` for all entries in `RouteWaypoints.all` in parallel using `Future.wait`, returning `Map<String, List<LatLng>>` keyed by route ID.

> For production deployments with high usage, consider self-hosting an OSRM instance to avoid rate-limiting the public API.

---

## 7. Screens

### 7.1 SplashScreen

**File:** [lib/screens/splash_screen.dart](lib/screens/splash_screen.dart)

**Purpose:** Branded 5-second animated intro screen.

**Animation timeline (single `AnimationController`, 5000 ms):**
- 0–15%: Bus enters from the left.
- 15–45%: Bus parks in the centre; wheels rotate; speed lines fade in.
- 45–75%: Logo gradient fades in.
- 75–90%: Logo fades out; bus exits to the right.
- 100%: `Navigator.pushReplacement` to `HomeScreen` with a fade transition.

`FlutterNativeSplash.remove()` is called early in `initState` to dismiss the native splash once the Flutter engine is ready.

---

### 7.2 HomeScreen

**File:** [lib/screens/home_screen.dart](lib/screens/home_screen.dart)

**Purpose:** Main navigation hub; the screen the user spends most time on.

**Layout:**
- `AppBottomNav` for tab switching (Home, Schedule, Booking, Map).
- **Home tab:** Hero gradient card with bus overlay image; scrollable list of `RouteCard` widgets built from `ScheduleProvider.routes`. Shimmer placeholders while loading. Staggered entrance animation (cards slide + fade in sequentially).
- Pull-to-refresh calls `ScheduleProvider.fetchSchedules()`.
- "Book Now" button navigates to the Booking tab.

**Navigation:** Uses an `IndexedStack` to preserve tab state across switches.

---

### 7.3 ScheduleScreen

**File:** [lib/screens/schedule_screen.dart](lib/screens/schedule_screen.dart)

**Purpose:** Detailed schedule viewer, one tab per route.

**Features:**
- `TabController` driven by `ScheduleProvider.routes.length`.
- Each tab shows departure times and return times using `ScheduleTile` widgets.
- "Next Departure" is computed by comparing `TimeOfDay.now()` against each time string using the `intl` package for parsing.
- Live data indicator chip at the top showing `lastFetched` timestamp and whether data is live.
- Refresh `IconButton` in the AppBar calls `fetchSchedules()`.
- Accepts an optional `initialRoute` argument so other screens can open a specific route's tab directly.

---

### 7.4 BookingScreen

**File:** [lib/screens/booking_screen.dart](lib/screens/booking_screen.dart)

**Purpose:** Booking form that submits to the E-Bus Xpress website.

**Form sections:**

1. **Journey Details**
   - Origin dropdown (populated from `ScheduleProvider.allLocations`).
   - Destination dropdown (same list, but excludes the selected origin to prevent same-stop bookings).

2. **Trip Info**
   - Passenger count: stepper widget (increment/decrement buttons) and number chips (1–5 quick-select).
   - Date picker: restricted to today + 90 days.
   - Fare preview: calculates `fareUGX × passengers` and displays formatted.

3. **Your Details**
   - Full name text field (required, min 2 chars).
   - Phone number text field (required, digits only, min 10 chars).

**Submission flow:**
1. `_formKey.currentState!.validate()` — checks all required fields.
2. Calls `BookingService.submitBooking(...)`.
3. Navigates to `BookingConfirmationScreen` with the `BookingResult` and `Booking` object as route arguments.

---

### 7.5 BookingConfirmationScreen

**File:** [lib/screens/booking_confirmation_screen.dart](lib/screens/booking_confirmation_screen.dart)

**Purpose:** Post-submission result with payment options.

**Status banners:**

| `BookingStatus` | Banner color | Icon |
|----------------|-------------|------|
| `success` | Green gradient | Check circle |
| `failed` | Red gradient | Error |
| `networkError` | Orange gradient | Wifi off |

**Actions:**
- **USSD dialer:** `url_launcher` opens `tel:*165*22%23` (URL-encoded `*165*22#`).
- **WhatsApp:** Opens `https://wa.me/256...?text=<Booking.whatsAppMessage>`.
- **Website:** Opens `https://ebusxpress.com` in external browser.
- **New Booking:** Pops the confirmation screen and replaces with a fresh `BookingScreen`.

---

### 7.6 MapScreen

**File:** [lib/screens/map_screen.dart](lib/screens/map_screen.dart)

**Purpose:** Interactive map of all bus routes.

**Map setup:**
- `FlutterMap` with `TileLayer` pointing to OpenStreetMap tile servers.
- Initial camera center: `RouteWaypoints.mapCenter` (near Jinja), zoom 11.
- `MapController` for programmatic camera control.

**Layers (rendered in order):**
1. `TileLayer` — OSM base map.
2. `PolylineLayer` — Road-following polylines fetched from OSRM (`RoutingService.fetchAll()`). Falls back to straight-line `RouteWaypoints.points` while loading or on error.
3. `CircleLayer` — GPS accuracy ring around the user's position.
4. `MarkerLayer` — Bus stop markers and user location dot.

**Interactivity:**
- Route filter chips at the top — tap to show/hide individual routes.
- Tap a bus stop marker — opens a bottom sheet with stop name and distance from the user's location.
- Locate button — requests `Geolocator.getPositionStream()`, animates camera to user, enables follow mode.
- Zoom +/− buttons in the bottom-right corner.

**Permissions:** Uses `permission_handler` to request `locationWhenInUse` before starting the location stream. Shows an error banner if denied.

---

## 8. Widgets

### 8.1 AppBottomNav

**File:** [lib/widgets/app_bottom_nav.dart](lib/widgets/app_bottom_nav.dart)

A floating pill-shaped navigation bar positioned at the bottom of the screen using a `Stack` overlay.

- 4 items: Home, Schedule, Book, Map.
- Selected item shows a filled circle background with a spring-back animation (`Curves.elasticOut`).
- Unselected items show icon only; selected item shows icon + label.
- Uses `SafeArea` padding to respect device notch/home-bar insets.

### 8.2 RouteCard

**File:** [lib/widgets/route_card.dart](lib/widgets/route_card.dart)

Displays a bus route summary.

- Shows `origin`, `destination`, `formattedFare`.
- Displays first and last departure times with clock icons.
- "Quick Book" `OutlinedButton` navigates to `BookingScreen` with the route pre-selected.
- Styled using `AppTheme` card shape and divider color.

### 8.3 ScheduleTile / ShimmerScheduleTile

**File:** [lib/widgets/schedule_tile.dart](lib/widgets/schedule_tile.dart)

`ScheduleTile` — A `ListTile` variant for a single departure time.

- Shows index number badge, time string, and an arrow icon.
- If the slot is the "next departure," the tile is highlighted with the primary color background.

`ShimmerScheduleTile` — Identical layout but with shimmer placeholder rectangles instead of real content. Used during loading to prevent layout shift.

---

## 9. Theme System

**File:** [lib/theme/app_theme.dart](lib/theme/app_theme.dart)

All theming is defined in `AppTheme` as a single `static ThemeData get theme`. Use `Theme.of(context)` or the `AppTheme.*` constants directly.

### Color palette

| Constant | Hex | Role |
|---------|-----|------|
| `primary` | `#2E7D32` | Primary brand color (deep forest green) |
| `primaryLight` | `#4CAF50` | Lighter green for gradients and highlights |
| `accent` | `#76BC21` | Bus brand lime (used for bus illustration tint) |
| `accentDark` | `#558B2F` | Darker lime for pressed states |
| `background` | `#F2F7F2` | Scaffold / page background |
| `surface` | `#FFFFFF` | Cards, input fields, dialog backgrounds |
| `surfaceAlt` | `#E8F2E8` | Chip backgrounds, secondary surfaces |
| `textPrimary` | `#1A2E1A` | Body text, headings |
| `textSecondary` | `#5A7A5A` | Subtitles, helper text |
| `textHint` | `#9AB89A` | Placeholder/hint text |
| `divider` | `#DCEDDC` | Card borders, list dividers |
| `success` | `#388E3C` | Confirmation / success banners |
| `warning` | `#F57C00` | Network-error banners |
| `error` | `#D32F2F` | Form validation errors, failure banners |

### Component overrides

| Component | Key overrides |
|-----------|--------------|
| `AppBar` | Background: `primary`; foreground: white; no elevation; title weight 700 |
| `ElevatedButton` | Background: `primary`; min height 52 px; border radius 14 px; weight 700 |
| `OutlinedButton` | Foreground: `primary`; border: `primary` 1.5 px; min height 52 px; border radius 14 px |
| `InputDecoration` | Filled white; border radius 12 px; focused border: `primary` 2 px |
| `Card` | No elevation; border radius 16 px; border: `divider` |
| `TabBar` | Label: white; indicator: white; no divider |
| `SnackBar` | Background: `textPrimary`; floating; border radius 12 px |
| `Chip` | Background: `surfaceAlt`; selected: `primary` 15% opacity; border radius 8 px |

---

## 10. Navigation Flow

```
main()
  └── SplashScreen
        └── HomeScreen  (IndexedStack — 4 tabs)
              ├── Tab 0: Home content
              │     └── RouteCard.onBookTap  ──→  Tab 2 (Booking)
              │     └── RouteCard.onScheduleTap ─→ Tab 1 (Schedule)
              │
              ├── Tab 1: ScheduleScreen
              │     └── "Book This Route" button ─→ Tab 2 (Booking)
              │
              ├── Tab 2: BookingScreen
              │     └── form submit  ─────────────→ BookingConfirmationScreen
              │                                         └── "New Booking"
              │                                              └── pop + push BookingScreen
              │
              └── Tab 3: MapScreen
                    (no outgoing navigation)
```

All transitions between tabs are animated by `AppBottomNav`. The `HomeScreen → BookingScreen` navigation pre-fills the origin dropdown when triggered from a `RouteCard`.

---

## 11. External APIs Reference

### Schedule scraping

| Property | Value |
|----------|-------|
| URL | `https://ebusxpress.com/bus-schedule` |
| Method | GET |
| Headers | Mobile Chrome User-Agent, `Accept: text/html` |
| Response | HTML page containing schedule tables or headings |
| Timeout | 20 s |
| Fallback | `_fallbackSchedules()` hardcoded list |

### Booking submission

| Property | Value |
|----------|-------|
| URL | `https://ebusxpress.com/wp-admin/admin-ajax.php` |
| Method | POST |
| Content-Type | `application/x-www-form-urlencoded` |
| `action` | `elementor_pro_forms_send_form` |
| `form_id` | `ae0e763` |
| `post_id` | `19` |
| Timeout | 20 s |
| Response | JSON `{ success: bool, data: { message: string } }` |

### OSRM road routing

| Property | Value |
|----------|-------|
| Base URL | `https://router.project-osrm.org/route/v1/driving` |
| Method | GET |
| Parameters | `overview=full`, `geometries=geojson`, `steps=false` |
| Coordinate format | `lon,lat;lon,lat` (semicolon-separated) |
| Timeout | 10 s |
| Response | GeoJSON FeatureCollection with `routes[0].geometry.coordinates` |
| Fallback | `RouteWaypoints.points` straight-line coordinates |

### OpenStreetMap tiles

| Property | Value |
|----------|-------|
| URL template | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` |
| Attribution | © OpenStreetMap contributors |
| Auth | None |

---

## 12. Error Handling & Resilience

| Layer | Scenario | Handling |
|-------|---------|---------|
| ScraperService | Network timeout / exception | Returns `_fallbackSchedules()` |
| ScraperService | HTTP non-200 | Returns `_fallbackSchedules()` |
| ScraperService | HTML contains no times | Returns `_fallbackSchedules()` |
| ScheduleProvider | ScraperService throws | Sets `_error` message; UI shows it via a `SnackBar` or inline banner |
| BookingService | Network error / timeout / socket | Returns `BookingStatus.networkError` |
| BookingService | HTTP 4xx/5xx | Returns `BookingStatus.failed` with status code |
| BookingService | Non-JSON response body | String-matches for `"success":true`; otherwise `failed` |
| RoutingService | Any failure | Returns `route.points` straight-line fallback |
| MapScreen | Location permission denied | Shows error banner with "Open Settings" action |
| MapScreen | OSRM routes not loaded | Renders straight-line polylines; loading indicator displayed |
| BookingConfirmationScreen | `networkError` status | Orange warning banner; USSD/WhatsApp fallback always available |

---

## 13. Build & Deployment

### Generate assets (run once after cloning)

```bash
flutter pub get
dart run flutter_native_splash:create
dart run flutter_launcher_icons
```

### Android

```bash
flutter build apk --release                  # Fat APK (all ABIs)
flutter build apk --release --split-per-abi  # Split APKs (recommended)
flutter build appbundle --release             # AAB for Google Play
```

Adaptive icon background color: `#1A6B3A` (configured in `pubspec.yaml` under `flutter_launcher_icons`).

### iOS

```bash
flutter build ios --release
```

Open `ios/Runner.xcworkspace` in Xcode to archive and distribute via App Store Connect.

### Web

```bash
flutter build web --release
```

Output: `build/web/` — deploy to any static hosting (Firebase Hosting, Netlify, GitHub Pages, etc.).

### Windows

```bash
flutter build windows --release
```

Output: `build/windows/runner/Release/`.

### Running tests before release

```bash
flutter analyze     # Static analysis
flutter test        # Unit + widget tests
```

---

## 14. Testing

**Current test:** [test/widget_test.dart](test/widget_test.dart)

A basic smoke test that verifies the app widget tree renders without throwing and that the text "E-Bus Xpress" appears on screen.

```bash
flutter test
```

### Recommended additions

| Type | What to test |
|------|-------------|
| Unit — `BusRoute` | `formattedFare` formatting, `copyWith` correctness |
| Unit — `Booking` | `whatsAppMessage` URL encoding |
| Unit — `ScraperService` | `_parseFromTables` and `_parseFromHeadings` with fixture HTML; fallback on empty parse |
| Unit — `BookingService` | `_parseResponse` with success JSON, error JSON, and malformed bodies |
| Unit — `RoutingService` | Fallback to `route.points` when OSRM returns non-200 |
| Unit — `ScheduleProvider` | `routesFrom`, `findRoute`, `reverseOf`; `isLiveData` flag after fetch |
| Widget — `ScheduleTile` | "Next Departure" highlight renders when `isNext: true` |
| Widget — `RouteCard` | Displays fare and times; "Quick Book" taps fire callback |
| Integration | Full booking flow: form fill → submit → confirmation screen renders result |

---

## 15. Known Limitations & Roadmap

### Current limitations

| Area | Limitation |
|------|-----------|
| Scraping fragility | Schedule parsing depends on the HTML structure of ebusxpress.com. A site redesign can break parsing until the regex/selectors are updated. |
| No offline booking | Bookings require an active internet connection; there is no queue-and-retry mechanism. |
| No booking history | Confirmed bookings are not persisted locally; users cannot review past trips. |
| No user accounts | The app is anonymous — bookings are identified only by the name/phone submitted in the form. |
| No payment processing | Payment is handled entirely outside the app via USSD or WhatsApp. |
| OSRM rate limits | The public OSRM API has no published SLA; heavy traffic could be throttled. |
| Static route data | Bus stops and GPS coordinates are hardcoded. Adding a new route requires an app update. |
| Single provider | All schedule state lives in one `ChangeNotifier`; adding booking history would require a second provider or a more structured state solution. |

### Suggested roadmap

- **API-backed schedules:** Move schedule data to a lightweight backend (e.g. a Supabase table or Firebase Realtime Database) so routes and times can be updated without an app release.
- **Offline booking queue:** Store pending bookings in `shared_preferences` and retry submission when connectivity is restored.
- **Booking history:** Persist confirmed bookings locally with `sqflite` or `Isar`.
- **Push notifications:** Notify users of schedule changes or booking confirmations via Firebase Cloud Messaging.
- **Self-hosted OSRM:** Replace the public OSRM API with a self-hosted instance to improve reliability and remove rate-limit concerns.
- **Dynamic route data:** Fetch `RouteWaypoints` from a backend so new routes can be added without shipping an app update.
- **Analytics & crash reporting:** Integrate Firebase Crashlytics and Analytics to monitor real-world usage and failures.
- **Dark mode:** Add a dark color scheme variant to `AppTheme`.
- **Accessibility:** Audit and improve semantic labels on custom-painted widgets (splash bus, custom nav bar).

---

*Last updated: 2026-05-10*
