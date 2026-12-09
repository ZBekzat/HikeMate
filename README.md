# HikeMate

HikeMate helps hikers discover demo trails, review route conditions, and plan personal trips.

## Features and screens

- **Trails:** deterministic catalogue, repository-query search, difficulty filters, route geometry preview and demo weather.
- **Trips:** in-memory create, read, edit, status changes and confirmed deletion, with each trip joined to its trail for details.
- **Account:** sign-in gate, profile, sign-out and theme/settings information.

All nine proposal screens are reachable: Login, Trails, Trail Details, My Trips, Create Trip, Edit Trip, Trip Details, Profile, and Settings/About.

## Architecture

Feature-first layers live under `lib/features/`.
Each feature has typed models, repository contracts, deterministic fakes, and ChangeNotifier state.
Provider builds the app dependency graph in `main.dart`.
Shared theme, environment and API helpers live under `lib/core/`.
Real service repositories are intentionally not connected yet.

```text
lib/
  core/       API, secure storage, theme, shared widgets
  features/
    trails/   models, fake repository, state, catalogue/detail screens
    trips/    models, fake repository, join service, state, trip screens
    account/  auth models/repository, state, profile/settings screens
test/         offline unit and widget tests
docs/         architecture decisions
```

## Run

```powershell
flutter run --dart-define=USE_FAKES=true
```

Default mode is fake mode. Demo credentials: `hiker@example.com` / `hike123`.

## Tests and analysis

```powershell
dart format .
flutter analyze
flutter test
& 'C:\Program Files\Git\bin\bash.exe' tool/check_layers.sh
```

The current suite contains 29 deterministic offline unit and widget tests.

## Current status and limitations

The app runs entirely on deterministic fakes. The application composition stores its demo auth token through platform secure storage; tests use in-memory token storage. Fake search filters the fixed demo catalogue; F4 server-side search remains incomplete until an Overpass repository is implemented. The route map draws bundled geometry without external tiles. Trips remain in memory for the app process. Overpass, Open-Meteo, and MockAPI endpoints are documented configuration targets only; F8 real API integration is incomplete. No release APK or signed release is included.

See [architecture decisions](docs/decisions.md).
