# Almaty destination catalogue sources

The Trails feature contains nine curated destination pins. Coordinates match the destination values specified for this catalogue. Each item is a point of interest, not a claim that a particular trail starts at that point. No GPX or route geometry is bundled with the pins; the app labels each item as a location pin until a mapped track is found.

## Source references

- Kok-Zhailau plateau and published route variants: [Charyn Kok-Zhailau](https://charyn.kz/eng/places/kok-zhailau/).
- Published route distance, ascent, and difficulty for Butakovka and Gorelnik: [Kazakhstan Tourism hikes near Almaty](https://www.kazakhstantourism.org/hikes-near-almaty/).
- Furmanov route from Medeu and Kok-Zhailau range route figures: [Charyn hiking overview](https://charyn.kz/eng/where-to-go/hiking/).
- Furmanov, Butakovskiy, Kimasar, and Big Almaty Lake map points: [Furmanov Peak](https://mapcarta.com/39563706), [Butakovskiy Waterfall](https://mapcarta.com/N1843570839), [Kimasar Waterfall](https://mapcarta.com/N11985152042), [Big Almaty Lake](https://mapcarta.com/Big_Almaty_Lake_R3427772).
- Gorelnik valley and waterfall location context: [Charyn Gorelnik](https://charyn.kz/eng/places/gorelnik/).
- Kumbel and Three Brothers elevations: [Kazakhstan protected-area reference](https://old.adilet.zan.kz/rus/docs/V2500036696/compare/eng). Place naming cross-check: [GeoNames](https://www.geonames.org/).

## Route measurements

Distance and ascent are included only for published, specific route variants. They are not computed from destination coordinates, and ascent is not the destination's altitude. The displayed context names the published trailhead and whether the distance is one way or return when that information is available.

- Kok-Zhailau: about 5.7 km one way and 917 m ascent on one published GPS route from Ak-Bulak. Other route variants differ.
- Furmanov Peak: about 14–15 km return and about 1,360 m ascent from Medeu via Kimasar.
- Butakovsky Waterfall: about 5 km return and 370 m ascent from the end of the paved road in Butakovka Gorge.
- Gorelnik Upper Waterfall: about 7.2 km and 650 m ascent from the forester's house on the Medeu–Shymbulak road.
- Kumbel Peak: about 28 km return and 1,987 m ascent for a long route from Ak-Bulak via Kok-Zhailau and Three Brothers.
- Big Almaty Lake has no route distance/ascent in the catalogue because sources describe different road access and trailheads. Other destinations omit route measurements when no sufficiently specific route figure is used.

Landmark elevations (for example, peak summit elevation, lake elevation, or waterfall height) appear only in destination descriptions. They are not stored as elevation gain. The legacy nullable `Trail.weather` summary remains empty; the detail view loads a separate Open-Meteo point forecast using the selected Trail's coordinates. See [weather sources and limitations](weather_sources.md).

## Live OpenStreetMap data

Mixed mode posts URL-encoded Overpass QL to `https://maps.vk.com/osm/tools/overpass/api/interpreter` (host `maps.vk.com`, configurable path `/osm/tools/overpass/api/interpreter`). Empty search returns the nine curated destinations locally and never calls Overpass. A query matching a curated destination, Russian/Kazakh name or alias searches a small bounding box centered on that destination and clamped to the Almaty/Ile-Alatau bounds `(42.95,76.80,43.25,77.25)`. Other search terms use the single bounded central Almaty box `(43.06,76.97,43.14,77.07)`; the app does not issue the former full-region query or parallel tile scans. This is intentional: full-region requests were observed to time out. Queries match named `route=hiking|foot` relations and named `highway=path|footway|track|steps` ways across `name`, `name:en`, `name:ru`, `name:kk`, and `alt_name`. Requests are debounced for 700 ms and capped at 50 output elements. Curated pins remain visible if remote search fails.

Overpass way geometry becomes one polyline segment. Relation member ways become separate segments in member order; a member with role `backward` is reversed, and disconnected members are never connected with a fabricated line. Route relations and individual named path segments are separate categories. A way segment does not imply a complete hiking itinerary. Missing route geometry does not remove a curated destination marker.

References for tagging and service behavior: [OSM Hiking](https://wiki.openstreetmap.org/wiki/Hiking), [route relations](https://wiki.openstreetmap.org/wiki/Relation:route), [Overpass by Example](https://wiki.openstreetmap.org/wiki/Overpass_API/Overpass_by_Example), and [Overpass QL output and bounding boxes](https://wiki.openstreetmap.org/wiki/Overpass_API/Overpass_QL).

The detail map requests only viewed tiles from `https://tile.openstreetmap.org/{z}/{x}/{y}.png`; it does not prefetch or send cache-bypass headers. Attribution is displayed on the map and the About screen links to the [OSM copyright and ODbL information](https://www.openstreetmap.org/copyright). Tile requests must comply with the [OSMF tile usage policy](https://operations.osmfoundation.org/policies/tiles/).
