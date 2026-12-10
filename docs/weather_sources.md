# Open-Meteo weather sources

HikeMate requests point forecasts from Open-Meteo's `GET /v1/forecast` endpoint using each selected Trail's supplied latitude and longitude. It requests current conditions, hourly temperature/precipitation/weather code/wind/gust/snowfall, and three days of daily weather code, temperature range, precipitation probability, wind maximum, sunrise and sunset. Values are requested in Celsius, km/h and millimeters with `timezone=auto`.

The display uses the API response elevation when available. Forecasts describe the supplied point and do not guarantee conditions along an entire route or at every elevation. They are not avalanche or mountain-safety reports. Fake mode uses demo values and makes no weather request; mixed mode uses Open-Meteo.

## Sources and attribution

- [Open-Meteo API documentation](https://open-meteo.com/en/docs)
- [Open-Meteo terms](https://open-meteo.com/en/terms)
- [Creative Commons Attribution 4.0 International](https://creativecommons.org/licenses/by/4.0/)
- Provider: [Open-Meteo.com](https://open-meteo.com/)

Weather data is attributed to Open-Meteo under CC BY 4.0. HikeMate does not imply Open-Meteo endorsement.
