# HikeMate

HikeMate helps hikers discover Almaty mountain destinations and plan personal trips.

## Features and screens

- **Trails:** nine Almaty destination pins, Cyrillic and English search, category filters, qualified published route figures, and clear unavailable-track/weather states.
- **Trips:** selectable in-memory or MockAPI create, read, edit, status changes and confirmed deletion, with each trip joined to its trail for details.
- **Account:** sign-in gate, profile, sign-out and theme/settings information.

All nine proposal screens are reachable: Login, Trails, Trail Details, My Trips, Create Trip, Edit Trip, Trip Details, Profile, and Settings/About.

## Architecture

Feature-first layers live under `lib/features/`.
Each feature has typed models, repository contracts, deterministic fakes, and ChangeNotifier state.
Provider builds the app dependency graph in `main.dart`.
Shared theme, environment and API helpers live under `lib/core/`.
Only the Trips feature has a real service repository. Trails and Account remain fake-backed in every mode.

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

Run MockAPI Trips mode with:

```powershell
flutter run --dart-define=USE_FAKES=false
```

Mixed mode uses MockAPI `https://6b190268024dcaf4a4c1b699.mockapi.io/trips` for Trips. Trails and authentication continue to use deterministic fakes. Override the host with `--dart-define=TRIPS_API_HOST=your-host.mockapi.io` when needed.

## Tests and analysis

```powershell
dart format .
flutter analyze
flutter test
& 'C:\Program Files\Git\bin\bash.exe' tool/check_layers.sh
```

The test suite covers the offline catalogue, account and trip behavior, and MockAPI repository behavior. MockAPI repository tests use an injected HTTP mock and make no network requests.

## Current status and limitations

Fake mode (`USE_FAKES=true`) works offline with deterministic trip CRUD. Mixed mode (`USE_FAKES=false`) requires network access for Trips and uses MockAPI at `/trips`; Trails and Account remain fake. The app composition stores the demo auth token through platform secure storage; tests use in-memory token storage. The destination catalogue has curated point markers but no verified route geometry; route figures are qualified by source trailhead and variant. Weather is not connected. Trip data in MockAPI is remote and requires connectivity. Existing MockAPI records with unrecognized Faker.js statuses are normalized to `Planned` by the current Trip model. OpenStreetMap and Open-Meteo are not connected. No release APK or signed release is included.

See [architecture decisions](docs/decisions.md).
