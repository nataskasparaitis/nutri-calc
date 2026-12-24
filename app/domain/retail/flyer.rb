# frozen_string_literal: true

class Retail::Flyer
  def self.allowed?(url)
    url.to_s.bytesize <= 2048 && self::URL.match?(url.to_s)
  end

  def self.entries(url)
    page = Retail::Client.new(self).get(url)
    new.parse(page, url.split("#").first)
  end

  def self.read(url)
    row = entries(url).find { |entry| entry[:source_url] == url && !entry[:excluded] }
    row || raise(Retail::Client::Failure)
  end

  private

  def product(url, id, name, net, price)
    quantity = Retail::Quantity.parse(net)
    return excluded(url, :ambiguous_pack) if quantity.empty? || name.blank? || id.blank?
    return excluded(url, :unverified_price) unless price[:valid_until] && price.values_at(:price_cents, :advertised_price_cents).compact.any?

    { name: name, original_quantity: net, external_id: id, source_url: "#{url}##{id}", price: price.compact }.merge(quantity)
  end

  def excluded(url, reason)
    { source_url: url, excluded: reason }
  end

  def cents(integer, fraction)
    return unless integer.match?(/\A\d{1,5}\z/) && fraction.match?(/\A\d{2}\z/)

    integer.to_i * 100 + fraction.to_i
  end

  def date(value)
    today = Time.current.in_time_zone("Vilnius").to_date
    month, day = value.split(".").map(&:to_i)
    dates = (today.year - 1..today.year + 1).filter_map do |year|
      Date.new(year, month, day) if Date.valid_date?(year, month, day)
    end
    raise Date::Error if dates.empty?

    dates.min_by { |candidate| (candidate - today).abs }.in_time_zone("Vilnius")
  end
end
