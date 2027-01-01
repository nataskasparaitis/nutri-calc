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
    return skip(url, "Not a food item") if name.blank? || name.match?(/puošimas|kortelė|žvakutės/i)

    section = detail.css(".entry-summary")
    text = section.xpath(".//text()").map(&:text).join(" ").squish
    if text.match?(/Energinė vertė\s*\(100\s*g\)/i)
      return split_panel(name, url, detail, text)
    end

    energy = text[/Energinė vertė\s*100\s*\.?g\b.{0,60}?kcal/i]
    panel = section.css("p").map { |p| p.text.squish }.grep(/Maistinė vertė\s*100\s*\.?g\b/i).join(" ")
    return portion(name, url, {}, image: photo(detail), note: "No single product label published.") unless energy || panel.present?

    weight = text[/([~∼]?\s*\d+(?:[.,]\d+)?\s*k?g)\.?\s*Energinė vertė/i, 1].to_s.strip
    grams = pack_grams(weight.delete("~∼").strip, name, text)
    # Some panels omit the unit immediately before the sugars breakdown.
    panel = panel.gsub(/(\d)\s+(?=\d)/, '\1').sub(/(\d)\.?\s+\(iš kurių cukrų/i, '\1 g (iš kurių cukrų')
    labelled_product(name, url, detail, "#{energy} #{panel}", grams, approximate: weight.start_with?("~", "∼"))
  end

  # Some cakes put each nutrient in its own paragraph after the energy line.
  def split_panel(name, url, detail, text)
    label = text[/Energinė vertė\s*\(100\s*g\).*/i]
    unless label.scan(/kcal/i).one? && label.match?(/kcal\s*\.?\s*Maistinė vertė\s*:/i)
      return portion(name, url, {}, image: photo(detail), note: "No single product label published.")
    end

    weight = label[/Grynasis svoris:\s*(?:apie\s*)?(\d+(?:[.,]\d+)?\s*k?g)\b/i, 1]
    labelled_product(name, url, detail, label, pack_grams(weight, name, text), approximate: label.match?(/svoris:\s*apie/i))
  end

  def pack_grams(weight, name, text)
    return if text.include?("Pasirinkite savybę") || name.match?(/asorti|rinkinys|\d+\s*vnt/i)

    Retail::Quantity.parse(weight)[:package_weight_grams]
  end

  def labelled_product(name, url, detail, panel, grams, approximate:)
    row = from_reference(name, url, parse_panel(panel), image: photo(detail), grams: grams&.to_d, energy: panel)
    if grams && approximate
      row[:nutrition_source]["estimated"] = true
      row[:menu_note] = [ "Based on the bakery’s approximate serving weight.", row[:menu_note] ].compact.join(" ")
    end
    row
  end
end
