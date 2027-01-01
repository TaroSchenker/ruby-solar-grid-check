# frozen_string_literal: true

require_relative "solar_grid_check/version"
require_relative "solar_grid_check/reference"
require_relative "solar_grid_check/estimator"
require_relative "solar_grid_check/mcp_client"

module SolarGridCheck
  class << self
    def parse_uk_postcode(raw)
      Estimator.parse_uk_postcode(raw)
    end

    def resolve_uk_region(raw)
      Estimator.resolve_uk_region(raw)
    end

    def get_pitch_factor(pitch_deg)
      Estimator.get_pitch_factor(pitch_deg)
    end

    def get_effective_orientation_factor(orientation, pitch_deg)
      Estimator.get_effective_orientation_factor(orientation, pitch_deg)
    end

    def calculate_uk_solar_estimate(postcode: nil, region: nil, kwp: Reference::DEFAULT_KWP, orientation: Reference::DEFAULT_ORIENTATION, pitch: Reference::DEFAULT_PITCH, now: nil)
      Estimator.calculate_uk_solar_estimate(
        postcode: postcode,
        region: region,
        kwp: kwp,
        orientation: orientation,
        pitch: pitch,
        now: now
      )
    end

    def estimate_uk_solar_yield(
      region: nil,
      postcode_prefix: nil,
      system_kwp: Reference::DEFAULT_KWP,
      roof_orientation: Reference::DEFAULT_ORIENTATION,
      roof_pitch_deg: Reference::DEFAULT_PITCH,
      battery_kwh: 0,
      now: nil
    )
      Estimator.estimate_uk_solar_yield(
        region: region,
        postcode_prefix: postcode_prefix,
        system_kwp: system_kwp,
        roof_orientation: roof_orientation,
        roof_pitch_deg: roof_pitch_deg,
        battery_kwh: battery_kwh,
        now: now
      )
    end

    def compare_uk_solar_regions(
      system_kwp: Reference::DEFAULT_KWP,
      roof_orientation: Reference::DEFAULT_ORIENTATION,
      roof_pitch_deg: Reference::DEFAULT_PITCH,
      now: nil
    )
      Estimator.compare_uk_solar_regions(
        system_kwp: system_kwp,
        roof_orientation: roof_orientation,
        roof_pitch_deg: roof_pitch_deg,
        now: now
      )
    end

    def estimate_home_battery_sizing(
      annual_bill_gbp: 1400,
      has_solar: true,
      solar_size_kwp: Reference::DEFAULT_KWP,
      battery_kwh: nil,
      tariff_type: nil,
      peak_rate_gbp_per_kwh: nil,
      off_peak_rate_gbp_per_kwh: nil,
      now: nil
    )
      Estimator.estimate_home_battery_sizing(
        annual_bill_gbp: annual_bill_gbp,
        has_solar: has_solar,
        solar_size_kwp: solar_size_kwp,
        battery_kwh: battery_kwh,
        tariff_type: tariff_type,
        peak_rate_gbp_per_kwh: peak_rate_gbp_per_kwh,
        off_peak_rate_gbp_per_kwh: off_peak_rate_gbp_per_kwh,
        now: now
      )
    end

    def calculate_commercial_solar(asset_type:, size:, spaces: nil, monthly_bill: nil)
      Estimator.calculate_commercial_solar(
        asset_type: asset_type,
        size: size,
        spaces: spaces,
        monthly_bill: monthly_bill
      )
    end

    def calculate_landowner_revenue(acres)
      Estimator.calculate_landowner_revenue(acres)
    end

    def effective_headroom(rag = nil, available_mw: nil, tia_mw: nil)
      Estimator.effective_headroom(rag, available_mw: available_mw, tia_mw: tia_mw)
    end

    def assess_landowner_viability(distance_miles:, acres:, voltage: nil, headroom_status: nil, alt_substation: nil)
      Estimator.assess_landowner_viability(
        distance_miles: distance_miles,
        acres: acres,
        voltage: voltage,
        headroom_status: headroom_status,
        alt_substation: alt_substation
      )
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
      Estimator.screen_landowner_site(
        acres: acres,
        distance_miles: distance_miles,
        voltage: voltage,
        headroom_status: headroom_status,
        available_mw: available_mw,
        tia_mw: tia_mw,
        alt_substation: alt_substation
      )
    end
  end
end
