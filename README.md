# E-Bus Xpress

**Live bus schedules, interactive maps, and easy seat booking for E-Bus Xpress services in Uganda.**

[![Flutter](https://img.shields.io/badge/Flutter-3.11.5+-02569B?logo=flutter)](https://flutter.dev)
[![Dart](https://img.shields.io/badge/Dart-3.11.5+-0175C2?logo=dart)](https://dart.dev)
[![Platform](https://img.shields.io/badge/Platform-Android%20|%20iOS%20|%20Web-green)](#)
[![Version](https://img.shields.io/badge/Version-1.0.0-blue)](#)

---

## Table of Contents

- [About](#about)
- [Features](#features)
- [Screenshots](#screenshots)
- [Tech Stack](#tech-stack)
- [Getting Started](#getting-started)
- [Project Structure](#project-structure)
- [Configuration](#configuration)
- [External Integrations](#external-integrations)
- [App Flow](#app-flow)
- [Contributing](#contributing)
- [License](#license)

---

## About

E-Bus Xpress is a Flutter mobile application that gives passengers in Uganda real-time access to bus schedules, an interactive route map, and a direct seat-booking flow for the [E-Bus Xpress](https://ebusxpress.com) service operating between Jinja, Iganga, Mbiko, and Buwenge.

The app scrapes live schedule data from the E-Bus Xpress website and gracefully falls back to a bundled offline schedule when the network is unavailable, so users always see useful information.

---

## Features

- **Live Schedule Scraping** — Fetches up-to-date departure and return times directly from the E-Bus Xpress website; falls back to a cached offline schedule automatically.
- **Interactive Route Map** — OpenStreetMap-powered map with road-following polylines (via OSRM), named bus stops, real-time GPS location, and route filtering chips.
- **Seat Booking** — Full booking form with origin/destination dropdowns, passenger count, date picker (up to 90 days), fare preview, and direct submission to the E-Bus Xpress website.
- **Booking Confirmation** — Post-booking screen with payment shortcuts: MTN/Airtel USSD dialer (`*165*22#`), pre-filled WhatsApp message, and website link.
- **Animated Splash Screen** — Custom-painted bus animation with rotating wheels and speed lines on startup.
- **Next Departure Highlight** — Schedule screen automatically highlights the next upcoming departure based on the current time.
- **Responsive Design** — Scales correctly across phone sizes using `flutter_screenutil` (design baseline: 412×917 px).
- **Offline Support** — Hardcoded fallback schedules ensure the app is fully usable without a network connection.

---

## Screenshots

> Add screenshots here after running the app on a device or emulator.

| Home | Schedule | Booking | Map |
|------|----------|---------|-----|
| *![Home Screen](assets/images/home.png)* | *![Schedule](assets/images/sch.png)* | *![Booking](assets/images/bok.png)* | *![Map](assets/images/map.png)* |

---

## Tech Stack

| Layer | Technology |
|-------|-----------|
| Framework | Flutter 3.x (Dart 3.11.5+) |
| UI Design | Material Design 3 |
| State Management | Provider 6.1 (`ChangeNotifier`) |
| HTTP Client | `http` 1.2 |
| HTML Parsing | `html` 0.15 (schedule scraping) |
| Maps | `flutter_map` 7.0 + OpenStreetMap tiles |
| Road Routing | OSRM public API |
| Geolocation | `geolocator` 13 + `permission_handler` 11 |
| Responsive Layout | `flutter_screenutil` 5.9 |
| Local Storage | `shared_preferences` 2.3 |
| Date/Time Formatting | `intl` 0.19 |
| Loading Animations | `shimmer` 3.0 |
| Deep Links | `url_launcher` 6.2 |
| Splash Screen | `flutter_native_splash` 2.3 |
| App Icon Generation | `flutter_launcher_icons` 0.14 |

---

## Getting Started

### Prerequisites

| Tool | Minimum Version |
|------|----------------|
| Flutter SDK | 3.11.5 |
| Dart SDK | 3.11.5 (bundled with Flutter) |
| Android Studio or VS Code | Latest stable |
| Xcode (iOS builds only) | 15+ |

Verify your Flutter installation:

```bash
flutter doctor
```

### Installation

```bash
# 1. Clone the repository
git clone https://github.com/<your-username>/ebus_xpress.git
cd ebus_xpress

# 2. Install dependencies
flutter pub get

# 3. Generate splash screen and launcher icons (first run only)
dart run flutter_native_splash:create
dart run flutter_launcher_icons

# 4. Run the app
flutter run
```

### Platform targets

```bash
flutter run -d android    # Android device or emulator
flutter run -d ios        # iOS simulator (macOS only)
flutter run -d chrome     # Web (Chrome)
flutter run -d windows    # Windows desktop
```

### Android permissions

The following permissions are declared in `android/app/src/main/AndroidManifest.xml`:

| Permission | Purpose |
|-----------|---------|
| `ACCESS_FINE_LOCATION` | Real-time GPS dot on the route map |
| `ACCESS_COARSE_LOCATION` | Fallback coarse location |
| `INTERNET` | Schedule scraping, booking submission, map tiles |

### iOS setup

Add the following key to `ios/Runner/Info.plist` if not already present:

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>E-Bus Xpress uses your location to show your position on the route map.</string>
```

---

## Project Structure

```
ebus_xpress/
├── lib/
│   ├── main.dart                           # Entry point — ScreenUtil, Provider, orientation lock
│   ├── theme/
│   │   └── app_theme.dart                  # Global Material 3 theme and color constants
│   ├── models/
│   │   ├── bus_route.dart                  # BusRoute data class
│   │   ├── booking.dart                    # Booking data class
│   │   └── route_waypoints.dart            # RouteWaypoints, BusStop, and static GPS data
│   ├── providers/
│   │   └── schedule_provider.dart          # ChangeNotifier — schedule state and fetch logic
│   ├── services/
│   │   ├── scraper_service.dart            # HTML scraper for live schedules
│   │   ├── booking_service.dart            # Booking form submission via Elementor Pro AJAX
│   │   └── routing_service.dart            # OSRM road-following polyline fetch
│   ├── screens/
│   │   ├── splash_screen.dart              # Animated 5-second splash
│   │   ├── home_screen.dart                # Route cards and bottom nav hub
│   │   ├── schedule_screen.dart            # Tabbed departure and return times
│   │   ├── booking_screen.dart             # Booking form with fare preview
│   │   ├── booking_confirmation_screen.dart # Result banner and payment shortcuts
│   │   └── map_screen.dart                 # Interactive flutter_map
│   └── widgets/
│       ├── app_bottom_nav.dart             # Floating pill-shaped navigation bar
│       ├── route_card.dart                 # Route summary card
│       └── schedule_tile.dart              # Time slot tile with shimmer variant
├── assets/
│   └── images/
│       ├── ebus_logo.png                   # Source for app icon
│       ├── bg_img.png                      # Hero section background
│       └── widget_img.png                  # Bus illustration overlay
├── android/                                # Android native project
├── ios/                                    # iOS native project
├── web/                                    # Web build support
├── windows/                                # Windows desktop support
├── test/
│   └── widget_test.dart                    # Basic smoke test
├── pubspec.yaml                            # Dependency manifest
└── analysis_options.yaml                   # Dart linter config
```

---

## Configuration

Key settings in `pubspec.yaml`:

| Setting | Value | Purpose |
|---------|-------|---------|
| App version | `1.0.0+1` | Semantic version + build number |
| Design size | `412 × 917 px` | ScreenUtil baseline resolution |
| Splash background | `#F6FBF6` | Native splash screen color |
| Adaptive icon background | `#1A6B3A` | Android adaptive icon background |
| Orientation | Portrait only | Locked in `main.dart` via `SystemChrome` |
| Status bar | Transparent, light icons | Set in `main.dart` via `SystemUiOverlayStyle` |

---

## External Integrations

| Service | URL | Purpose | Auth |
|---------|-----|---------|------|
| E-Bus Xpress Schedule | `https://ebusxpress.com/bus-schedule` | Live HTML schedule scraping | None |
| E-Bus Xpress Booking | `https://ebusxpress.com/wp-admin/admin-ajax.php` | Elementor Pro form submission | None |
| OSRM Routing | `https://router.project-osrm.org/route/v1/driving` | Road-following polylines | None |
| OpenStreetMap Tiles | `https://tile.openstreetmap.org/{z}/{x}/{y}.png` | Map tile rendering | None |
| Device GPS | System API | Real-time location on map | `ACCESS_FINE_LOCATION` |

---

## App Flow

```
App Launch
    │
    ▼
SplashScreen  (5-second animated bus)
    │  fade transition
    ▼
HomeScreen
    │
    ├── [Home Tab]      → Route cards list
    │        │  tap card
    │        ▼
    ├── [Schedule Tab]  → Departure & return times (tabbed by route)
    │        │  tap "Book"
    │        ▼
    ├── [Booking Tab]   → Booking form → submit
    │        │
    │        ▼
    │   BookingConfirmationScreen
    │        ├── USSD dialer  (*165*22#)
    │        ├── WhatsApp link
    │        ├── Website link
    │        └── "New Booking" → back to Booking Tab
    │
    └── [Map Tab]       → Interactive OpenStreetMap with route polylines
```

---

## Contributing

1. Fork the repository.
2. Create a feature branch: `git checkout -b feature/your-feature`.
3. Commit your changes: `git commit -m "Add your feature"`.
4. Push to the branch: `git push origin feature/your-feature`.
5. Open a Pull Request against `master`.

Please run `flutter analyze` and `flutter test` before submitting a PR.

---

## License

This project is licensed under the MIT License.

---

*Built with Flutter for E-Bus Xpress Uganda.*
