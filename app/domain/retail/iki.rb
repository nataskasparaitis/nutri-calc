# frozen_string_literal: true

class Retail::Iki < Retail::Flyer
  URL = %r{\Ahttps://iki\.lt/akcijos/[\w-]+/(?:#[\w-]+)?\z}

  def parse(page, url)
    page.css(".offers .product").map { |card| offer(card, url) }
  end

  private

  def offer(card, url)
    name = card.css("h2").text.squish
    info = card.css("h2 ~ p").map { |p| p.text.squish }.join(" ")
    period = info.match(/Galioja:\s*(\d\d\.\d\d)\s*[-–]\s*(\d\d\.\d\d)/)
    id = card.css("a[href]").first.try(:[], "href").to_s.split("/").last
    return excluded(url, :unclear_terms) unless period && !info.match?(/rūš|išskyrus|tik IKI EXPRESS/i)

    price = amounts(card, info)
    price[:valid_from] = date(period[1])
    price[:valid_until] = date(period[2]) + 1.day
    price[:loyalty] = "iki" if card.at_css(".card_tag")
    price[:coupon] = "iki_app" if info.match?(/programėl/i)
    net = info[/\A\d+(?:[.,]\d+)?\s*(?:kg|g|ml|l|vnt)\b/i]
    price[:store_terms] = info.match?(/ir IKI EXPRESS/i) ? "IKI + Express" : "IKI"
    product(url, id, name, net, price)
  rescue Date::Error
    excluded(url, :invalid_period)
  end

  def amounts(card, info)
    price = cents(card.css(".price_block_wrapper > .price_int").text.strip, card.css(".price_cents > .sub").text.strip)
    if info.match?(/\b1\s*\+\s*1\b/)
      { price_cents: price, buy: 2, pay: 1 }
    else
      { advertised_price_cents: price }
    end
  end
end
