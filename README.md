# solar_grid_check

Zero-dependency pure-Ruby library (Ruby `>= 2.6.0`) and CLI (`solar-grid-check`) maintained by [SolarGridCheck](https://solargridcheck.co.uk/) (operated by Known by One, LLC).

Provides offline-capable UK solar PV yield estimates across all 121 UK postcode areas and 12 UK regions, single-unit UK home battery sizing (`1`–`15 kWh`), commercial rooftop/car-park solar screening, landowner preliminary proximity and lease-range screening, and a `Net::HTTP` Streamable HTTP client for SolarGridCheck's stateless MCP v1.0.1 endpoint (`https://solargridcheck.co.uk/api/mcp`).

> **Scope & Disclaimer:** Indicative estimate and preliminary screen only — not a formal quote, live grid capacity check, valuation, connection offer, or financial/tax/legal advice. SolarGridCheck is an independent UK solar information and preliminary screening publication, not a solar developer, installer, land agent, or regulated adviser.

## Installation

```bash
gem install solar_grid_check
```

## Quickstart (Ruby)

```ruby
require "solar_grid_check"

# 1. Estimate 4 kWp south-facing solar yield in London (SW1A)
est = SolarGridCheck.estimate_uk_solar_yield(
  postcode_prefix: "SW1A",
  system_kwp: 4,
  roof_orientation: "south",
  roof_pitch_deg: 35
)
puts "#{est['region']}: #{est['estimatedAnnualKwh']} kWh/yr, £#{est['totalAnnualBenefitGbp']}/yr"
# London: 3800 kWh/yr, £646/yr

# 2. Estimate 6 kWp southwest-facing solar + 10.37 kWh battery in Exeter (EX1)
with_bat = SolarGridCheck.estimate_uk_solar_yield(
  postcode_prefix: "EX1",
  system_kwp: 6,
  roof_orientation: "southwest",
  roof_pitch_deg: 30,
  battery_kwh: 10.37
)
puts "Benefit: £#{with_bat['totalAnnualBenefitGbp']}/yr"
# Benefit: £1362/yr

# 3. Single-unit home battery sizing (1..15 kWh)
sizing = SolarGridCheck.estimate_home_battery_sizing(
  annual_bill_gbp: 1400,
  has_solar: true,
  solar_size_kwp: 4,
  tariff_type: "smart_ev"
)
puts "#{sizing['selected']['recommendedBattery']['name']} — £#{sizing['selected']['annualSavingsGbp']}/yr"
# Fox ESS EP12 11.52 kWh — £495/yr

# 4. Landowner preliminary proximity & published lease-range screen
land = SolarGridCheck.screen_landowner_site(
  acres: 25,
  distance_miles: 1.8,
  voltage: "33kV",
  headroom_status: "AMBER"
)
puts "#{land['viability']['status']}: £#{land['revenue']['solarYearlyLow']}–£#{land['revenue']['solarYearlyHigh']}/yr"

# 5. Live call to SolarGridCheck MCP v1.0.1
client = SolarGridCheck::McpClient.new
live = client.estimate_uk_solar_yield(postcode_prefix: "SW1A", system_kwp: 4)
raise "Mismatch" unless live["estimatedAnnualKwh"] == est["estimatedAnnualKwh"]
```

## Quickstart (CLI)

```bash
solar-grid-check yield --postcode SW1A --kwp 4 --orientation south --pitch 35 --json
solar-grid-check yield --postcode EX1 --kwp 6 --orientation southwest --pitch 30 --battery 10.37 --json
solar-grid-check regions --kwp 4 --json
solar-grid-check battery --annual-bill 1400 --solar-kwp 4 --tariff smart_ev --json
solar-grid-check landowner --acres 25 --distance-miles 1.8 --voltage 33kV --headroom AMBER --json
solar-grid-check commercial --asset-type roof --size 1200 --monthly-bill 3500 --json
solar-grid-check postcode "EH1 1YZ" --json
```

## Assumptions & Data Vintage

Every calculation result includes `dataAsOf` and `disclaimer` fields:

- **Regional yields:** SolarGridCheck conservative UK regional benchmark yields (approx. 6–10% below PVGIS 5.3 city values, compared 11 December 2026)
- **Import tariff:** Ofgem price cap Oct–Dec 2026: `26.32p/kWh`, 0% VAT (valid to 31 Dec 2026)
- **Carbon factor:** DESNZ GHG conversion factors 2026 (`0.131 kgCO2e/kWh`, published June 2026)
- **Installed home batteries:** 6 currently installed UK residential battery systems (prices checked 23 September 2026, 0% VAT to Mar 2027)
- **Landowner published solar lease range:** `£850–£1,200 per acre per year` (published ranges, not a quote)

## Documentation & Support

- Developer documentation: <https://solargridcheck.co.uk/developers>
- Website: <https://solargridcheck.co.uk/>
- Contact: `contact@solargridcheck.co.uk`
- Licence: MIT
