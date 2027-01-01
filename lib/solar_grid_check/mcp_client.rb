# frozen_string_literal: true

require "json"
require "net/http"
require "uri"
require_relative "reference"
require_relative "version"

module SolarGridCheck
  class McpError < StandardError
    attr_reader :code, :status

    def initialize(message, code: nil, status: nil)
      super(message)
      @code = code
      @status = status
    end
  end

  class McpClient
    MAX_RESPONSE_BYTES = 1_000_000

    def initialize(
      endpoint: Reference::MCP_ENDPOINT,
      protocol_version: Reference::MCP_PROTOCOL_VERSIONS.first,
      open_timeout: 10,
      read_timeout: 15
    )
      @uri = URI.parse(endpoint)
      raise ArgumentError, "endpoint must be an http or https URL." unless @uri.is_a?(URI::HTTP)
      @protocol_version = protocol_version
      @open_timeout = open_timeout
      @read_timeout = read_timeout
      @user_agent = "solar_grid_check/#{VERSION}"
      @next_id = 0
    end

    def discover
      req = Net::HTTP::Get.new(@uri.request_uri)
      req["Accept"] = "application/json"
      req["User-Agent"] = @user_agent
      send_request(req)
    end

    def initialize_session
      rpc(
        "initialize",
        {
          "protocolVersion" => @protocol_version,
          "capabilities" => {},
          "clientInfo" => { "name" => "solar_grid_check", "version" => VERSION }
        }
      )
    end

    def list_tools
      result = rpc("tools/list", {})
      result["tools"] || []
    end

    def call_tool(name, arguments = {})
      result = rpc("tools/call", { "name" => name, "arguments" => arguments })
      if result["isError"]
        content = result["content"]
        msg = content.is_a?(Array) && content.first.is_a?(Hash) ? content.first["text"] : "Tool error"
        raise McpError.new(msg.to_s)
      end

      return result["structuredContent"] if result["structuredContent"].is_a?(Hash)

      content = result["content"]
      if content.is_a?(Array) && content.first.is_a?(Hash) && content.first["text"].is_a?(String)
        return JSON.parse(content.first["text"])
      end

      result
    end

    def estimate_uk_solar_yield(
      region: nil,
      postcode_prefix: nil,
      system_kwp: nil,
      roof_orientation: nil,
      roof_pitch_deg: nil,
      battery_kwh: nil
    )
      args = {}
      args["region"] = region unless region.nil?
      args["postcodePrefix"] = postcode_prefix unless postcode_prefix.nil?
      args["systemKwp"] = system_kwp unless system_kwp.nil?
      args["roofOrientation"] = roof_orientation unless roof_orientation.nil?
      args["roofPitchDeg"] = roof_pitch_deg unless roof_pitch_deg.nil?
      args["batteryKwh"] = battery_kwh unless battery_kwh.nil?
      call_tool("estimate_uk_solar_yield", args)
    end

    def compare_uk_solar_regions(system_kwp: nil, roof_orientation: nil, roof_pitch_deg: nil)
      args = {}
      args["systemKwp"] = system_kwp unless system_kwp.nil?
      args["roofOrientation"] = roof_orientation unless roof_orientation.nil?
      args["roofPitchDeg"] = roof_pitch_deg unless roof_pitch_deg.nil?
      call_tool("compare_uk_solar_regions", args)
    end

    def estimate_home_battery_sizing(
      annual_bill_gbp: nil,
      has_solar: nil,
      solar_size_kwp: nil,
      battery_kwh: nil,
      tariff_type: nil,
      peak_rate_gbp_per_kwh: nil,
      off_peak_rate_gbp_per_kwh: nil
    )
      args = {}
      args["annualBillGbp"] = annual_bill_gbp unless annual_bill_gbp.nil?
      args["hasSolar"] = has_solar unless has_solar.nil?
      args["solarSizeKwp"] = solar_size_kwp unless solar_size_kwp.nil?
      args["batteryKwh"] = battery_kwh unless battery_kwh.nil?
      args["tariffType"] = tariff_type unless tariff_type.nil?
      args["peakRateGbpPerKwh"] = peak_rate_gbp_per_kwh unless peak_rate_gbp_per_kwh.nil?
      args["offPeakRateGbpPerKwh"] = off_peak_rate_gbp_per_kwh unless off_peak_rate_gbp_per_kwh.nil?
      call_tool("estimate_home_battery_sizing", args)
    end

    private

    def rpc(method, params)
      @next_id += 1
      req = Net::HTTP::Post.new(@uri.request_uri)
      req["Content-Type"] = "application/json"
      req["Accept"] = "application/json"
      req["MCP-Protocol-Version"] = @protocol_version
      req["User-Agent"] = @user_agent
      req.body = JSON.generate(
        {
          "jsonrpc" => "2.0",
          "id" => @next_id,
          "method" => method,
          "params" => params
        }
      )
      data = send_request(req)
      if data["error"]
        err = data["error"]
        raise McpError.new(err["message"].to_s, code: err["code"])
      end
      raise McpError.new("Unexpected MCP response without result field.") unless data.key?("result")

      data["result"]
    end

    def send_request(req)
      http = Net::HTTP.new(@uri.host, @uri.port)
      http.use_ssl = (@uri.scheme == "https")
      http.open_timeout = @open_timeout
      http.read_timeout = @read_timeout
      body = +""
      resp = http.request(req) do |r|
        r.read_body do |chunk|
          body << chunk
          raise McpError.new("The MCP endpoint returned more than 1 MB.") if body.bytesize > MAX_RESPONSE_BYTES
        end
      end
      parsed = JSON.parse(body)
      unless resp.is_a?(Net::HTTPSuccess)
        msg = parsed.is_a?(Hash) && parsed["error"] ? parsed["error"]["message"] : "HTTP #{resp.code}"
        code = parsed.is_a?(Hash) && parsed["error"] ? parsed["error"]["code"] : nil
        raise McpError.new(msg.to_s, code: code, status: resp.code.to_i)
      end
      parsed
    rescue JSON::ParserError => e
      raise McpError.new("Invalid JSON response: #{e.message}")
    rescue Timeout::Error, SocketError, SystemCallError => e
      raise McpError.new("Network error contacting #{@uri.host}: #{e.message}")
    end
  end
end
