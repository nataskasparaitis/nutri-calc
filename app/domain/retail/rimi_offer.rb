# frozen_string_literal: true

class Retail::RimiOffer
  def initialize(container, offer)
    @container = container
    @offer = offer
  end

  def read
    return { available: false } if @offer["availability"].to_s.end_with?("OutOfStock")
    return unless @container && @offer["priceCurrency"] == "EUR" && @offer["availability"].to_s.end_with?("InStock")

    amount = cents(@offer["price"])
    shown = @container.css(".price > span").text.strip
    fraction = @container.css(".price sup").text.strip
    return if shown.present? && cents("#{shown}.#{fraction}") != amount

    prior = @container.css(".price__old-price, .card__old-price").map { |node| cents(node.text) }.uniq
    return unless amount && prior.size <= 1

    values = prices(prior.first, amount, prior.empty?)
    return unless values

    values.merge(conditions)
  rescue ArgumentError
    nil
  end

  private

  def cents(text)
    value = text.to_s.squish.delete(" €").tr(",", ".")
    (value.to_d * 100).to_i if value.match?(/\A\d{1,6}(?:\.\d{1,2})?\z/)
  end

  def prices(before, amount, regular)
    expiry = @offer["priceValidUntil"]
    return { price_cents: amount } if regular && expiry.blank?
    return unless before && before > amount && expiry.present?

    { price_cents: before, discount_price_cents: amount, valid_until: Time.iso8601(expiry) + 1.second }
  end

  def conditions
    text = @container.text.squish.downcase
    limit = text[/ne daugiau kaip\s+(\d+)\s*vnt/, 1]
    raise ArgumentError if text.match?(/perkant|kupon|[0-9]\s*\+\s*[0-9]|nuo \d+ vnt/)

    { loyalty: ("rimi" if text.include?("mano rimi")), limit_packs: limit&.to_i }.compact
  end
end
