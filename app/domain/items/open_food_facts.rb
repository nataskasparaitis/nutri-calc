# frozen_string_literal: true

require "net/http"

class Items::OpenFoodFacts
  include Interactor::Initializer

  HOST = "world.openfoodfacts.org"
  USER_AGENT = "NutriCalc/1.0 (https://github.com/nataskasparaitis/nutri-calc)"
  FIELDS = "code,product_name,product_name_lt,brands,quantity,nutriments,nutrition_data_per"
  NUTRIENTS = %w[energy-kcal_100g fat_100g carbohydrates_100g fiber_100g proteins_100g salt_100g].freeze

  initialize_with_keyword_params :barcode

  def run
    Rails.cache.fetch("open-food-facts/v4/#{barcode}", expires_in: 1.hour) do
      response = fetch_product
      return { status: "unavailable", blocked: true } if %w[403 429].include?(response.code)
      next { status: "not_found" } if response.code == "404"
      raise IOError unless response.code == "200"

      parse(JSON.parse(response.body.to_s))
    end
  rescue JSON::ParserError, Timeout::Error, SocketError, IOError, SystemCallError, OpenSSL::SSL::SSLError,
    Net::HTTPBadResponse, Net::ProtocolError
    { status: "unavailable" }
  end

  private

  def fetch_product
    client = Net::HTTP.new(HOST, 443)
    client.use_ssl = true
    client.open_timeout = 2
    client.read_timeout = 3
    client.write_timeout = 2
    client.max_retries = 0
    client.get("/api/v3/product/#{barcode}?fields=#{FIELDS}", "User-Agent" => USER_AGENT)
  end

  def parse(data)
    raise IOError unless data.is_a?(Hash)
    return { status: "not_found" } if data["result"].is_a?(Hash) && data["result"]["id"] == "product_not_found"

    product = data["product"]
    raise IOError unless product.is_a?(Hash) && product["code"].to_s.rjust(14, "0") == barcode.rjust(14, "0")

    {
      status: "suggestion",
      source: "Open Food Facts (ODbL)",
      source_url: "https://#{HOST}/product/#{barcode}",
      suggestion: self.class.suggestion(product, barcode)
    }
  end

  def self.suggestion(product, barcode)
    # Open Food Facts uses the same keys for 100 g and 100 ml. Keep the source
    # fields separate from the verified, gram-based catalog values.
    nutrients = product["nutriments"]
    nutrients = {} unless nutrients.is_a?(Hash)
    {
      barcode: barcode,
      name: product["product_name_lt"].presence || product["product_name"],
      brands: product["brands"],
      quantity: product["quantity"],
      nutrition_data_per: product["nutrition_data_per"],
      nutriments: nutrients.slice(*NUTRIENTS).select { |_, value| value.is_a?(Numeric) && value.finite? && value >= 0 }
    }
  end
end
