# frozen_string_literal: true

class Retail::LastmileOffer
  def initialize(page, product)
    @page = page
    @product = product
  end

  def read
    return { available: false } if @product["isInStock"] == false
    return unless @product["isInStock"] == true && @product["prc"].is_a?(Hash)

    prices = @product["prc"]
    base = cents(prices["p"])
    return unless base && base == displayed("regularPrice")

    result = { price_cents: base }
    return result if @product["promo"].present?

    lower = displayed("mainPrice")
    return result unless lower && lower < base

    if lower == cents(prices["s"])
      discount(result, lower, prices["still"])
    elsif lower == cents(prices["l"])
      discount(result, lower, prices["ltill"], loyalty: "iki")
    else
      result
    end
  end

  private

  def discount(result, lower, expiry, loyalty: nil)
    valid_until = Time.iso8601(expiry.to_s)
    result.merge(discount_price_cents: lower, valid_until: valid_until, loyalty: loyalty).compact
  rescue ArgumentError
    result
  end

  def displayed(field)
    text = @page.css(%([data-testid="productPage-#{field}-text"])).text.squish
    cents(text[/\A(\d+[.,]\d{2})\s*€\z/, 1])
  end

  def cents(value)
    decimal = value.to_s.tr(",", ".")
    return unless decimal.match?(/\A\d{1,6}(?:\.\d{1,2})?\z/)

    (decimal.to_d * 100).to_i if decimal.to_d.positive?
  end
end
