# frozen_string_literal: true

class Menus::BirzuDuona < Menus::Source
  include Menus::ProductMap
  include Menus::LithuanianPanel
  include Menus::Reference

  NAME = "Biržų duona"
  INDEX = "https://www.birzuduona.lt/product-sitemap.xml"
  URL = %r{\Ahttps://www\.birzuduona\.lt/(?:product-sitemap\.xml|gaminame/[\w-]+/)\z}

  def read
    products = links(INDEX, "url").sort.filter_map { |url| product(url) }
    products.uniq { |row| row.slice(:name, :package_weight_grams, *Item::NUTRIENTS) }
  end

  private

  def product(url)
    detail = page(url)
    name = detail.css("h1").text.squish
    return skip(url, "Missing product name") if name.blank?

    weight = pack_weight(detail.css("main").text.squish)
    tables = detail.css(".composition-table")
    unless tables.one? && tables.first.parent.css("h5").text.match?(/100\s*g\b/i)
      row = portion(name, url, {}, grams: weight, image: photo(detail), note: "No confirmed nutrition per 100 g.")
      codes = detail.css("main").text.squish.scan(/EAN(?: kodas)?:\s*(\d{8,14})\b/i).flatten.uniq
      row[:nutrition_source]["ean"] = codes.first if codes.one? && Items::Barcode.valid?(codes.first)
      return row
    end

    panel = tables.css(".composition-row").map { |row| row.css(".composition-col").map(&:text).join(" ").squish }.join(" ")
    # The garlic bread label drops the last letter in the kJ / kcal pair.
    panel = panel.sub(%r{(kJ\s*/\s*\d+)\s*kca\b}i, '\1 kcal')
    note = "Enter the amount eaten in grams." if weight
    row = from_reference(name, url, parse_panel(panel), image: photo(detail), grams: nil, weighed_note: note)
    row[:package_weight_grams] = weight if row.dig(:nutrition_source, "unit") == "g"
    row
  end

  def pack_weight(text)
    return if text.match?(/[x×]\s*\d/i) || !text.scan(/\d+(?:[.,]\d+)?\s*k?g\b/i).one?

    label = text[/(?:fasavimas|grynasis kiekis)\s*[:-]\s*(\d+(?:[.,]\d+)?\s*k?g)\b/i, 1]
    # A bakery pack can be a bulk case, but some gram amounts are mislabelled as kg.
    grams = Retail::Quantity.parse(label)[:package_weight_grams]
    grams if grams.to_f.between?(1, 10_000)
  end
end
