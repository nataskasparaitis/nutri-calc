# frozen_string_literal: true

class Menus::MonAmi < Menus::Source
  include Menus::ProductMap
  include Menus::LithuanianPanel
  include Menus::Reference

  NAME = "Mon Ami"
  INDEX = "https://monami.lt/product-sitemap.xml"
  URL = %r{\Ahttps://monami\.lt/(?:product-sitemap\.xml|produktas/[\w-]+/)\z}

  def read
    links(INDEX, "url").filter_map { |url| product(url) }
  end

  private

  def product(url)
    detail = page(url)
    detail.css("style,script").remove
    name = detail.css("h1").first&.text.to_s.squish
    return skip(url, "Not a food item") if name.blank? || name.match?(/puošimas|kortelė/i)

    section = detail.css(".entry-summary")
    text = section.text.squish
    energy = text[/Energinė vertė\s*100\s*\.?g\b.{0,60}?kcal/i]
    panel = section.css("p").map { |p| p.text.squish }.grep(/Maistinė vertė\s*100\s*\.?g\b/i).join(" ")
    return portion(name, url, {}, image: photo(detail), note: "No single product label published.") unless energy || panel.present?

    weight = text[/([~∼]?\s*\d+(?:[.,]\d+)?\s*k?g)\.?\s*Energinė vertė/i, 1].to_s.strip
    variable = text.include?("Pasirinkite savybę") || name.match?(/\d+\s*vnt|rinkinys|asorti/i)
    grams = Retail::Quantity.parse(weight.delete("~∼").strip)[:package_weight_grams] unless variable
    # Some panels omit the unit immediately before the sugars breakdown.
    panel = panel.gsub(/(\d)\s+(?=\d)/, '\1').sub(/(\d)\.?\s+\(iš kurių cukrų/i, '\1 g (iš kurių cukrų')
    data = parse_panel("#{energy} #{panel}")
    row = from_reference(name, url, data, image: photo(detail), grams: grams&.to_d, energy: energy)
    if grams && weight.start_with?("~", "∼")
      row[:nutrition_source]["estimated"] = true
      row[:menu_note] = [ "Based on the bakery’s approximate serving weight.", row[:menu_note] ].compact.join(" ")
    end
    row
  end
end
