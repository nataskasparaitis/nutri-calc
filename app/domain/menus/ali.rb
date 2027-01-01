# frozen_string_literal: true

class Menus::Ali < Menus::Source
  include Menus::ProductMap
  include Menus::LithuanianPanel
  include Menus::Reference

  NAME = "ALI šokoladinė"
  INDEX = "https://alisokoladine.lt/sitemap.xml"
  URL = %r{\Ahttps://alisokoladine\.lt/(?:sitemap\.xml|sitemap_products_\d+\.xml(?:\?from=\d+&to=\d+)?|products/[\w-]+)\z}

  def read
    links(INDEX, "sitemap").flat_map { |url| links(url, "url") }.uniq.filter_map { |url| product(url) }
  end

  private

  def product(url)
    detail = page(url)
    name = detail.css("h1").text.squish
    return skip(url, "Non-food merchandise") if name.match?(/knyga|krepšys|puodelis/i)

    sections = detail.css(".accordion").map { |node| node.text.squish }
    kg = sections.join("|")[/\bSvoris, kg\s+(\d+(?:[.,]\d+)?)(?:\s*kg)?(?:\||\z)/i, 1]
    grams = number(kg)&.*(1000)
    panel = sections.grep(/kcal/i).join(" ")
    # Some single 100 g packs omit the basis. A whole pack and 100 g then coincide.
    single_pack = grams == 100 && !name.match?(/rinkin|asorti|vnt/i) && !panel.match?(/porcij|vnt|vienet|\d\s*(?:g|ml)\b.*kcal/i)
    unless panel.scan(/kcal/i).one? && (panel.match?(/\b100\s*g\b/i) || single_pack)
      return portion(name, url, {}, image: photo(detail), grams: grams,
        note: "The menu does not give a single confirmed nutrition panel for this product.")
    end

    from_reference(name, url, parse_panel(panel), image: photo(detail), grams: grams, energy: panel)
  end
end
