# frozen_string_literal: true

require "json"
require "minitest/autorun"
require "open3"
$LOAD_PATH.unshift(File.expand_path("../lib", __dir__))
require "solar_grid_check"

class SolarGridCheckTest < Minitest::Test
  DEC = Time.utc(2026, 12, 15)
  JAN = Time.utc(2027, 1, 15)
  APR = Time.utc(2027, 4, 1)
  BIN_PATH = File.expand_path("../bin/solar-grid-check", __dir__)

  def test_121_postcode_areas_and_six_installed_batteries
    assert_equal 121, SolarGridCheck::Reference::POSTCODE_AREA_TO_REGION.size
    assert_equal 12, SolarGridCheck::Reference::UK_SOLAR_REGIONS.size
    assert_equal 0.131, SolarGridCheck::Reference::CO2_KG_PER_KWH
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
      battery_kwh: 0,
      now: JAN
    )
    assert_equal "London", sw1a["region"]
    assert_equal 950, sw1a["specificYieldKwhPerKwp"]
    assert_equal 3800, sw1a["estimatedAnnualKwh"]
    assert_equal 435, sw1a["annualBillSavingsGbp"]
    assert_equal 321, sw1a["annualSegExportGbp"]
    assert_equal 756, sw1a["totalAnnualBenefitGbp"]
    assert_equal 498, sw1a["estimatedCo2SavedKg"]
    assert_equal({ "min" => 6.6, "max" => 8.7 }, sw1a["paybackRangeYears"])
    assert_nil sw1a["batteryAddon"]
    assert_equal 671, SolarGridCheck.estimate_uk_solar_yield(postcode_prefix: "SW1A", now: DEC)["totalAnnualBenefitGbp"]

    ex1 = SolarGridCheck.estimate_uk_solar_yield(
      postcode_prefix: "EX1",
      system_kwp: 6,
      roof_orientation: "southwest",
      roof_pitch_deg: 30,
      battery_kwh: 10.37,
      now: JAN
    )
    assert_equal "South West", ex1["region"]
    assert_equal 943, ex1["specificYieldKwhPerKwp"]
    assert_equal 5656, ex1["estimatedAnnualKwh"]
    assert_equal 1687, ex1["totalAnnualBenefitGbp"]
    assert_equal 741, ex1["estimatedCo2SavedKg"]
    assert_equal({ "min" => 7.1, "max" => 9.3 }, ex1["paybackRangeYears"])
    assert_equal "Fox ESS EP12 11.52 kWh", ex1["batteryAddon"]["referenceModel"]
  end

  def test_cap_period_boundaries
    label = ->(t) { (SolarGridCheck::Reference.import_cap_at(t) || {})["label"] }
    assert_equal "Oct-Dec 2026", label.call(Time.utc(2026, 12, 31, 23, 59, 59))
    assert_equal "Jan-Mar 2027", label.call(Time.utc(2027, 1, 1))
    assert_equal "Jan-Mar 2027", label.call(Time.utc(2027, 3, 31, 22, 59, 59))
    assert_nil label.call(Time.utc(2027, 3, 31, 23))
  end

  def test_no_money_for_northern_ireland_or_without_a_cap_period
    bt = SolarGridCheck.estimate_uk_solar_yield(postcode_prefix: "BT1", battery_kwh: 5, now: JAN)
    big = SolarGridCheck.estimate_uk_solar_yield(region: "northern-ireland", system_kwp: 50, now: JAN)
    late = SolarGridCheck.estimate_uk_solar_yield(postcode_prefix: "SW1A", now: APR)
    [bt, big, late].each do |r|
      %w[estimatedAnnualSavingsGbp annualBillSavingsGbp annualSegExportGbp totalAnnualBenefitGbp paybackRangeYears].each do |key|
        assert_nil r[key], key
      end
      assert_nil r["assumptions"]["importRateGbpPerKwh"]
      refute r["attribution"].key?("tariffSources")
      assert r["estimatedAnnualKwh"].positive?
    end
    assert_equal "financials_unavailable_for_region", bt["financialsUnavailable"]["code"]
    assert_equal "financials_unavailable_for_region", big["financialsUnavailable"]["code"]
    assert_equal "tariff_period_unavailable", late["financialsUnavailable"]["code"]

    rows = SolarGridCheck.compare_uk_solar_regions(now: JAN)["regions"]
    assert_equal ["northern-ireland"], rows.select { |r| r["totalAnnualBenefitGbp"].nil? }.map { |r| r["regionSlug"] }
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
    res = SolarGridCheck.estimate_home_battery_sizing(peak_rate_gbp_per_kwh: 0.3, off_peak_rate_gbp_per_kwh: 0.08)
    assert_equal 10.37, res["inputs"]["batteryKwh"]
    assert_equal "Fox ESS EP12 11.52 kWh", res["selected"]["recommendedBattery"]["name"]
    assert_equal 533, res["selected"]["annualSavingsGbp"]
    assert_equal 44, res["selected"]["monthlySavingsGbp"]
    assert_equal 9.5, res["selected"]["paybackYears"]
    assert_equal(-278, res["selected"]["tenYearNetSavingsGbp"])
    assert_equal 94, res["selected"]["selfConsumptionPercent"]

    assert_equal "caller", res["inputs"]["rateSource"]
    assert_nil res["tariffNote"]
    refute res["selected"]["recommendedBattery"].key?("bestFor")

    cap = SolarGridCheck.estimate_home_battery_sizing(now: JAN)
    assert_equal 0.3269, cap["inputs"]["peakRateGbpPerKwh"]
    assert_match(/No off-peak rate/, cap["tariffNote"])
    credit = SolarGridCheck.estimate_home_battery_sizing(tariff_type: "no_direct_debit", now: JAN)
    assert_equal 0.3452, credit["inputs"]["peakRateGbpPerKwh"]
    err = assert_raises(ArgumentError) { SolarGridCheck.estimate_home_battery_sizing(now: APR) }
    assert_match(/Give peakRateGbpPerKwh/, err.message)
    assert_raises(ArgumentError) { SolarGridCheck.estimate_home_battery_sizing(off_peak_rate_gbp_per_kwh: 0.1) }
    assert_raises(ArgumentError) { SolarGridCheck.estimate_home_battery_sizing(peak_rate_gbp_per_kwh: 0.1, off_peak_rate_gbp_per_kwh: 0.1) }
    assert_raises(ArgumentError) { SolarGridCheck.estimate_home_battery_sizing(tariff_type: "octopus") }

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

    ni, err_ni, status_ni = Open3.capture3(RbConfig.ruby, BIN_PATH, "yield", "--postcode", "BT1")
    assert status_ni.success?, "CLI failed: #{err_ni}"
    assert_match(/not available for Northern Ireland/, ni)
    table, err_t, status_t = Open3.capture3(RbConfig.ruby, BIN_PATH, "regions")
    assert status_t.success?, "CLI failed: #{err_t}"
    assert_match(/Northern Ireland.*not available/, table)

    out2, err2, status2 = Open3.capture3(RbConfig.ruby, BIN_PATH, "landowner", "--acres", "25", "--distance-miles", "1.8", "--json")
    assert status2.success?, "CLI landowner failed: #{err2}"
    parsed2 = JSON.parse(out2)
    assert_equal "VIABLE", parsed2["viability"]["status"]
  end

  # The site updates its battery prices separately from this gem.
  def without_price_date(result)
    result["dataAsOf"].delete("batteryPricesChecked")
    result
  end

  def test_live_mcp_parity
    skip "Set RUN_LIVE_MCP_TESTS=1 to run live /api/mcp parity checks" unless ENV["RUN_LIVE_MCP_TESTS"] == "1"

    client = SolarGridCheck::McpClient.new(read_timeout: 20)
    meta = client.discover
    assert_equal SolarGridCheck::Reference::MCP_SERVER_NAME, meta["name"]

    init = client.initialize_session
    assert_equal meta["version"], init["serverInfo"]["version"]

    tools = client.list_tools
    assert_equal %w[estimate_uk_solar_yield compare_uk_solar_regions estimate_home_battery_sizing], tools.map { |t| t["name"] }

    sw1a = { postcode_prefix: "SW1A", system_kwp: 4, roof_orientation: "south", roof_pitch_deg: 35, battery_kwh: 0 }
    bt1 = { postcode_prefix: "BT1", system_kwp: 4 }
    [sw1a, bt1].each do |args|
      assert_equal without_price_date(SolarGridCheck.estimate_uk_solar_yield(**args)), without_price_date(client.estimate_uk_solar_yield(**args))
    end
    assert_equal without_price_date(SolarGridCheck.compare_uk_solar_regions), without_price_date(client.compare_uk_solar_regions)

    # Battery prices are updated on the site separately, so compare the inputs and savings only.
    rates = { peak_rate_gbp_per_kwh: 0.3, off_peak_rate_gbp_per_kwh: 0.08 }
    [rates, {}].each do |args|
      local = SolarGridCheck.estimate_home_battery_sizing(**args)
      remote = client.estimate_home_battery_sizing(**args)
      assert_equal local["inputs"], remote["inputs"]
      local["tariffNote"].nil? ? assert_nil(remote["tariffNote"]) : assert_equal(local["tariffNote"], remote["tariffNote"])
      assert_equal local["selected"]["annualSavingsGbp"], remote["selected"]["annualSavingsGbp"]
    end
    assert_raises(SolarGridCheck::McpError) { client.estimate_home_battery_sizing(battery_kwh: 100) }
  end
end
