# Changelog

## 1.1.0

- Import rate comes from the Ofgem price cap period for the date (October to December 2026, January to March 2027) instead of one fixed rate. After 31 March 2027 domestic money fields are `nil` until a release adds the next period.
- Export rate is 13p/kWh, Ofgem's average SEG payment to solar up to 4 kW, instead of 12p taken from one supplier's tariff.
- Northern Ireland estimates no longer give savings or payback: the price cap and the SEG cover Great Britain only. Money fields are `nil` and `financialsUnavailable` gives the reason.
- Battery sizing takes `peak_rate_gbp_per_kwh` and `off_peak_rate_gbp_per_kwh`. The bundled smart EV, fixed and no-direct-debit rates are gone; without your own rates the price cap is used and `tariffNote` says when that differs from the tariff named. `bestFor` is no longer returned.
- Removed `DOMESTIC_IMPORT_RATE`, `DOMESTIC_EXPORT_RATE`, `TARIFFS`, `TARIFF_KEY_MAP` and `MCP_SERVER_VERSION`; added `OFGEM_CAP_PERIODS`, `SEG_AVERAGE_EXPORT_RATE`, `TARIFF_KEYS` and `Reference.import_cap_at`.
- Results carry `attribution` with the Open Government Licence credits.
- The command line prints results without money figures instead of failing, and takes `--peak-rate` and `--off-peak-rate`.

## 1.0.0 — 2026-12-15

- Initial release of `solar_grid_check` (Ruby 2.6+ through 4.0+, zero runtime dependencies).
- Implemented all 121 UK geographic postcode areas mapped to 12 UK regions, pitch curve, orientation blend, domestic (`<15 kWp`, Ofgem Oct–Dec 2026 cap `26.32p/kWh`) and commercial (`>=15 kWp`) profiles, and DESNZ 2026 carbon factor (`0.131 kgCO2e/kWh`).
- Implemented `estimate_uk_solar_yield`, `compare_uk_solar_regions`, `estimate_home_battery_sizing` (1–15 kWh single installed residential unit across 6 installed UK batteries), commercial solar screening, and landowner preliminary grid screening.
- Added zero-dependency `Net::HTTP` Streamable HTTP MCP v1.0.1 client (`SolarGridCheck::McpClient`) and `bin/solar-grid-check` CLI.
