# Changelog

## 1.0.0 — 2026-12-15

- Initial release of `solar_grid_check` (Ruby 2.6+ through 4.0+, zero runtime dependencies).
- Implemented all 121 UK geographic postcode areas mapped to 12 UK regions, pitch curve, orientation blend, domestic (`<15 kWp`, Ofgem Oct–Dec 2026 cap `26.32p/kWh`) and commercial (`>=15 kWp`) profiles, and DESNZ 2026 carbon factor (`0.131 kgCO2e/kWh`).
- Implemented `estimate_uk_solar_yield`, `compare_uk_solar_regions`, `estimate_home_battery_sizing` (1–15 kWh single installed residential unit across 6 installed UK batteries), commercial solar screening, and landowner preliminary grid screening.
- Added zero-dependency `Net::HTTP` Streamable HTTP MCP v1.0.1 client (`SolarGridCheck::McpClient`) and `bin/solar-grid-check` CLI.
