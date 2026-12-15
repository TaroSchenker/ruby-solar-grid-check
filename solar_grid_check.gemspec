# frozen_string_literal: true

require_relative "lib/solar_grid_check/version"

Gem::Specification.new do |spec|
  spec.name          = "solar_grid_check"
  spec.version       = SolarGridCheck::VERSION
  spec.authors       = ["SolarGridCheck (Known by One, LLC)"]
  spec.email         = ["contact@solargridcheck.co.uk"]

  spec.summary       = "Zero-dependency UK solar PV yield, home battery sizing, landowner preliminary grid screen, CLI, and MCP v1.0.1 client"
  spec.description   = "Pure Ruby 2.6+ library and CLI maintained by SolarGridCheck (Known by One, LLC) providing indicative UK solar PV yield, savings, DESNZ 2026 CO2 offset (0.131 kgCO2e/kWh), and payback estimates across all 121 UK postcode areas and 12 UK regions using SolarGridCheck conservative UK regional benchmark yields and the Ofgem Oct-Dec 2026 cap (26.32p/kWh), single-unit UK home battery sizing (1-15 kWh), commercial solar screening, landowner preliminary proximity screening, and a Net::HTTP client for SolarGridCheck's stateless MCP v1.0.1 endpoint."
  spec.homepage      = "https://solargridcheck.co.uk"
  spec.license       = "MIT"
  spec.required_ruby_version = ">= 2.6.0"

  spec.metadata = {
    "homepage_uri"      => "https://solargridcheck.co.uk",
    "documentation_uri" => "https://solargridcheck.co.uk/developers",
    "source_code_uri"   => "https://github.com/TaroSchenker/ruby-solar-grid-check",
    "bug_tracker_uri"   => "https://github.com/TaroSchenker/ruby-solar-grid-check/issues",
    "changelog_uri"     => "https://github.com/TaroSchenker/ruby-solar-grid-check/releases"
  }

  spec.files = [
    "LICENSE",
    "README.md",
    "CHANGELOG.md",
    "bin/solar-grid-check",
    "lib/solar_grid_check.rb",
    "lib/solar_grid_check/version.rb",
    "lib/solar_grid_check/reference.rb",
    "lib/solar_grid_check/estimator.rb",
    "lib/solar_grid_check/mcp_client.rb"
  ]
  spec.bindir        = "bin"
  spec.executables   = ["solar-grid-check"]
  spec.require_paths = ["lib"]
end
