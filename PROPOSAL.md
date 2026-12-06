# HikeMate — Project Proposal

## 1. User and product sentence

HikeMate is a hiking planner for people who want to discover hiking trails, understand basic route conditions, and organize their own trips. A user can search for hiking routes, review route geometry and available trail details, check weather at the route location, and save a planned trip.

## 2. Features and owners

| Feature folder | Scope | Owner |
|---|---|---|
| `lib/features/trails/` | Trail catalogue from OpenStreetMap, debounced server-side search, trail details, weather information | Bekzat Zhumamurat |
| `lib/features/trips/` | Personal trips: create, read, update and delete; trip details and status | Azamat Aidarkhan |
| `lib/features/account/` | Login/logout flow, profile, settings and About screen | Azamat Aidarkhan |

Shared code under `lib/core/`, app integration, release work and documentation will be reviewed by both participants. Each participant will review the other's pull requests.

## 3. Screens

1. **Login** — sign-in form; loading, validation and error states.
2. **Trails** — searchable trail catalogue; loading, error, empty, data and stale-cache states.
3. **Trail Details** — selected trail's location, route geometry, available distance/elevation/difficulty and weather; loading and error states for weather.
4. **My Trips** — user's saved trips; loading, error, empty and data states.
5. **Create Trip** — form to select a trail, date, status and notes; field-level validation and in-flight state.
6. **Edit Trip** — edit an existing trip with prefilled values and validation.
7. **Trip Details** — trip information, including the related trail summary; loading, error and not-found states.
8. **Profile** — signed-in user information and sign-out action.
9. **Settings / About** — theme preference, app version, mode, environment and API host.

All screens will be reachable through the app navigation. The first-launch path begins at Login and leads to the Trails screen after sign-in. Fake mode will provide deterministic data for every screen.

## 4. Data and APIs

### Public catalogue API

- **OpenStreetMap Overpass API** will provide the trail catalogue. The app will query hiking route relations using the `route=hiking` tag and request geometry for the selected map region.
- **Overpass endpoint:** `https://overpass-api.de/api/interpreter`.
- Search-as-you-type will use a debounce and send a new Overpass QL query that searches the route `name` tag within the selected region. It will not fetch the whole catalogue and filter it locally.
- The app will request only a bounded region, cache successful catalogue responses in a local JSON file, and show a stale-data banner when the cached catalogue is used offline.
- OpenStreetMap route metadata may be incomplete. The app will calculate route length from returned geometry where possible; elevation gain and difficulty will be optional when source tags are missing.
- **Open-Meteo Forecast API** will provide weather information using route coordinates. Weather is supplementary and does not replace the public trail catalogue API.

### CRUD backend

- **MockAPI.io** is the planned CRUD service for the personal trip collection.
- Planned resource: `/trips`.
- The exact project-specific base URL will be recorded in `TEAM.md` after the MockAPI project is created.

### Models

**Trail**
- `id: String` — OpenStreetMap element type and ID.
- `name: String`
- `latitude: double`
- `longitude: double`
- `geometry: List<GeoPoint>` — nested route coordinates.
- `distanceKm: double?` — nullable when geometry is insufficient.
- `elevationGainM: double?` — nullable when elevation data is unavailable.
- `difficulty: String?` — nullable when the source has no difficulty tag.
- `network: String?` — nullable OSM hiking network classification.
- `weather: WeatherSummary?` — nullable composed weather data.

**GeoPoint**
- `latitude: double`
- `longitude: double`

**Trip**
- `id: String`
- `trailId: String`
- `date: String` — ISO-8601 date.
- `status: String` — Planned, Completed or Cancelled.
- `notes: String?` — nullable user notes.
- `createdAt: String?` — nullable server timestamp.

**WeatherSummary**
- `temperatureC: double?`
- `precipitationProbability: int?`
- `windSpeedKmh: double?`
- `weatherCode: int?`

The Trip Details screen will compose a Trip with its related Trail through a repository/model-level join. The join will have a unit test. Weather is also mapped into a typed model and tested.

## 5. Storage and device feature

- Auth token: secure storage.
- Theme and small user preferences: shared preferences.
- Trail catalogue cache: local JSON file cache, including the time it was saved; cached data is shown with a stale-data banner when offline.
- Trip collection: remote CRUD backend; offline state and last error are shown honestly, without pretending unsent changes were saved.
- Device feature: share a trail or trip summary as text using the platform share sheet, if the implementation can be completed and tested without compromising required scope.

## 6. Team split

See `TEAM.md` for owners, responsibilities, collaboration rules and defence areas.

## 7. Risks and fallbacks

1. **Overpass availability, response time or rate limits.** Query only the selected region, debounce searches, avoid repeated requests, cache successful responses and use the last cached catalogue with a stale banner offline. For first launch in fake mode, provide deterministic fake routes.
2. **Incomplete OpenStreetMap route tags or geometry.** Treat difficulty and elevation as nullable, derive distance only when geometry is usable, and explain unavailable details rather than inventing values.
3. **MockAPI configuration or network failure.** Keep deterministic FakeTripRepository for all screens and tests. Document the real backend base URL in `TEAM.md`; show an explicit offline/error state and retry action when the service cannot be reached.

## 8. Scope agreement

This proposal is a scope contract after instructor approval. Any change after week 13 will be agreed in writing here before implementation.

## 9. Approval record

- **Status:** Approved by the course instructor (confirmation reported by the project team).
- **Approval date:** 6 December 2026.
