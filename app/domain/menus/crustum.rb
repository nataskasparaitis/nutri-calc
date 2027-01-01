# frozen_string_literal: true

class Menus::Crustum < Menus::Source
  include Menus::Reference

  NAME = "Crustum"
  INDEX = "https://www.crustum.lt/gaminiai?id=1"
  URL = %r{\Ahttps://www\.crustum\.lt/(?:gaminiai/?\?id=1|(?:kategorija/)?[\w-]+/)\z}
  LABELS = {
    calories_per_portion: "energinė vertė", fat_per_portion: "riebalai", protein_per_portion: "baltymai",
    carbohydrate_per_portion: "angliavandeniai", salt_per_portion: "druska"
  }.freeze

  def read
    categories = links(INDEX, 'a[href*="/kategorija/"]')
    products = categories.flat_map { |url| links(url, "li.product a[href]") }
    products.uniq.filter_map { |url| product(url) }
  end

  private

  def links(url, selector)
    page(url).css(selector).map { |link| link["href"] }.select { |href| allowed?(href) }.uniq
  end

  def product(url)
    detail = page(url)
    name = detail.css("h1.inner-hero__title").text.squish
    return skip(url, "Assorted gift packs") if name == "DOVANĖLIŲ RINKINIAI"

    photo = detail.at_css('.inner-hero img[src^="https://www.crustum.lt/"]')&.[]("src")
    image = URI::DEFAULT_PARSER.escape(photo, /[^\x21-\x7e]/) if photo
    text = detail.css(".inner-hero__paragraph").text.squish
    quantity = text[/\b(?:svoris|pakuotėje|pakuotės kaina)\s*[-:]?\s*(\d+(?:[.,]\d+)?\s*k?g)\b/i, 1]
    grams = Retail::Quantity.parse(quantity)[:package_weight_grams]
    panel = detail.css(".ingredients").find { |node| node.css("h3").text.match?(/100\s*g\b/i) }
    return portion(name, url, {}, image: image, grams: grams, note: "No nutrition panel published by Crustum.") unless panel

    values = panel.css(".ingredients__item").to_h do |line|
      [ line.css(".ingredients__name").text.squish.downcase, line.css(".ingredients__qty").text.squish ]
    end
    nutrients = LABELS.to_h do |key, label|
      value = values[label].to_s
      [ key, number(key == :calories_per_portion ? value[/([\d.,]+)\s*kcal/i, 1] : value.delete_suffix("g")) ]
    end
    from_reference(name, url, nutrients, image: image, grams: grams&.to_d)
  end
end
