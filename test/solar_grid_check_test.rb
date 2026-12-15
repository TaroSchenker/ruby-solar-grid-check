# frozen_string_literal: true

require "json"
require "minitest/autorun"
require "open3"
$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "solar_grid_check"

class SolarGridCheckTest < Minitest::Test
  BIN_PATH = File.expand_path("../bin/solar-grid-check", __dir__)

  def test_121_postcode_areas_and_six_installed_batteries
    assert_equal 121, SolarGridCheck::Reference::POSTCODE_AREA_TO_REGION.size
    assert_equal 12, SolarGridCheck::Reference::UK_SOLAR_REGIONS.size
    assert_equal 0.131, SolarGridCheck::Reference::CO2_KG_PER_KWH
    assert_equal 0.2632, SolarGridCheck::Reference::DOMESTIC_IMPORT_RATE
    assert_equal 6, SolarGridCheck::Reference::INSTALLED_BATTERIES.size

    region_names = SolarGridCheck::Reference::UK_SOLAR_REGIONS.map { |r| r["name"] }.sort
    mapped_names = SolarGridCheck::Reference::POSTCODE_AREA_TO_REGION.values.uniq.sort
    assert_equal region_names, mapped_names
  end

  def test_postcode_and_region_resolution
    sw1a = SolarGridCheck.parse_uk_postcode("sw1a 1aa")
    assert_equal "SW1A", sw1a["outwardCode"]
    assert_equal "london", sw1a["region"]["slug"]

    eh1 = SolarGridCheck.parse_uk_postcode("EH1 1YZ")
    assert_equal "scotland", eh1["region"]["slug"]

    assert_equal "wales", SolarGridCheck.resolve_uk_region("Cymru")["slug"]
    assert_equal "yorkshire", SolarGridCheck.resolve_uk_region("Yorkshire and the Humber")["slug"]
    assert_nil SolarGridCheck.parse_uk_postcode("INVALID")
    assert_nil SolarGridCheck.resolve_uk_region("Atlantis")
  end

  def test_golden_sw1a_and_ex1_solar_yield
    sw1a = SolarGridCheck.estimate_uk_solar_yield(
      postcode_prefix: "SW1A",
      system_kwp: 4,
      roof_orientation: "south",
      roof_pitch_deg: 35,
      battery_kwh: 0
    )
    assert_equal "London", sw1a["region"]
    assert_equal 950, sw1a["specificYieldKwhPerKwp"]
    assert_equal 3800, sw1a["estimatedAnnualKwh"]
    assert_equal 350, sw1a["annualBillSavingsGbp"]
    assert_equal 296, sw1a["annualSegExportGbp"]
    assert_equal 646, sw1a["totalAnnualBenefitGbp"]
    assert_equal 498, sw1a["estimatedCo2SavedKg"]
    assert_equal({ "min" => 7.7, "max" => 10.2 }, sw1a["paybackRangeYears"])
    assert_nil sw1a["batteryAddon"]

    ex1 = SolarGridCheck.estimate_uk_solar_yield(
      postcode_prefix: "EX1",
      system_kwp: 6,
      roof_orientation: "southwest",
      roof_pitch_deg: 30,
      battery_kwh: 10.37
    )
    assert_equal "South West", ex1["region"]
    assert_equal 943, ex1["specificYieldKwhPerKwp"]
    assert_equal 5656, ex1["estimatedAnnualKwh"]
    assert_equal 1362, ex1["totalAnnualBenefitGbp"]
    assert_equal 741, ex1["estimatedCo2SavedKg"]
    assert_equal({ "min" => 8.7, "max" => 11.5 }, ex1["paybackRangeYears"])
    assert_equal "Fox ESS EP12 11.52 kWh", ex1["batteryAddon"]["referenceModel"]
  end

  def test_compare_regions_and_commercial_threshold
    regions = SolarGridCheck.compare_uk_solar_regions(system_kwp: 4)
    assert_equal 12, regions["regionCount"]
    assert_equal "South West", regions["regions"].first["region"]
    assert_equal "Scotland", regions["regions"].last["region"]

    comm = SolarGridCheck.estimate_uk_solar_yield(region: "london", system_kwp: 20)
    assert_equal "commercial", comm["assumptions"]["profile"]
    assert_equal 0.25, comm["assumptions"]["importRateGbpPerKwh"]
    assert_equal 0.75, comm["assumptions"]["selfConsumptionShare"]
  end

  def test_home_battery_sizing_and_bounds
    res = SolarGridCheck.estimate_home_battery_sizing
    assert_equal 10.37, res["inputs"]["batteryKwh"]
    assert_equal "Fox ESS EP12 11.52 kWh", res["selected"]["recommendedBattery"]["name"]
    assert_equal 495, res["selected"]["annualSavingsGbp"]
    assert_equal 41, res["selected"]["monthlySavingsGbp"]
    assert_equal 10.3, res["selected"]["paybackYears"]
    assert_equal(-620, res["selected"]["tenYearNetSavingsGbp"])
    assert_equal 94, res["selected"]["selfConsumptionPercent"]

    assert_raises(ArgumentError) { SolarGridCheck.estimate_home_battery_sizing(battery_kwh: 100) }
    assert_raises(ArgumentError) { SolarGridCheck.estimate_home_battery_sizing(battery_kwh: 0.5) }
    assert_raises(ArgumentError) { SolarGridCheck.estimate_uk_solar_yield(region: "london", battery_kwh: 101) }
  end

  def test_landowner_preliminary_screen_and_commercial
    assert_equal "RED", SolarGridCheck.effective_headroom("GREEN", available_mw: 10, tia_mw: 1)
    assert_equal "UNVIABLE", SolarGridCheck.assess_landowner_viability(distance_miles: 1, acres: 5, voltage: "33kV")["status"]
    assert_equal "CHALLENGING", SolarGridCheck.assess_landowner_viability(distance_miles: 6, acres: 25, voltage: "33kV")["status"]
    assert_equal "CHALLENGING", SolarGridCheck.assess_landowner_viability(distance_miles: 2, acres: 25, voltage: "11kV")["status"]

    screen = SolarGridCheck.screen_landowner_site(
      acres: 25,
      distance_miles: 1.8,
      voltage: "33kV",
      headroom_status: "AMBER"
    )
    assert_equal "VIABLE", screen["viability"]["status"]
    assert_equal 21_250, screen["revenue"]["solarYearlyLow"]
    assert_equal 30_000, screen["revenue"]["solarYearlyHigh"]
    assert_equal 2, screen["revenue"]["batteryAcres"]

    comm = SolarGridCheck.calculate_commercial_solar(asset_type: "roof", size: 1200, monthly_bill: 3500)
    assert_equal 150.0, comm["kwp"]
    assert comm["ppaEligible"]
  end

  def test_cli_offline_smoke
    out, err, status = Open3.capture3(RbConfig.ruby, BIN_PATH, "yield", "--postcode", "SW1A", "--kwp", "4", "--json")
    assert status.success?, "CLI failed: #{err}"
    parsed = JSON.parse(out)
    assert_equal 3800, parsed["estimatedAnnualKwh"]
    assert_equal 646, parsed["totalAnnualBenefitGbp"]

    out2, err2, status2 = Open3.capture3(RbConfig.ruby, BIN_PATH, "landowner", "--acres", "25", "--distance-miles", "1.8", "--json")
    assert status2.success?, "CLI landowner failed: #{err2}"
    parsed2 = JSON.parse(out2)
    assert_equal "VIABLE", parsed2["viability"]["status"]
  end

  def test_live_mcp_parity
    skip "Set RUN_LIVE_MCP_TESTS=1 to run live /api/mcp parity checks" unless ENV["RUN_LIVE_MCP_TESTS"] == "1"

    client = SolarGridCheck::McpClient.new(read_timeout: 20)
    meta = client.discover
    assert_equal SolarGridCheck::Reference::MCP_SERVER_NAME, meta["name"]
    assert_equal SolarGridCheck::Reference::MCP_SERVER_VERSION, meta["version"]

    init = client.initialize_session
    assert_equal SolarGridCheck::Reference::MCP_SERVER_VERSION, init["serverInfo"]["version"]

    tools = client.list_tools
    assert_equal %w[estimate_uk_solar_yield compare_uk_solar_regions estimate_home_battery_sizing], tools.map { |t| t["name"] }

    local_sw1a = SolarGridCheck.estimate_uk_solar_yield(
      postcode_prefix: "SW1A", system_kwp: 4, roof_orientation: "south", roof_pitch_deg: 35, battery_kwh: 0
    )
    remote_sw1a = client.estimate_uk_solar_yield(
      postcode_prefix: "SW1A", system_kwp: 4, roof_orientation: "south", roof_pitch_deg: 35, battery_kwh: 0
    )
    assert_equal local_sw1a, remote_sw1a

    local_ex1 = SolarGridCheck.estimate_uk_solar_yield(
      postcode_prefix: "EX1", system_kwp: 6, roof_orientation: "southwest", roof_pitch_deg: 30, battery_kwh: 10.37
    )
    remote_ex1 = client.estimate_uk_solar_yield(
      postcode_prefix: "EX1", system_kwp: 6, roof_orientation: "southwest", roof_pitch_deg: 30, battery_kwh: 10.37
    )
    assert_equal local_ex1, remote_ex1

    assert_equal SolarGridCheck.compare_uk_solar_regions, client.compare_uk_solar_regions
    assert_equal SolarGridCheck.estimate_home_battery_sizing, client.estimate_home_battery_sizing
    assert_raises(SolarGridCheck::McpError) { client.estimate_home_battery_sizing(battery_kwh: 100) }
  end
end
