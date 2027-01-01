# frozen_string_literal: true

require_relative "reference"

module SolarGridCheck
  module Estimator
    include Reference

    FULL_UK_POSTCODE_RE = /\A([A-Z]{1,2}\d[A-Z\d]?)\s*(\d[A-Z]{2})\z/.freeze
    OUTWARD_UK_POSTCODE_RE = /\A([A-Z]{1,2}\d[A-Z\d]?)\z/.freeze
    AREA_RE = /\A[A-Z]{1,2}/.freeze

    REGION_BY_NAME = UK_SOLAR_REGIONS.each_with_object({}) do |reg, acc|
      acc[reg["name"].downcase] = reg
    end.freeze

    REGION_BY_LOOKUP = UK_SOLAR_REGIONS.each_with_object({}) do |reg, acc|
      acc[reg["slug"]] = reg
      acc[reg["name"].downcase] = reg
      acc[reg["slug"].tr("-", "_")] = reg
      reg["aliases"].each { |alias_name| acc[alias_name.downcase] = reg }
    end.freeze

    module_function

    def js_round(value)
      (value.to_f + 0.5).floor
    end

    def js_round_decimals(value, decimals)
      scale = 10.0**decimals
      js_round(value.to_f * scale) / scale
    end

    def clean_num(value)
      f = value.to_f
      f == f.to_i ? f.to_i : f
    end

    def payback_range(cost_low, cost_high, annual_benefit)
      return { "min" => 0, "max" => 0 } unless annual_benefit > 0

      {
        "min" => clean_num(js_round_decimals(cost_low.to_f / annual_benefit, 1)),
        "max" => clean_num(js_round_decimals(cost_high.to_f / annual_benefit, 1))
      }
    end

    def check_number(value, name, min_val, max_val)
      unless value.is_a?(Numeric) && value.to_f.finite?
        raise ArgumentError, "#{name} must be a number between #{min_val} and #{max_val}."
      end

      f = value.to_f
      if f < min_val || f > max_val
        raise ArgumentError, "#{name} must be a number between #{min_val} and #{max_val}."
      end

      f
    end

    def parse_uk_postcode(raw)
      return nil unless raw.is_a?(String)

      cleaned = raw.strip.upcase.gsub(/\s+/, " ")
      return nil if cleaned.empty?

      match = FULL_UK_POSTCODE_RE.match(cleaned) || OUTWARD_UK_POSTCODE_RE.match(cleaned)
      return nil unless match

      outward_code = match[1]
      area_match = AREA_RE.match(outward_code)
      return nil unless area_match

      region_name = POSTCODE_AREA_TO_REGION[area_match[0]]
      return nil unless region_name

      region = REGION_BY_NAME[region_name.downcase]
      return nil unless region

      { "outwardCode" => outward_code, "region" => region.dup }
    end

    def resolve_uk_region(raw)
      return nil unless raw.is_a?(String)

      key = raw.strip.downcase.gsub(/\s+/, " ")
      return nil if key.empty?

      found = REGION_BY_LOOKUP[key] || REGION_BY_LOOKUP[key.tr("_", "-")]
      found ? found.dup : nil
    end

    def get_pitch_factor(pitch_deg)
      clamped = [[pitch_deg.to_f, 0.0].max, 90.0].min
      (0...(PITCH_CURVE.length - 1)).each do |i|
        p0, f0 = PITCH_CURVE[i]
        p1, f1 = PITCH_CURVE[i + 1]
        next unless clamped >= p0 && clamped <= p1

        t = (clamped - p0) / (p1 - p0)
        return js_round_decimals(f0 + t * (f1 - f0), 3)
      end
      1.0
    end

    def get_effective_orientation_factor(orientation, pitch_deg)
      unless ORIENTATION_FACTORS.key?(orientation)
        raise ArgumentError, "roofOrientation must be one of: #{VALID_ORIENTATIONS.join(', ')}."
      end

      base_factor = ORIENTATION_FACTORS[orientation]
      return base_factor if pitch_deg.to_f >= 35.0

      blend = [0.0, pitch_deg.to_f].max / 35.0
      js_round_decimals(1.0 - (1.0 - base_factor) * blend, 3)
    end

    def find_nearest_installed_battery(battery_kwh)
      target = battery_kwh.to_f
      best_pair = INSTALLED_BATTERIES.each_with_index.min_by do |bat, idx|
        [(bat["usableKwh"] - target).abs, idx]
      end
      best_pair[0].dup
    end

    def estimate_battery_cost_range(battery_kwh, reference)
      ref_kwh = reference["usableKwh"].to_f
      low = reference["costRange"]["low"].to_i
      high = reference["costRange"]["high"].to_i
      if battery_kwh.to_f <= 15.0 || !ref_kwh.finite? || ref_kwh <= 0.0
        return { "low" => low, "high" => high }
      end

      scale = battery_kwh.to_f / ref_kwh
      { "low" => js_round(low * scale), "high" => js_round(high * scale) }
    end

    def calculate_uk_solar_estimate(postcode: nil, region: nil, kwp: DEFAULT_KWP, orientation: DEFAULT_ORIENTATION, pitch: DEFAULT_PITCH, now: nil)
      raw_postcode = postcode.is_a?(String) ? postcode.strip : ""
      raw_region = region.is_a?(String) ? region.strip : ""

      resolved_region = nil
      outward_code = nil

      if !raw_postcode.empty?
        parsed = parse_uk_postcode(raw_postcode)
        unless parsed
          raise ArgumentError, "postcodePrefix must be a valid UK postcode or outward code (e.g. SW1A, EX1, EH1 1YZ)."
        end

        resolved_region = parsed["region"]
        outward_code = parsed["outwardCode"]
      elsif !raw_region.empty?
        resolved_region = resolve_uk_region(raw_region)
        unless resolved_region
          slugs = UK_SOLAR_REGIONS.map { |r| r["slug"] }.join(", ")
          raise ArgumentError, "region must be a UK region slug or name: #{slugs}."
        end
      else
        raise ArgumentError, "Provide either region or postcodePrefix."
      end

      kwp_val = check_number(kwp, "systemKwp", MIN_KWP, MAX_KWP)
      kwp_rounded = js_round_decimals(kwp_val, 2)

      unless orientation.is_a?(String) && VALID_ORIENTATIONS.include?(orientation.strip.downcase)
        raise ArgumentError, "roofOrientation must be one of: #{VALID_ORIENTATIONS.join(', ')}."
      end
      orient_clean = orientation.strip.downcase

      pitch_val = check_number(pitch, "roofPitchDeg", 0.0, 90.0)
      pitch_rounded = js_round_decimals(pitch_val, 1)

      orientation_factor = get_effective_orientation_factor(orient_clean, pitch_rounded)
      pitch_factor = get_pitch_factor(pitch_rounded)
      base_yield = resolved_region["baseYieldKwhPerKwp"].to_i

      specific_yield = js_round(base_yield * orientation_factor * pitch_factor)
      estimated_annual_kwh = js_round(kwp_rounded * base_yield * orientation_factor * pitch_factor)

      is_commercial = kwp_rounded >= COMMERCIAL_THRESHOLD_KWP
      profile = is_commercial ? "commercial" : "domestic"
      self_use_share = is_commercial ? COMMERCIAL_SELF_USE_SHARE : DOMESTIC_SELF_USE_SHARE
      cost_low_rate = is_commercial ? COMMERCIAL_COST_PER_KWP_LOW : DOMESTIC_COST_PER_KWP_LOW
      cost_high_rate = is_commercial ? COMMERCIAL_COST_PER_KWP_HIGH : DOMESTIC_COST_PER_KWP_HIGH

      estimated_co2_kg = js_round(estimated_annual_kwh * CO2_KG_PER_KWH)

      cost_low = js_round(kwp_rounded * cost_low_rate)
      cost_high = js_round(kwp_rounded * cost_high_rate)

      cap = is_commercial ? nil : Reference.import_cap_at(now)
      unavailable = if resolved_region["slug"] == "northern-ireland"
                      NI_FINANCIALS_UNAVAILABLE
                    elsif !is_commercial && cap.nil?
                      TARIFF_PERIOD_UNAVAILABLE
                    end
      cap = nil if unavailable

      import_rate = export_rate = estimated_annual_savings = payback = nil
      unless unavailable
        import_rate = cap ? cap["gbpPerKwh"] : COMMERCIAL_IMPORT_RATE
        export_rate = cap ? SEG_AVERAGE_EXPORT_RATE : COMMERCIAL_EXPORT_RATE
        self_consumed_kwh = estimated_annual_kwh * self_use_share
        exported_kwh = estimated_annual_kwh - self_consumed_kwh
        estimated_annual_savings = js_round(self_consumed_kwh * import_rate + exported_kwh * export_rate)
        payback = payback_range(cost_low, cost_high, estimated_annual_savings)
      end

      methodology = if unavailable
                      "#{YIELD_SOURCE_LABEL}; #{CO2_FACTOR_LABEL} (#{CO2_KG_PER_KWH} kgCO2e/kWh)."
                    elsif is_commercial
                      "#{YIELD_SOURCE_LABEL}; commercial assumptions: 75% daytime self-consumption at " \
                        "25p/kWh retail, 25% export at 5p/kWh SEG, \u00A3850-\u00A31,100/kWp ex-VAT installed; " \
                        "#{CO2_FACTOR_LABEL} (#{CO2_KG_PER_KWH} kgCO2e/kWh)."
                    else
                      "#{YIELD_SOURCE_LABEL}; domestic assumptions: 35% self-consumption without battery at " \
                        "#{format('%.2f', cap['gbpPerKwh'] * 100)}p/kWh (Ofgem price cap #{cap['label']}, " \
                        "Great Britain Direct Debit average, 0% VAT), 65% export at 13p/kWh (average SEG payment to " \
                        "solar up to 4 kW, Apr 2025-Mar 2026, calculated from Ofgem data and rounded down), " \
                        "\u00A31,250-\u00A31,650/kWp installed; #{CO2_FACTOR_LABEL} (#{CO2_KG_PER_KWH} kgCO2e/kWh)."
                    end

      result = {
        "region" => resolved_region["name"],
        "regionSlug" => resolved_region["slug"],
        "outwardCode" => outward_code,
        "kwp" => clean_num(kwp_rounded),
        "orientation" => orient_clean,
        "pitch" => clean_num(pitch_rounded),
        "specificYieldKwhPerKwp" => specific_yield,
        "estimatedAnnualKwh" => estimated_annual_kwh,
        "estimatedAnnualSavingsGbp" => estimated_annual_savings,
        "estimatedCo2SavedKg" => estimated_co2_kg,
        "paybackRangeYears" => payback,
        "assumptions" => {
          "profile" => profile,
          "baseRegionalYieldKwhPerKwp" => base_yield,
          "orientationFactor" => clean_num(orientation_factor),
          "pitchFactor" => clean_num(pitch_factor),
          "selfConsumptionShare" => self_use_share,
          "importRateGbpPerKwh" => import_rate,
          "exportRateGbpPerKwh" => export_rate,
          "co2FactorKgPerKwh" => CO2_KG_PER_KWH,
          "installedCostRangeGbp" => { "low" => cost_low, "high" => cost_high },
          "methodology" => methodology
        },
        "calculatorUrl" => CALCULATOR_URL,
        "dataAsOf" => Reference.data_as_of(cap, seg: !cap.nil?),
        "disclaimer" => ESTIMATE_DISCLAIMER,
        "attribution" => Reference.source_attribution(cap: !cap.nil?, seg: !cap.nil?)
      }
      result["financialsUnavailable"] = unavailable.dup if unavailable
      result
    end

    def estimate_uk_solar_yield(
      region: nil,
      postcode_prefix: nil,
      system_kwp: DEFAULT_KWP,
      roof_orientation: DEFAULT_ORIENTATION,
      roof_pitch_deg: DEFAULT_PITCH,
      battery_kwh: 0,
      now: nil
    )
      unless battery_kwh.is_a?(Numeric) && battery_kwh.to_f.finite?
        raise ArgumentError, "batteryKwh must be 0 (solar only) or a number between #{MIN_BATTERY_KWH.to_i} and #{MAX_BATTERY_KWH.to_i}."
      end

      bat_f = battery_kwh.to_f
      if bat_f < 0.0 || bat_f > MAX_BATTERY_KWH || (bat_f > 0.0 && bat_f < MIN_BATTERY_KWH)
        raise ArgumentError, "batteryKwh must be 0 (solar only) or a number between #{MIN_BATTERY_KWH.to_i} and #{MAX_BATTERY_KWH.to_i}."
      end
      bat_rounded = js_round_decimals(bat_f, 2)

      base = calculate_uk_solar_estimate(
        postcode: postcode_prefix,
        region: region,
        kwp: system_kwp,
        orientation: roof_orientation,
        pitch: roof_pitch_deg,
        now: now
      )

      estimated_annual_kwh = base["estimatedAnnualKwh"]
      assumptions = base["assumptions"]
      self_use_share = assumptions["selfConsumptionShare"]
      import_rate = assumptions["importRateGbpPerKwh"]
      export_rate = assumptions["exportRateGbpPerKwh"]
      solar_cost = assumptions["installedCostRangeGbp"]

      base_self_use_kwh = estimated_annual_kwh * self_use_share
      base_exportable_kwh = estimated_annual_kwh - base_self_use_kwh

      solar_charged_kwh = [bat_rounded * EFFECTIVE_CYCLES_PER_YEAR, base_exportable_kwh].min
      solar_delivered_kwh = solar_charged_kwh * ROUND_TRIP_EFFICIENCY
      exported_kwh = [0.0, base_exportable_kwh - solar_charged_kwh].max
      self_consumed_kwh = base_self_use_kwh + solar_delivered_kwh

      combined_cost = solar_cost.dup
      battery_addon = nil
      if bat_rounded > 0.0
        ref_battery = find_nearest_installed_battery(bat_rounded)
        bat_cost = estimate_battery_cost_range(bat_rounded, ref_battery)
        combined_cost = {
          "low" => solar_cost["low"] + bat_cost["low"],
          "high" => solar_cost["high"] + bat_cost["high"]
        }
        battery_addon = {
          "batteryKwh" => clean_num(bat_rounded),
          "referenceModel" => ref_battery["name"],
          "referenceBrand" => ref_battery["brand"],
          "referenceUsableCapacity" => ref_battery["usableCapacity"],
          "batteryCostRangeGbp" => bat_cost,
          "solarStoredKwh" => js_round(solar_charged_kwh),
          "solarDeliveredFromBatteryKwh" => js_round(solar_delivered_kwh),
          "roundTripEfficiency" => ROUND_TRIP_EFFICIENCY,
          "effectiveCyclesPerYear" => EFFECTIVE_CYCLES_PER_YEAR
        }
      end

      bill_savings = seg_export = total_benefit = payback = nil
      unless base.key?("financialsUnavailable")
        bill_savings = js_round(self_consumed_kwh * import_rate)
        seg_export = js_round(exported_kwh * export_rate)
        total_benefit = js_round(self_consumed_kwh * import_rate + exported_kwh * export_rate)
        payback = payback_range(combined_cost["low"], combined_cost["high"], total_benefit)
      end

      base.merge(
        "estimatedAnnualSavingsGbp" => total_benefit,
        "paybackRangeYears" => payback,
        "batteryKwh" => clean_num(bat_rounded),
        "selfConsumptionPercent" => if estimated_annual_kwh > 0
                                      [100, js_round((self_consumed_kwh / estimated_annual_kwh) * 100.0)].min
                                    else
                                      0
                                    end,
        "selfConsumedKwh" => js_round(self_consumed_kwh),
        "exportedKwh" => js_round(exported_kwh),
        "annualBillSavingsGbp" => bill_savings,
        "annualSegExportGbp" => seg_export,
        "totalAnnualBenefitGbp" => total_benefit,
        "combinedCostRangeGbp" => combined_cost,
        "batteryAddon" => battery_addon
      )
    end

    def compare_uk_solar_regions(system_kwp: DEFAULT_KWP, roof_orientation: DEFAULT_ORIENTATION, roof_pitch_deg: DEFAULT_PITCH, now: nil)
      kwp_val = check_number(system_kwp, "systemKwp", MIN_KWP, MAX_KWP)
      unless roof_orientation.is_a?(String) && VALID_ORIENTATIONS.include?(roof_orientation.strip.downcase)
        raise ArgumentError, "roofOrientation must be one of: #{VALID_ORIENTATIONS.join(', ')}."
      end
      orient_clean = roof_orientation.strip.downcase
      pitch_val = check_number(roof_pitch_deg, "roofPitchDeg", 0.0, 90.0)

      areas_by_region = Hash.new { |h, k| h[k] = [] }
      POSTCODE_AREA_TO_REGION.each { |area, reg_name| areas_by_region[reg_name] << area }
      areas_by_region.each_value(&:sort!)

      rows = UK_SOLAR_REGIONS.map do |reg|
        est = estimate_uk_solar_yield(
          region: reg["slug"],
          system_kwp: kwp_val,
          roof_orientation: orient_clean,
          roof_pitch_deg: pitch_val,
          battery_kwh: 0,
          now: now
        )
        row = {
          "region" => reg["name"],
          "regionSlug" => reg["slug"],
          "postcodeAreas" => areas_by_region[reg["name"]],
          "baseYieldKwhPerKwp" => reg["baseYieldKwhPerKwp"],
          "specificYieldKwhPerKwp" => est["specificYieldKwhPerKwp"],
          "systemKwp" => est["kwp"],
          "orientation" => est["orientation"],
          "pitchDeg" => est["pitch"],
          "estimatedAnnualKwh" => est["estimatedAnnualKwh"],
          "annualBillSavingsGbp" => est["annualBillSavingsGbp"],
          "annualSegExportGbp" => est["annualSegExportGbp"],
          "totalAnnualBenefitGbp" => est["totalAnnualBenefitGbp"],
          "estimatedCo2SavedKg" => est["estimatedCo2SavedKg"],
          "paybackRangeYears" => est["paybackRangeYears"]
        }
        row["financialsUnavailable"] = est["financialsUnavailable"] if est.key?("financialsUnavailable")
        row
      end
      # systemKwp is rounded to 2 decimals in the rows, which is what decides the profile.
      cap = rows.first["systemKwp"] < COMMERCIAL_THRESHOLD_KWP ? Reference.import_cap_at(now) : nil

      {
        "systemKwp" => clean_num(kwp_val),
        "roofOrientation" => orient_clean,
        "roofPitchDeg" => clean_num(pitch_val),
        "yieldSource" => YIELD_SOURCE_LABEL,
        "regionCount" => rows.length,
        "regions" => rows,
        "source" => DEVELOPERS_URL,
        "dataAsOf" => Reference.data_as_of(cap, seg: !cap.nil?),
        "disclaimer" => ESTIMATE_DISCLAIMER,
        "attribution" => Reference.source_attribution(cap: !cap.nil?, seg: !cap.nil?)
      }
    end

    def calculate_battery_savings(annual_bill:, has_solar:, solar_size_kw:, tariff:, battery_kwh:)
      peak = tariff["peak"].to_f
      off_peak = tariff["offPeak"]
      charge_capacity_annual = battery_kwh.to_f * EFFECTIVE_CYCLES_PER_YEAR

      solar_capture_value = 0.0
      delivered_solar = 0.0
      solar_charged = 0.0
      annual_generation = 0.0

      if has_solar && solar_size_kw.to_f > 0.0
        annual_generation = solar_size_kw.to_f * AVG_SOLAR_GENERATION_PER_KW
        base_self_use = annual_generation * DOMESTIC_SELF_USE_SHARE
        exportable = annual_generation - base_self_use
        solar_charged = [charge_capacity_annual, exportable].min
        delivered_solar = solar_charged * ROUND_TRIP_EFFICIENCY
        solar_capture_value = [0.0, delivered_solar * peak - solar_charged * SEG_AVERAGE_EXPORT_RATE].max
      end

      spare_capacity = [0.0, charge_capacity_annual - solar_charged].max
      arbitrage_value = if !off_peak.nil?
                          [0.0, spare_capacity * ROUND_TRIP_EFFICIENCY * peak - spare_capacity * off_peak.to_f].max
                        else
                          0.0
                        end

      raw_savings = solar_capture_value + arbitrage_value
      bill_cap = annual_bill.to_f > 0.0 ? annual_bill.to_f : Float::INFINITY
      capped_by_bill = raw_savings > bill_cap
      annual_savings = [0, js_round([raw_savings, bill_cap].min)].max

      recommended = find_nearest_installed_battery(battery_kwh)
      avg_cost = (recommended["costRange"]["low"] + recommended["costRange"]["high"]) / 2.0

      raw_payback = annual_savings > 0 ? avg_cost / annual_savings : Float::INFINITY
      payback_years = raw_payback <= MAX_SENSIBLE_PAYBACK_YEARS ? clean_num(js_round_decimals(raw_payback, 1)) : nil
      ten_year_savings = js_round(annual_savings * 10 * TEN_YEAR_DEGRADATION_FACTOR - avg_cost)

      self_consumption = if has_solar && annual_generation > 0.0
                           [100, js_round(((annual_generation * DOMESTIC_SELF_USE_SHARE + delivered_solar) / annual_generation) * 100.0)].min
                         else
                           0
                         end

      {
        "annualSavings" => annual_savings,
        "monthlySavings" => js_round(annual_savings / 12.0),
        "paybackYears" => payback_years,
        "tenYearSavings" => ten_year_savings,
        "selfConsumption" => self_consumption,
        "recommendedBattery" => recommended,
        "cappedByBill" => capped_by_bill,
        "arbitrageBlocked" => off_peak.nil? && !has_solar
      }
    end

    # The caller's own rates when given, otherwise the Ofgem cap average for the date.
    def sizing_tariff(tariff_type, peak_rate, off_peak_rate, now)
      if peak_rate
        return {
          "label" => "Rates supplied by the caller", "peak" => peak_rate, "offPeak" => off_peak_rate,
          "rateSource" => "caller", "note" => nil, "cap" => nil
        }
      end

      cap = Reference.import_cap_at(now)
      if cap.nil?
        raise ArgumentError, "#{TARIFF_PERIOD_UNAVAILABLE['message']} Give peakRateGbpPerKwh to use your own rate."
      end

      if tariff_type == "no_direct_debit"
        return {
          "label" => "Standard variable, paid by standard credit (Ofgem cap)",
          "peak" => cap["standardCreditGbpPerKwh"], "offPeak" => nil,
          "rateSource" => "ofgem_standard_credit", "note" => nil, "cap" => cap
        }
      end

      note = case tariff_type
             when "standard_variable" then nil
             when "fixed" then FIXED_NOTE
             else NO_OFF_PEAK_NOTE
             end
      {
        "label" => "Standard variable (Ofgem cap)", "peak" => cap["gbpPerKwh"], "offPeak" => nil,
        "rateSource" => "ofgem_direct_debit", "note" => note, "cap" => cap
      }
    end

    def estimate_home_battery_sizing(
      annual_bill_gbp: 1400,
      has_solar: true,
      solar_size_kwp: DEFAULT_KWP,
      battery_kwh: nil,
      tariff_type: nil,
      peak_rate_gbp_per_kwh: nil,
      off_peak_rate_gbp_per_kwh: nil,
      now: nil
    )
      bill_val = check_number(annual_bill_gbp, "annualBillGbp", 100.0, 25_000.0)
      raise ArgumentError, "hasSolar must be a boolean." unless has_solar == true || has_solar == false

      solar_val = check_number(solar_size_kwp, "solarSizeKwp", 0.0, 50.0)
      unless tariff_type.nil? || TARIFF_KEYS.include?(tariff_type)
        raise ArgumentError, "tariffType must be one of: #{TARIFF_KEYS.join(', ')}."
      end
      check_number(peak_rate_gbp_per_kwh, "peakRateGbpPerKwh", MIN_PEAK_RATE, MAX_RATE) unless peak_rate_gbp_per_kwh.nil?
      unless off_peak_rate_gbp_per_kwh.nil?
        check_number(off_peak_rate_gbp_per_kwh, "offPeakRateGbpPerKwh", 0.0, MAX_RATE)
        if peak_rate_gbp_per_kwh.nil?
          raise ArgumentError, "offPeakRateGbpPerKwh needs peakRateGbpPerKwh, the day rate of the same tariff."
        end
        if off_peak_rate_gbp_per_kwh >= peak_rate_gbp_per_kwh
          raise ArgumentError, "offPeakRateGbpPerKwh must be lower than peakRateGbpPerKwh."
        end
      end

      tariff = sizing_tariff(tariff_type, peak_rate_gbp_per_kwh, off_peak_rate_gbp_per_kwh, now)
      effective_solar = has_solar ? solar_val : 0.0
      standard_sizes = [5, 8.76, 10.37, 13.5]

      chosen_battery = if !battery_kwh.nil?
                         clean_num(check_number(battery_kwh, "batteryKwh", MIN_BATTERY_KWH, MAX_SIZING_BATTERY_KWH))
                       else
                         implied_daily_kwh = bill_val / tariff["peak"].to_f / 365.0
                         target_kwh = [[implied_daily_kwh * 0.75, 5.0].max, 13.5].min
                         standard_sizes.each_with_index.min_by { |sz, idx| [(sz - target_kwh).abs, idx] }[0]
                       end

      selected = calculate_battery_savings(
        annual_bill: bill_val,
        has_solar: has_solar,
        solar_size_kw: effective_solar,
        tariff: tariff,
        battery_kwh: chosen_battery
      )

      sizing_comparison = standard_sizes.map do |size|
        opt = calculate_battery_savings(
          annual_bill: bill_val,
          has_solar: has_solar,
          solar_size_kw: effective_solar,
          tariff: tariff,
          battery_kwh: size
        )
        {
          "batteryKwh" => size,
          "recommendedModel" => opt["recommendedBattery"]["name"],
          "installedCostRangeGbp" => opt["recommendedBattery"]["costRange"].dup,
          "annualSavingsGbp" => opt["annualSavings"],
          "monthlySavingsGbp" => opt["monthlySavings"],
          "paybackYears" => opt["paybackYears"],
          "tenYearNetSavingsGbp" => opt["tenYearSavings"],
          "selfConsumptionPercent" => opt["selfConsumption"]
        }
      end

      rec = selected["recommendedBattery"]
      {
        "inputs" => {
          "annualBillGbp" => clean_num(bill_val),
          "hasSolar" => has_solar,
          "solarSizeKwp" => clean_num(effective_solar),
          "batteryKwh" => chosen_battery,
          "tariffType" => tariff_type || (tariff["rateSource"] == "caller" ? nil : "standard_variable"),
          "tariffLabel" => tariff["label"],
          "rateSource" => tariff["rateSource"],
          "peakRateGbpPerKwh" => tariff["peak"],
          "offPeakRateGbpPerKwh" => tariff["offPeak"]
        },
        "tariffNote" => tariff["note"],
        "selected" => {
          "annualSavingsGbp" => selected["annualSavings"],
          "monthlySavingsGbp" => selected["monthlySavings"],
          "paybackYears" => selected["paybackYears"],
          "tenYearNetSavingsGbp" => selected["tenYearSavings"],
          "selfConsumptionPercent" => selected["selfConsumption"],
          "cappedByBill" => selected["cappedByBill"],
          "arbitrageBlocked" => selected["arbitrageBlocked"],
          "recommendedBattery" => {
            "name" => rec["name"],
            "brand" => rec["brand"],
            "usableCapacity" => rec["usableCapacity"],
            "costRangeGbp" => rec["costRange"].dup,
            "warranty" => rec["warranty"]
          }
        },
        "sizingComparison" => sizing_comparison,
        "assumptions" => {
          "roundTripEfficiency" => ROUND_TRIP_EFFICIENCY,
          "effectiveCyclesPerYear" => EFFECTIVE_CYCLES_PER_YEAR,
          "exportRateGbpPerKwh" => SEG_AVERAGE_EXPORT_RATE,
          "methodology" => "SolarGridCheck home battery model, Great Britain tariffs: #{(ROUND_TRIP_EFFICIENCY * 100).to_i}% " \
                           "round-trip efficiency, #{EFFECTIVE_CYCLES_PER_YEAR} effective cycles/yr, " \
                           "900 kWh/kWp GB central PV yield, 35% baseline solar self-consumption, " \
                           "13p/kWh SEG export (average payment to solar up to 4 kW, Apr 2025-Mar 2026, " \
                           "calculated from Ofgem data and rounded down), " \
                           "0.9 ten-year average usable capacity factor, and SolarGridCheck's own ranges for UK " \
                           "battery prices, compiled from public seller and installer pages checked #{PRICES_CHECKED} " \
                           "(0% VAT to Mar 2027), not quotes. Installed batteries only; " \
                           "costs are for a single unit up to 13.5 kWh."
        },
        "guideUrl" => "#{CALCULATOR_URL}best-home-batteries-uk",
        "dataAsOf" => Reference.data_as_of(
          tariff["cap"], seg: true, standard_credit: tariff["rateSource"] == "ofgem_standard_credit"
        ),
        "disclaimer" => ESTIMATE_DISCLAIMER,
        "attribution" => Reference.source_attribution(cap: !tariff["cap"].nil?, seg: true)
      }
    end

    def calculate_commercial_solar(asset_type:, size:, spaces: nil, monthly_bill: nil)
      unless %w[carpark roof both].include?(asset_type)
        raise ArgumentError, "asset_type must be one of: carpark, roof, both."
      end

      pos = lambda do |v|
        v.is_a?(Numeric) && v.to_f.finite? && v.to_f > 0.0 ? v.to_f : 0.0
      end

      roof_m2 = asset_type == "carpark" ? 0.0 : pos.call(size)
      park_spaces = if asset_type == "carpark"
                      pos.call(size)
                    elsif asset_type == "both"
                      pos.call(spaces)
                    else
                      0.0
                    end

      kwp = roof_m2 / ROOF_M2_PER_KWP + park_spaces * KWP_PER_SPACE
      generation = kwp * COMMERCIAL_SUN_HOURS
      co2 = (generation * CO2_KG_PER_KWH) / 1000.0
      ppa_eligible = roof_m2 >= PPA_MIN_ROOF_M2 || park_spaces >= PPA_MIN_SPACES

      result = {
        "assetType" => asset_type,
        "kwp" => kwp,
        "generation" => generation,
        "co2" => co2,
        "ppaEligible" => ppa_eligible,
        "dataAsOf" => DATA_AS_OF.dup,
        "disclaimer" => ESTIMATE_DISCLAIMER
      }

      annual_bill = pos.call(monthly_bill) * 12.0
      if annual_bill > 0.0
        consumption = annual_bill / COMMERCIAL_IMPORT_RATE
        self_use_kwh = [generation * COMMERCIAL_SELF_USE_SHARE, consumption * SOLAR_FRACTION_MAX].min
        export_kwh = generation - self_use_kwh
        savings = self_use_kwh * COMMERCIAL_IMPORT_RATE
        result.merge!(
          "consumption" => consumption,
          "selfUseKwh" => self_use_kwh,
          "exportKwh" => export_kwh,
          "savings" => savings,
          "exportIncome" => export_kwh * COMMERCIAL_EXPORT_RATE,
          "billOffset" => (savings / annual_bill) * 100.0
        )
      end

      result
    end

    def calculate_landowner_revenue(acres)
      acres_val = check_number(acres, "acres", 0.0, 100_000.0)
      bess_acres = [acres_val, LANDOWNER_BESS_MAX_ACRES].min
      {
        "acres" => clean_num(acres_val),
        "solarYearlyLow" => clean_num(acres_val * LANDOWNER_SOLAR_RATE_LOW),
        "solarYearlyHigh" => clean_num(acres_val * LANDOWNER_SOLAR_RATE_HIGH),
        "batteryYearlyLow" => clean_num(bess_acres * LANDOWNER_BESS_RATE_LOW),
        "batteryYearlyHigh" => clean_num(bess_acres * LANDOWNER_BESS_RATE_HIGH),
        "batteryAcres" => clean_num(bess_acres),
        "solarLeaseRangeGbpPerAcrePerYear" => {
          "low" => LANDOWNER_SOLAR_RATE_LOW,
          "high" => LANDOWNER_SOLAR_RATE_HIGH
        },
        "dataAsOf" => DATA_AS_OF.dup,
        "disclaimer" => LANDOWNER_DISCLAIMER
      }
    end

    def effective_headroom(rag = nil, available_mw: nil, tia_mw: nil)
      return "RED" if (!tia_mw.nil? && tia_mw.to_f < 5.0) || (!available_mw.nil? && available_mw.to_f <= 0.0)

      rag
    end

    def assess_landowner_viability(distance_miles:, acres:, voltage: nil, headroom_status: nil, alt_substation: nil)
      dist_val = check_number(distance_miles, "distance_miles", 0.0, 500.0)
      acres_val = check_number(acres, "acres", 0.0, 100_000.0)
      if !headroom_status.nil? && !%w[RED AMBER GREEN].include?(headroom_status)
        raise ArgumentError, "headroom_status must be one of: RED, AMBER, GREEN."
      end

      if acres_val < LANDOWNER_SOLAR_MIN_ACRES
        return {
          "status" => "UNVIABLE",
          "title" => "Below Solar Screening Threshold",
          "description" => "#{clean_num(acres_val)} acres is below this checker's 10-acre threshold for a " \
                           "solar-farm screen. A smaller plot may still suit battery storage, subject " \
                           "to a separate grid and site review.",
          "voltageNote" => nil,
          "headroomNote" => nil,
          "dataAsOf" => DATA_AS_OF.dup,
          "disclaimer" => LANDOWNER_DISCLAIMER
        }
      end

      headroom_note = case headroom_status
                      when "RED"
                        "The DNO's published data marks this substation as having limited generation headroom. " \
                          "This is not a live capacity check; the DNO must confirm whether an import or export connection is available."
                      when "AMBER"
                        "The DNO's published data marks this substation as partially constrained. " \
                          "This does not confirm a connection, its cost, or its timing."
                      when "GREEN"
                        "The DNO's published data shows generation headroom at this substation at the time of publication. " \
                          "It does not reserve or confirm capacity, cost, or timing for this site."
                      end

      if alt_substation
        alt_mw = alt_substation["availableMw"] || alt_substation[:available_mw]
        avail_text = !alt_mw.nil? && alt_mw.to_f > 0.0 ? " with #{alt_mw} MW of published available capacity" : ""
        alt_name = alt_substation["name"] || alt_substation[:name]
        alt_dist = alt_substation["distanceMiles"] || alt_substation[:distance_miles]
        alt_text = "However, #{alt_name} (#{alt_dist} miles from your land) shows published generation " \
                   "headroom#{avail_text}. A developer would assess both connection points; the further " \
                   "substation would carry a higher cable cost."
        headroom_note = headroom_note ? "#{headroom_note} #{alt_text}" : alt_text
      end

      if dist_val > LANDOWNER_VIABLE_MAX_MILES
        return {
          "status" => "CHALLENGING",
          "title" => "Connection Status: Challenging",
          "description" => "Your land is #{clean_num(dist_val)} miles from the nearest viable substation. " \
                           "Most developers require a distance of under 3-5 miles.",
          "voltageNote" => nil,
          "headroomNote" => headroom_note,
          "dataAsOf" => DATA_AS_OF.dup,
          "disclaimer" => LANDOWNER_DISCLAIMER
        }
      end

      rank = VOLTAGE_RANK.fetch(voltage || "Unknown", 0)
      if rank == 0 && voltage == "11kV"
        return {
          "status" => "CHALLENGING",
          "title" => "Connection Status: Upgrade Required",
          "description" => "Your land is #{clean_num(dist_val)} miles from the nearest substation, but it is " \
                           "only 11kV. Solar farms typically require 33kV+ connections. An upgrade would add significant cost.",
          "voltageNote" => "Nearest substation is 11kV. A costly upgrade to 33kV+ would likely be required for a solar farm connection.",
          "headroomNote" => headroom_note,
          "dataAsOf" => DATA_AS_OF.dup,
          "disclaimer" => LANDOWNER_DISCLAIMER
        }
      end

      voltage_note = rank == 0 ? "Substation voltage is unknown. Confirm with your DNO before proceeding." : nil
      {
        "status" => "VIABLE",
        "title" => "Promising Preliminary Screen",
        "description" => "Your land is #{clean_num(dist_val)} miles from a #{voltage || 'major'} connection point, " \
                         "which passes our initial proximity screen. This does not confirm grid capacity, " \
                         "connection terms, planning suitability, or commercial viability.",
        "voltageNote" => voltage_note,
        "headroomNote" => headroom_note,
        "dataAsOf" => DATA_AS_OF.dup,
        "disclaimer" => LANDOWNER_DISCLAIMER
      }
    end

    def screen_landowner_site(
      acres:,
      distance_miles:,
      voltage: nil,
      headroom_status: nil,
      available_mw: nil,
      tia_mw: nil,
      alt_substation: nil
    )
      eff = effective_headroom(headroom_status, available_mw: available_mw, tia_mw: tia_mw)
      viability = assess_landowner_viability(
        distance_miles: distance_miles,
        acres: acres,
        voltage: voltage,
        headroom_status: eff,
        alt_substation: alt_substation
      )
      revenue = calculate_landowner_revenue(acres)
      {
        "viability" => viability,
        "revenue" => revenue,
        "effectiveHeadroom" => eff,
        "dataAsOf" => DATA_AS_OF.dup,
        "disclaimer" => LANDOWNER_DISCLAIMER
      }
    end
  end
end
