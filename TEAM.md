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
- **Interpreter endpoint:** `https://overpass-api.de/api/interpreter`.
- **Query:** Overpass QL relation search using `route=hiking`, optional route-name matching, a bounded map region and `out geom`.
- **Search behavior:** debounce text input and send a new server-side query; do not download the whole catalogue and filter locally.
- **Usage:** keep requests bounded, cache results and identify the application with an appropriate User-Agent where the client permits it.

### Weather

- **Provider:** Open-Meteo Forecast API.
- **Forecast base URL:** `https://api.open-meteo.com/v1`.
- **Forecast endpoint:** `/forecast`.
- **Inputs:** latitude and longitude from the selected trail.
- Weather is optional supplementary information; a weather API failure must not prevent trail browsing.

### Personal trip CRUD

- **Provider:** MockAPI.io.
- **Project base URL:** TODO — insert the project-specific URL after creating the resource.
- **Resource:** `/trips`.

The MockAPI project-specific base URL and the exact request/response contracts must be verified before the real repositories are wired. Do not commit API secrets or private tokens.

## Data model summary

- **Trail:** OSM element ID/type, name, coordinates, route geometry, nullable distance/elevation/difficulty/network fields and nullable weather summary.
- **Trip:** ID, trail ID, date, status, nullable notes and nullable server timestamp.
- **WeatherSummary:** nullable temperature, precipitation probability, wind speed and weather code.
- **Join:** Trip Details composes a Trip with its Trail by `trailId`; the join has a unit test.

## Architecture and rules

- Feature-first structure under `lib/features/`.
- Shared infrastructure under `lib/core/`.
- UI communicates with ChangeNotifier/view-model state; repositories own data access.
- Every feature has its own model, repository interface, fake repository, real repository, ChangeNotifier, screens and tests as appropriate.
- All lists implement loading, error, empty and data states.
- Use deterministic fakes for the exam demonstration with `--dart-define=USE_FAKES=true`.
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
- [ ] Create the MockAPI project and add its project-specific base URL above.
- [ ] Verify the selected Overpass instance and the exact Overpass QL request/response contract.
- [ ] Verify the Open-Meteo forecast request/response contract.
- [ ] Confirm both participants' Git commit author names and emails.
