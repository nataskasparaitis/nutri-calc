# frozen_string_literal: true

class Retail::BarboraOffer
  def initialize(node)
    @node = node
  end

  def read
    return { available: false } if meta("availability").end_with?("OutOfStock")
    return unless meta("availability").end_with?("InStock") && meta("priceCurrency") == "EUR"

    labels = @node.css("[aria-label]").map { |node| node["aria-label"] }.join(" ")
    normal = amount(labels[/Įprasta kaina: ([\d,]+)€/i, 1])
    member = amount(labels[/Kaina su AČIŪ kortele: ([\d,]+)€/i, 1])
    current = amount(meta("price"))
    return unless current

    result = prices(current, normal, member)
    expires = meta("priceValidUntil")
    result[:valid_until] = Time.iso8601(expires) + 1.second if expires.present?
    result
  rescue ArgumentError
    nil
  end

  private

  def prices(current, normal, member)
    return { price_cents: current } unless normal || member
    raise ArgumentError unless normal && (member || current) < normal && [ normal, member || current ].include?(current)

    { price_cents: normal, discount_price_cents: member || current, loyalty: ("aciu" if member) }.compact
  end

  def amount(value)
    decimal = value.to_s.tr(",", ".")
    (decimal.to_d * 100).to_i if decimal.match?(/\A\d{1,6}(?:\.\d{1,2})?\z/)
  end

  def meta(name)
    @node.css("meta[itemprop='#{name}']").first.try(:[], "content").to_s
  end
end
