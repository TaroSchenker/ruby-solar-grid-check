# frozen_string_literal: true

module SolarGridCheck
  module Reference
    SITE_URL = "https://solargridcheck.co.uk"
    CALCULATOR_URL = "https://solargridcheck.co.uk/"
    DEVELOPERS_URL = "https://solargridcheck.co.uk/developers"
    MCP_ENDPOINT = "https://solargridcheck.co.uk/api/mcp"
    MCP_SERVER_NAME = "uk.co.solargridcheck/uk-solar-estimator"
    MCP_SERVER_VERSION = "1.0.1"
    MCP_PROTOCOL_VERSIONS = ["2025-11-25", "2025-06-18", "2024-11-05"].freeze

    YIELD_SOURCE_LABEL = "SolarGridCheck conservative UK regional benchmark yields (approx. 6\u201310% below PVGIS 5.3 city values)"
    PRICES_CHECKED = "23 September 2026"

    DATA_AS_OF = {
      "importTariff" => "Ofgem price cap Oct-Dec 2026: 26.32p/kWh, 0% VAT (valid to 31 Dec 2026)",
      "smartTariff" => "Smart EV tariff 28p day / 8p night: June 2026",
      "segExport" => "SEG export 12p/kWh typical: March 2026",
      "batteryPricesChecked" => PRICES_CHECKED,
      "carbonFactor" => "DESNZ GHG conversion factors 2026 (published June 2026)",
      "regionalYields" => "SolarGridCheck regional benchmark yields, compared with PVGIS 5.3 on 11 December 2026"
    }.freeze

    ESTIMATE_DISCLAIMER = "Indicative estimate only, not a formal quote, live grid capacity check, or financial advice. " \
                          "Battery savings are indicative and do not model seasonal summer surplus curtailment " \
                          "(in summer a battery fills early and the rest is still exported)."

    LANDOWNER_DISCLAIMER = "Preliminary screen only, not a live grid capacity check, valuation, connection offer, " \
                           "or financial, tax, or legal advice. Published lease ranges (\u00A3850\u2013\u00A31,200 per acre per year " \
                           "for solar; \u00A310,000\u2013\u00A340,000 per acre per year indicative for co-located BESS capped at 2 acres) " \
                           "are illustrative published figures, not a developer quote."

    CO2_KG_PER_KWH = 0.131
    CO2_FACTOR_LABEL = "DESNZ 2026 UK grid electricity factor"

    DOMESTIC_IMPORT_RATE = 0.2632
    DOMESTIC_EXPORT_RATE = 0.12
    DOMESTIC_SELF_USE_SHARE = 0.35
    DOMESTIC_COST_PER_KWP_LOW = 1250
    DOMESTIC_COST_PER_KWP_HIGH = 1650

    COMMERCIAL_THRESHOLD_KWP = 15
    COMMERCIAL_IMPORT_RATE = 0.25
    COMMERCIAL_EXPORT_RATE = 0.05
    COMMERCIAL_SELF_USE_SHARE = 0.75
    COMMERCIAL_COST_PER_KWP_LOW = 850
    COMMERCIAL_COST_PER_KWP_HIGH = 1100

    ROOF_M2_PER_KWP = 8.0
    KWP_PER_SPACE = 2.5
    COMMERCIAL_SUN_HOURS = 950.0
    SOLAR_FRACTION_MAX = 0.5
    PPA_MIN_SPACES = 30.0
    PPA_MIN_ROOF_M2 = 500.0

    MIN_KWP = 0.5
    MAX_KWP = 1000.0
    DEFAULT_KWP = 4
    DEFAULT_ORIENTATION = "south"
    DEFAULT_PITCH = 35

    MIN_BATTERY_KWH = 1.0
    MAX_BATTERY_KWH = 100.0
    MAX_SIZING_BATTERY_KWH = 15.0

    AVG_SOLAR_GENERATION_PER_KW = 900.0
    ROUND_TRIP_EFFICIENCY = 0.9
    EFFECTIVE_CYCLES_PER_YEAR = 330
    TEN_YEAR_DEGRADATION_FACTOR = 0.9
    MAX_SENSIBLE_PAYBACK_YEARS = 15.0

    LANDOWNER_SOLAR_MIN_ACRES = 10.0
    LANDOWNER_SOLAR_RATE_LOW = 850
    LANDOWNER_SOLAR_RATE_HIGH = 1200
    LANDOWNER_BESS_MAX_ACRES = 2.0
    LANDOWNER_BESS_RATE_LOW = 10_000
    LANDOWNER_BESS_RATE_HIGH = 40_000
    LANDOWNER_VIABLE_MAX_MILES = 5.0

    VALID_ORIENTATIONS = %w[south southeast southwest east west].freeze

    ORIENTATION_FACTORS = {
      "south" => 1.0,
      "southeast" => 0.95,
      "southwest" => 0.95,
      "east" => 0.81,
      "west" => 0.81
    }.freeze

    PITCH_CURVE = [
      [0.0, 0.86],
      [10.0, 0.92],
      [20.0, 0.97],
      [30.0, 1.0],
      [35.0, 1.0],
      [40.0, 1.0],
      [45.0, 0.99],
      [50.0, 0.97],
      [60.0, 0.93],
      [75.0, 0.82],
      [90.0, 0.68]
    ].freeze

    UK_SOLAR_REGIONS = [
      {
        "slug" => "south-west",
        "name" => "South West",
        "baseYieldKwhPerKwp" => 985,
        "aliases" => ["south west", "southwest", "sw"].freeze
      }.freeze,
      {
        "slug" => "south-east",
        "name" => "South East",
        "baseYieldKwhPerKwp" => 965,
        "aliases" => ["south east", "southeast", "se"].freeze
      }.freeze,
      {
        "slug" => "london",
        "name" => "London",
        "baseYieldKwhPerKwp" => 950,
        "aliases" => ["greater london", "greater-london"].freeze
      }.freeze,
      {
        "slug" => "east-of-england",
        "name" => "East of England",
        "baseYieldKwhPerKwp" => 940,
        "aliases" => ["east of england", "eastern", "east anglia", "east-anglia"].freeze
      }.freeze,
      {
        "slug" => "wales",
        "name" => "Wales",
        "baseYieldKwhPerKwp" => 905,
        "aliases" => ["cymru"].freeze
      }.freeze,
      {
        "slug" => "west-midlands",
        "name" => "West Midlands",
        "baseYieldKwhPerKwp" => 900,
        "aliases" => ["west midlands"].freeze
      }.freeze,
      {
        "slug" => "east-midlands",
        "name" => "East Midlands",
        "baseYieldKwhPerKwp" => 900,
        "aliases" => ["east midlands"].freeze
      }.freeze,
      {
        "slug" => "yorkshire",
        "name" => "Yorkshire",
        "baseYieldKwhPerKwp" => 865,
        "aliases" => [
          "yorkshire and the humber",
          "yorkshire-and-the-humber",
          "yorkshire and humber",
          "yorkshire-and-humber"
        ].freeze
      }.freeze,
      {
        "slug" => "north-west",
        "name" => "North West",
        "baseYieldKwhPerKwp" => 850,
        "aliases" => ["north west", "northwest", "nw"].freeze
      }.freeze,
      {
        "slug" => "north-east",
        "name" => "North East",
        "baseYieldKwhPerKwp" => 845,
        "aliases" => ["north east", "northeast", "ne"].freeze
      }.freeze,
      {
        "slug" => "northern-ireland",
        "name" => "Northern Ireland",
        "baseYieldKwhPerKwp" => 830,
        "aliases" => ["northern ireland", "ni"].freeze
      }.freeze,
      {
        "slug" => "scotland",
        "name" => "Scotland",
        "baseYieldKwhPerKwp" => 790,
        "aliases" => [].freeze
      }.freeze
    ].freeze

    POSTCODE_AREA_TO_REGION = {
      "AB" => "Scotland", "DD" => "Scotland", "DG" => "Scotland", "EH" => "Scotland", "FK" => "Scotland",
      "G" => "Scotland", "HS" => "Scotland", "IV" => "Scotland", "KA" => "Scotland", "KW" => "Scotland",
      "KY" => "Scotland", "ML" => "Scotland", "PA" => "Scotland", "PH" => "Scotland", "TD" => "Scotland",
      "ZE" => "Scotland",
      "BT" => "Northern Ireland",
      "CF" => "Wales", "LD" => "Wales", "LL" => "Wales", "NP" => "Wales", "SA" => "Wales",
      "DH" => "North East", "DL" => "North East", "NE" => "North East", "SR" => "North East", "TS" => "North East",
      "BB" => "North West", "BL" => "North West", "CA" => "North West", "CH" => "North West", "CW" => "North West",
      "FY" => "North West", "L" => "North West", "LA" => "North West", "M" => "North West", "OL" => "North West",
      "PR" => "North West", "SK" => "North West", "WA" => "North West", "WN" => "North West",
      "BD" => "Yorkshire", "DN" => "Yorkshire", "HD" => "Yorkshire", "HG" => "Yorkshire", "HU" => "Yorkshire",
      "HX" => "Yorkshire", "LS" => "Yorkshire", "S" => "Yorkshire", "WF" => "Yorkshire", "YO" => "Yorkshire",
      "DE" => "East Midlands", "LE" => "East Midlands", "LN" => "East Midlands", "NG" => "East Midlands",
      "NN" => "East Midlands",
      "B" => "West Midlands", "CV" => "West Midlands", "DY" => "West Midlands", "HR" => "West Midlands",
      "ST" => "West Midlands", "SY" => "West Midlands", "TF" => "West Midlands", "WR" => "West Midlands",
      "WS" => "West Midlands", "WV" => "West Midlands",
      "AL" => "East of England", "CB" => "East of England", "CM" => "East of England", "CO" => "East of England",
      "HP" => "East of England", "IP" => "East of England", "LU" => "East of England", "NR" => "East of England",
      "PE" => "East of England", "SG" => "East of England", "SS" => "East of England", "WD" => "East of England",
      "BR" => "London", "CR" => "London", "E" => "London", "EC" => "London", "EN" => "London", "HA" => "London",
      "IG" => "London", "N" => "London", "NW" => "London", "RM" => "London", "SE" => "London", "SM" => "London",
      "SW" => "London", "TW" => "London", "UB" => "London", "W" => "London", "WC" => "London",
      "BN" => "South East", "CT" => "South East", "DA" => "South East", "GU" => "South East", "KT" => "South East",
      "ME" => "South East", "MK" => "South East", "OX" => "South East", "PO" => "South East", "RG" => "South East",
      "RH" => "South East", "SL" => "South East", "SO" => "South East", "TN" => "South East",
      "BA" => "South West", "BH" => "South West", "BS" => "South West", "DT" => "South West", "EX" => "South West",
      "GL" => "South West", "PL" => "South West", "SN" => "South West", "SP" => "South West", "TA" => "South West",
      "TQ" => "South West", "TR" => "South West"
    }.freeze

    TARIFFS = [
      {
        "key" => "smart_ev",
        "label" => "Smart EV tariff (e.g. Octopus Go)",
        "detail" => "~28p day \u00B7 8p night",
        "peak" => 0.28,
        "offPeak" => 0.08
      }.freeze,
      {
        "key" => "standard_variable",
        "label" => "Standard variable (Ofgem cap)",
        "detail" => "26.3p flat \u00B7 Oct\u2013Dec 2026",
        "peak" => 0.2632,
        "offPeak" => nil
      }.freeze,
      {
        "key" => "fixed",
        "label" => "Fixed deal",
        "detail" => "~24p flat",
        "peak" => 0.24,
        "offPeak" => nil
      }.freeze,
      {
        "key" => "no_direct_debit",
        "label" => "No direct debit",
        "detail" => "~27.6p flat",
        "peak" => 0.276,
        "offPeak" => nil
      }.freeze
    ].freeze

    TARIFF_KEY_MAP = TARIFFS.each_with_object({}) { |t, acc| acc[t["key"]] = t }.freeze

    # 6 currently installed UK home battery systems only (prices checked 23 September 2026)
    INSTALLED_BATTERIES = [
      {
        "name" => "Tesla Powerwall 3",
        "brand" => "Tesla",
        "usableKwh" => 13.5,
        "usableCapacity" => "13.5 kWh",
        "costRange" => { "low" => 7400, "high" => 11_000 }.freeze,
        "warranty" => "10 years (80% capacity retention)",
        "bestFor" => "Best overall \u2014 integrated inverter, large capacity, whole-home backup"
      }.freeze,
      {
        "name" => "Myenergi Libbi 5 kWh",
        "brand" => "Myenergi",
        "usableKwh" => 5.0,
        "usableCapacity" => "5 kWh",
        "costRange" => { "low" => 4250, "high" => 5550 }.freeze,
        "warranty" => "10 years (battery + inverter)",
        "bestFor" => "Best for Myenergi ecosystem (Zappi + Eddi users)"
      }.freeze,
      {
        "name" => "Sunsynk 5.12 kWh",
        "brand" => "Sunsynk",
        "usableKwh" => 5.12,
        "usableCapacity" => "5.12 kWh",
        "costRange" => { "low" => 3700, "high" => 4300 }.freeze,
        "warranty" => "5 years product, 10 years performance",
        "bestFor" => "Best installer favourite \u2014 flexible and competitively priced"
      }.freeze,
      {
        "name" => "Fox ESS EP12 11.52 kWh",
        "brand" => "Fox ESS",
        "usableKwh" => 10.37,
        "usableCapacity" => "10.37 kWh",
        "costRange" => { "low" => 4400, "high" => 5750 }.freeze,
        "warranty" => "10 years (70% capacity retention or 43.19 MWh throughput)",
        "bestFor" => "Best value per kWh: 10.4 kWh usable in one wall-mounted battery"
      }.freeze,
      {
        "name" => "Sigenergy SigenStor 9 kWh",
        "brand" => "Sigenergy",
        "usableKwh" => 8.76,
        "usableCapacity" => "8.76 kWh",
        "costRange" => { "low" => 5700, "high" => 7000 }.freeze,
        "warranty" => "10 years (60% capacity retention or 30.66 MWh throughput)",
        "bestFor" => "Best all-in-one: solar inverter, battery and optional DC EV charger in one stack"
      }.freeze,
      {
        "name" => "BYD Battery-Box HVS 5.1",
        "brand" => "BYD",
        "usableKwh" => 5.12,
        "usableCapacity" => "5.12 kWh",
        "costRange" => { "low" => 5000, "high" => 7500 }.freeze,
        "warranty" => "10 years",
        "bestFor" => "Best premium \u2014 commercial-grade chemistry, wide inverter choice"
      }.freeze
    ].freeze

    VOLTAGE_RANK = {
      "400kV" => 5,
      "275kV" => 4,
      "132kV" => 3,
      "66kV" => 2,
      "33kV" => 1,
      "11kV" => 0,
      "Unknown" => 0
    }.freeze
  end
end
