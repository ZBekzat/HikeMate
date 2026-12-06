# HikeMate — Team Agreement

## Project

- **Name:** HikeMate — Hiking Planner
- **Repository:** https://github.com/ZBekzat/HikeMate
- **Purpose:** Help hikers discover trails, review route and weather information, and plan personal trips.

## Owners and responsibilities

| Participant | Owned feature(s) | Responsibilities |
|---|---|---|
| Bekzat Zhumamurat | `features/trails/` | Trail catalogue, search, trail details, public API integration, weather composition and tests |
| Azamat Aidarkhan | `features/trips/`, `features/account/` | Trip CRUD, trip screens, login/logout, profile, settings and tests |

### Shared responsibilities

Both participants are responsible for reviewing the full application architecture, shared `core/` code, integration, adaptive layouts, dark theme, documentation, release readiness and defence preparation. Each participant must review the other participant's pull requests and understand the main decisions in the partner's area.

## API endpoints

- **Weather API provider:** Open-Meteo.
- **Geocoding base URL:** `https://geocoding-api.open-meteo.com/v1`
- **Forecast base URL:** `https://api.open-meteo.com/v1`
- **CRUD backend:** MockAPI.io.
- **MockAPI project base URL:** TODO — insert the project-specific URL after creating the resource.
- **CRUD resource:** `/trips`

The API contracts and base URLs must be verified before the real repositories are wired. Do not commit API secrets or private tokens.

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

- **Bekzat:** demonstrate and make offline code changes in Trails; explain public API, weather composition, cache and related tests.
- **Azamat:** demonstrate and make offline code changes in Trips and Account; explain CRUD, auth gate, storage and related tests.
- Both participants must review the other's feature and be ready to explain at least one design decision from the partner's area.

## Release responsibilities

Both participants verify the release build, signed APK, version metadata, changelog, About screen, screenshots and release notes. The participant who prepares a release must have it reviewed by the other before publishing.

## Open items

- [ ] Instructor approval of `PROPOSAL.md`.
- [ ] Create the MockAPI project and add its project-specific base URL above.
- [ ] Verify the Open-Meteo API request/response contract used by the app.
- [ ] Confirm both participants' Git commit author names and emails.
