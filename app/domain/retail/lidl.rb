# frozen_string_literal: true

class Retail::Lidl < Retail::Flyer
  URL = %r{\Ahttps://www\.lidl\.lt/c/(?:store/)?[\w-]+/a\d+(?:#\d+)?\z}

  def parse(page, url)
    cards = page.css("[data-grid-data]")
    return [ excluded(url, :unsupported_leaflet) ] if cards.empty?

    cards.map do |card|
      offer(JSON.parse(card["data-grid-data"]), url)
    rescue JSON::ParserError, TypeError, KeyError, ArgumentError
      excluded(url, :unclear_offer)
    end
  end

  private

  def advertised_cents(raw)
    value = raw.to_s
    raise ArgumentError unless value.match?(/\A\d{1,6}(?:\.\d{1,2})?\z/) && value.to_d.positive?

    (value.to_d * 100).to_i
  end

  def offer(data, url)
    raise TypeError unless data.is_a?(Hash)
    return excluded(url, :nonfood) unless data["category"] == "Food"

    prices = data.dig("regionsPrices", "1")
    raise TypeError unless prices.is_a?(Hash)

    member = prices.dig("currentLidlPlusPrice", "price")
    amount = member || prices.fetch("currentPrice")
    raise TypeError unless amount.is_a?(Hash)

    return excluded(url, :ambiguous_variant) if amount["variantsHaveDifferentPrices"] || amount["currencyCode"] != "EUR"

    net = amount.dig("packaging", "text")
    price = {
      advertised_price_cents: advertised_cents(amount.fetch("price")),
      valid_from: Time.at(data.fetch("storeStartDate")), valid_until: Time.at(data.fetch("storeEndDate")) + 1.second,
      loyalty: ("lidl_plus" if member), limit_packs: amount["purchaseLimit"]
    }
    product(url, data.fetch("productId").to_s, data.fetch("fullTitle"), net, price)
  end
end
