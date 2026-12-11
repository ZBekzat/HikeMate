# HikeMate

HikeMate helps hikers discover Almaty mountain destinations and plan personal trips.

## Features and screens

- **Trails:** OpenStreetMap Overpass hiking relations and named path segments, debounced server-side search, interactive OSM maps with separate route segments, nine curated Almaty destination anchors, and optional Open-Meteo current/hourly/daily forecasts.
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

Mixed mode uses MockAPI `https://6b190268024dcaf4a4c1b699.mockapi.io/trips` for Trips and the VK Maps hosted Overpass interpreter `https://maps.vk.com/osm/tools/overpass/api/interpreter` for Trails. Authentication remains fake. Override the interpreter host/path with `--dart-define=OVERPASS_HOST=maps.vk.com` and `--dart-define=OVERPASS_ENDPOINT_PATH=/osm/tools/overpass/api/interpreter`; live weather uses `WEATHER_API_HOST=api.open-meteo.com`.

### Weather

Weather uses the shared ApiClient and injected WeatherRepository. Current fields include temperature, apparent temperature, humidity, precipitation, WMO code and wind. Hourly fields include temperature, precipitation probability/amount, WMO code, wind, gust and snowfall. Daily fields include min/max temperature, precipitation probability, wind and sunrise/sunset. Requests use Celsius, km/h, mm, automatic timezone and a three-day range. Fake mode returns clearly labelled demo values without network requests; mixed mode queries https://api.open-meteo.com/v1/forecast. Forecasts represent the selected point, not the full route, every altitude, or an avalanche/safety report. Attribution: [Open-Meteo](https://open-meteo.com/) under [CC BY 4.0](https://creativecommons.org/licenses/by/4.0/); see the [API documentation](https://open-meteo.com/en/docs) and [terms](https://open-meteo.com/en/terms).

OSM map tiles display in both fake and mixed modes. Fake mode still uses local trail, trip, account and weather data; only ordinary visible map tile requests use the network. The map does not prefetch tiles or cache them for offline use. Curated destination cards and details use local Commons photos where an exact licensed file is verified; missing photos use an in-app fallback. See [trail photo attributions](docs/trail_image_attributions.md) for the included files, licenses and destinations that still need a verified photo.

## Tests and analysis

```powershell
dart format .
flutter analyze
flutter test
& 'C:\Program Files\Git\bin\bash.exe' tool/check_layers.sh
```

The test suite covers the offline catalogue, account and trip behavior, and MockAPI repository behavior. MockAPI and Open-Meteo repository tests use injected HTTP mocks and make no network requests.

## Current status and limitations

Fake mode (`USE_FAKES=true`) uses curated destination anchors and in-memory trip CRUD without calling trail, weather, or trip APIs. Viewing a map still loads ordinary visible OSM tiles and requires internet access. Mixed mode (`USE_FAKES=false`) requires network access for MockAPI Trips and Overpass Trails. Empty trail search returns curated locations without HTTP. Known destination searches use a small clamped box around that destination; arbitrary terms use the limited central Almaty search box rather than a broad full-region request, which has timed out. Online searches are debounced by 700 ms and results are capped at 50. Relation member ways are rendered as separate segments; named highway ways are shown as mapped path segments, not necessarily complete routes. Some curated destinations have no matching OSM geometry. The app stores the demo auth token through platform secure storage; tests use in-memory token storage. OSM tiles use the standard HTTPS tile endpoint without no-cache headers or prefetching and display visible attribution; see the About screen for the copyright page and ODbL. Weather uses Open-Meteo for current, hourly and three-day point forecasts in mixed mode; fake mode uses labelled demo values without weather API requests. See the Weather section below for attribution and limitations. Existing MockAPI records with unrecognized Faker.js statuses are normalized to `Planned` by the current Trip model. No release APK or signed release is included.
Fake mode (`USE_FAKES=true`) uses curated destination anchors and in-memory trip CRUD without calling trail, weather, or trip APIs. Viewing a map still loads ordinary visible OSM tiles and requires internet access. Mixed mode (`USE_FAKES=false`) requires network access for MockAPI Trips and Overpass Trails. Empty search returns the nine curated destinations locally. Named curated searches issue one request around the selected destination; other terms use one small central Almaty search window. This bounds query cost because broad full-region Overpass requests have been timing out. Search is debounced for 700 ms and results are capped at 50 elements. Relation member ways are rendered as separate segments; named highway ways are shown as mapped path segments, not necessarily complete routes. Some curated destinations have no matching OSM geometry. The app stores the demo auth token through platform secure storage; tests use in-memory token storage. OSM tiles use the standard HTTPS tile endpoint without no-cache headers or prefetching and display visible attribution; see the About screen for the copyright page and ODbL. Weather uses Open-Meteo for current, hourly and three-day point forecasts in mixed mode; fake mode uses labelled demo values without weather API requests. See the Weather section below for attribution and limitations. Existing MockAPI records with unrecognized Faker.js statuses are normalized to `Planned` by the current Trip model. No release APK or signed release is included.

See [architecture decisions](docs/decisions.md).
