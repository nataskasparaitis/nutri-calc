# frozen_string_literal: true

class Retail::Maxima < Retail::Flyer
  URL = %r{\Ahttps://www\.maxima\.lt/pasiulymai/?(?:#[\w-]+)?\z}

  def parse(page, url)
    cards = page.css("[data-offercard-offer-id]").uniq { |card| card["data-offercard-offer-id"] }
    cards.map { |card| offer(card, url) }
  end

  private

  def offer(card, url)
    name = card.css("h4").text.squish
    end_date = card.css(".offer-price-tag__meta-date").text.squish[/\AIki (\d\d\.\d\d)\z/i, 1]
    amount = cents(card.css(".offer-price-tag__price-integer").text.strip, card.css(".offer-price-tag__price-fraction").text.strip)
    return excluded(url, :no_individual_price) unless amount && end_date
    return excluded(url, :ambiguous_variant) if name.match?(/rūš|rinkiniams|prekėms|skonių/i)

    price = { advertised_price_cents: amount, valid_until: date(end_date) + 1.day }
    tags = card.css(".offer-price-tag__icon img").map { |icon| icon["alt"] }.join(" ")
    price[:loyalty] = "aciu" if tags.match?(/AČIŪ/i)
    price[:coupon] = "maxima_app" if tags.match?(/programėl/i)
    formats = card.css(".offer-price-tag__meta-icon").map { |icon| icon["title"] }.compact
    price[:store_terms] = formats.join(", ") if formats.any?
    net = name[/(?<![\d.,])(?:\d+\s*[x×]\s*)?\d+(?:[.,]\d+)?\s*(?:kg|g|ml|l|vnt)\.?\z/i]
    product(url, card["data-offercard-offer-id"], name, net, price)
  rescue Date::Error
    excluded(url, :invalid_period)
  end
end
