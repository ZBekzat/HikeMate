# HikeMate

HikeMate helps hikers discover Almaty mountain destinations and plan personal trips.

## Features and screens

- **Trails:** OpenStreetMap Overpass hiking relations and named path segments, debounced server-side search, interactive OSM maps with separate route segments, and nine curated Almaty destination anchors.
- **Trips:** selectable in-memory or MockAPI create, read, edit, status changes and confirmed deletion, with each trip joined to its trail for details.
- **Account:** sign-in gate, profile, sign-out and theme/settings information.

All nine proposal screens are reachable: Login, Trails, Trail Details, My Trips, Create Trip, Edit Trip, Trip Details, Profile, and Settings/About.

## Architecture

Feature-first layers live under `lib/features/`.
Each feature has typed models, repository contracts, deterministic fakes, and ChangeNotifier state.
Provider builds the app dependency graph in `main.dart`.
Shared theme, environment and API helpers live under `lib/core/`.
Trips use FakeTripRepository in fake mode and MockAPI in mixed mode. Trails use FakeTrailRepository in fake mode and Overpass in mixed mode. Authentication remains fake-backed in both modes.

```text
lib/
  core/       API, secure storage, theme, shared widgets
  features/
    trails/   models, fake and Overpass repositories, debounced state, catalogue/map screens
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

Mixed mode uses MockAPI `https://6b190268024dcaf4a4c1b699.mockapi.io/trips` for Trips and OpenStreetMap Overpass `https://overpass-api.de/api/interpreter` for Trails. Authentication remains fake. Override hosts with `--dart-define=TRIPS_API_HOST=your-host.mockapi.io` or `--dart-define=OVERPASS_HOST=overpass-api.de` when needed.

## Tests and analysis

```powershell
dart format .
flutter analyze
flutter test
& 'C:\Program Files\Git\bin\bash.exe' tool/check_layers.sh
```

The test suite covers the offline catalogue, account and trip behavior, and MockAPI repository behavior. MockAPI repository tests use an injected HTTP mock and make no network requests.

## Current status and limitations

Fake mode (`USE_FAKES=true`) works offline with curated destination anchors and in-memory trip CRUD. Mixed mode (`USE_FAKES=false`) requires network access for MockAPI Trips and Overpass Trails. Overpass searches the bounded Almaty box `(42.95,76.80,43.25,77.25)` with a 700 ms client debounce and a 50-object output limit. Relation member ways are rendered as separate segments; named highway ways are shown as mapped path segments, not necessarily complete routes. Some curated destinations have no matching OSM geometry. The app stores the demo auth token through platform secure storage; tests use in-memory token storage. OSM tiles use the standard HTTPS tile endpoint without no-cache headers or prefetching and display visible attribution; see the About screen for the copyright page and ODbL. Weather is not connected. Existing MockAPI records with unrecognized Faker.js statuses are normalized to `Planned` by the current Trip model. No release APK or signed release is included.

See [architecture decisions](docs/decisions.md).
