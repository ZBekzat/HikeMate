# HikeMate — Team Agreement

## Project

- **Name:** HikeMate — Hiking Planner
- **Repository:** https://github.com/ZBekzat/HikeMate
- **Purpose:** Help hikers discover trails, review route and weather information, and plan personal trips.

## Owners and responsibilities

| Participant | Owned feature(s) | Responsibilities |
|---|---|---|
| Bekzat Zhumamurat | `features/trails/` | Trail catalogue, Overpass API integration, debounced trail search, trail details, Open-Meteo weather composition and tests |
| Azamat Aidarkhan | `features/trips/`, `features/account/` | Trip CRUD, trip screens, login/logout, profile, settings and tests |

### Shared responsibilities

Both participants are responsible for reviewing the full application architecture, shared `core/` code, integration, adaptive layouts, dark theme, documentation, release readiness and defence preparation. Each participant must review the other participant's pull requests and understand the main decisions in the partner's area.

## API endpoints

### Public trail catalogue

- **Provider:** OpenStreetMap Overpass API.
- **Interpreter endpoint:** `https://maps.vk.com/osm/tools/overpass/api/interpreter` (host `maps.vk.com`, path configurable with `OVERPASS_ENDPOINT_PATH`).
- **Query:** `POST` to the configured interpreter path with URL-encoded `data=<Overpass QL>`, matching named `route=hiking|foot` relations and named `highway=path|footway|track|steps` ways.
- **Search behavior:** 700 ms debounce, at least two characters, a maximum 80-character query, escaped regex input, server-side matching across `name`, `name:ru`, `name:kk` and `alt_name`.
- **Area and limits:** empty query returns the nine curated destinations without HTTP. A known destination/alias queries a clamped `(±0.04° latitude, ±0.06° longitude)` box around that destination inside `(42.95,76.80,43.25,77.25)`. Other text gets one bounded central Almaty box `(43.06,76.97,43.14,77.07)`; it does not trigger a full-region query or parallel tile scan. Requests use a 25-second server timeout and 50-object output cap.
- **Mapping:** relation member geometry is kept in separate ordered segments; a `backward` role reverses only that member. Named ways are shown as mapped path segments, not assumed complete routes. Curated anchors stay available when mapped geometry is missing.
- **Map tiles and photos:** OSM tiles render in fake and mixed modes for the visible map only; fake mode makes no Overpass, Open-Meteo or MockAPI calls. Do not prefetch or cache tiles for offline use. Curated cards/details use bundled, optimized Commons photographs when an exact licensed image is verified; use the designed placeholder when no verified image is available. Keep credits in `docs/trail_image_attributions.md`.
- **Model conversion:** OSM tags populate typed Trail fields; valid `distance`/`length`, `ascent`, `sac_scale`, `difficulty` and `network` tags are parsed when present. Missing values stay null and weather stays null.
- **Usage:** 700 ms client debounce; retain curated destinations on request failure; no automatic retry. Broad full-region queries were observed to time out. Identify OSM tiles with `kz.bekzat.hike_mate`, respect server caching headers, and do not prefetch tiles.

### Weather

- **Provider:** Open-Meteo Forecast API.
- **Forecast base URL:** `https://api.open-meteo.com/v1`.
- **Forecast endpoint:** `/forecast`.
- **Inputs:** latitude and longitude from the selected trail.
- **Request:** GET /v1/forecast using the shared ApiClient, with current/hourly/daily WMO and weather variables, a three-day horizon, auto timezone, Celsius, km/h and mm.
- **Mode:** FakeWeatherRepository in fake mode (offline, demo-labelled); OpenMeteoWeatherRepository in mixed mode.
- **Owner:** Bekzat Zhumamurat owns the weather repository, parsing, state/cache, UI integration and tests. Weather errors do not block Trails or Trips.
- Weather is optional supplementary information; a weather API failure must not prevent trail browsing.

### Personal trip CRUD

- **Provider:** MockAPI.io.
- **Project base URL:** `https://6b190268024dcaf4a4c1b699.mockapi.io`.
- **Resource:** `/trips`.

The app sends unauthenticated CRUD requests through the shared `ApiClient`; configure `TRIPS_API_HOST` with the hostname only when changing environments. Do not commit API secrets or private tokens.

## Data model summary

- **Trail:** OSM element ID/type, localized names, coordinates, separate route geometry segments, nullable distance/ascent/difficulty/network fields and nullable weather summary.
- **Trip:** ID, trail ID, date, status, nullable notes and nullable server timestamp.
- **WeatherSummary:** nullable temperature, precipitation probability, wind speed and weather code.
- **Join:** Trip Details composes a Trip with its Trail by `trailId`; the join has a unit test.

## Architecture and rules

- Feature-first structure under `lib/features/`.
- Shared infrastructure under `lib/core/`.
- UI communicates with ChangeNotifier/view-model state; repositories own data access.
- Every feature has its own model, repository interface, fake repository, real repository, ChangeNotifier, screens and tests as appropriate.
- All lists implement loading, error, empty and data states.
- Use deterministic fakes for the exam demonstration with `--dart-define=USE_FAKES=true`; `false` selects Overpass Trails and MockAPI Trips while authentication stays fake.
- No backend SDKs; use Dart `http` and repositories.
- Pull requests must be reviewed by the other participant.
- Keep commits focused and attributable to the person who performed the work.
- The final `git shortlog -sn` must show neither participant below 35% of commits.

## Defence ownership

- **Bekzat:** demonstrate and make offline code changes in Trails; explain Overpass QL search, OpenStreetMap mapping, weather composition, cache and related tests.
- **Azamat:** demonstrate and make offline code changes in Trips and Account; explain CRUD, auth gate, storage and related tests.
- Both participants must review the other's feature and be ready to explain at least one design decision in the partner's area.

## Release responsibilities

Both participants verify the release build, signed APK, version metadata, changelog, About screen, screenshots and release notes. The participant who prepares a release must have it reviewed by the other before publishing.

## Open items

- [ ] Instructor approval of `PROPOSAL.md`.
- [x] Create the MockAPI project and add its project-specific base URL above.
- [ ] Verify the selected Overpass instance and the exact Overpass QL request/response contract.
- [ ] Verify the Open-Meteo forecast request/response contract.
- [ ] Confirm both participants' Git commit author names and emails.
