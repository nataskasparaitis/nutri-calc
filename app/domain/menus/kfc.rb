# frozen_string_literal: true

class Menus::Kfc < Menus::Source
  include Menus::Reference

  NAME = "KFC"
  HOST = "https://kfc.lt"
  URL = %r{\Ahttps://kfc\.lt/(?:meniu|produktai/[\w-]+)/\z}
  LABELS = {
    calories_per_portion: "Energinė vertė (kcal)", protein_per_portion: "Baltymai", fat_per_portion: "Riebalai",
    carbohydrate_per_portion: "Angliavandeniai", salt_per_portion: "Druska"
  }.freeze

  def read
    paths = page("#{HOST}/meniu/").css("a[href]").map { |a| a["href"] }
    paths.grep(%r{\A/produktai/[\w-]+/\z}).uniq.flat_map { |path| products(HOST + path) }.compact
  end

  private

  def products(url)
    detail = page(url)
    title = detail.css("h1[aria-label]").first&.[]("aria-label")
    image = detail.at_css('meta[property="og:image"]')&.[]("content")
    headings = detail.css("table.ntable thead th").drop(1).map { |cell| cell.text.squish }
    if headings.empty? || headings == [ "Energinė vertė (kcal)" ]
      match = Menus::PackagedDrink.match(title, detail.css("p").first&.text.to_s.squish)
      if match
        panel, ml, source = match
        row = portion(title, url, panel, image: image, ml: ml, note: "Based on the Lithuanian retail label for the sealed drink.")
        row[:nutrition_source]["label_url"] = source
        return [ row ]
      end
      if headings.any? || title.to_s.match?(/kompleksas|kibirėlis/i)
        row = portion(title, url, {}, image: image, note: "Choose the parts you ate to estimate this meal.")
        row[:nutrition_source]["configurable"] = true if row
        return [ row ]
      end
      return [ portion(title, url, {}, image: image, note: "KFC does not list a complete nutrition panel for this order.") ]
    end

    cells = detail.css("table.ntable tbody tr").to_h do |row|
      [ row.css("th").text.squish, row.css("td").map { |td| number(td.text.squish.delete_suffix(" g")) } ]
    end
    if (index = headings.index { |text| text.start_with?("Porcijoje") })
      return [ portion(title, url, column(cells, index), image: image, **size(headings.fetch(index))) ]
    end
    if headings == [ "100 g" ]
      strip = detail.css("p").text[/(\d+)g per strip/i, 1]
      return [ variant("#{title} · 1 vnt.", url, image, column(cells, 0), "100 g", { grams: number(strip) }) ] if strip

      return [ from_reference(title, url, column(cells, 0), image: image, grams: nil) ]
    end

    basis = detail.css(".pd4__sub").first&.text.to_s.squish
    notes = detail.css('input[name="size"][data-note]')
    headings.map.with_index do |name, i|
      dimensions = size(name)
      dimensions = size(notes[i]["data-note"]) if dimensions.empty? && notes.size == headings.size
      variant(name, "#{url}##{name.parameterize}", image, column(cells, i), basis, dimensions)
    end
  end

  def size(label)
    amount, unit = label.scan(/(\d+(?:[.,]\d+)?)\s*(ml|gr?)\b/i).last
    return {} unless amount

    { (unit.downcase == "ml" ? :ml : :grams) => number(amount) }
  end

  def column(cells, index)
    LABELS.transform_values { |label| cells.dig(label, index) }
  end

  def variant(name, url, image, nutrients, basis, dimensions)
    amount = dimensions[{ "100 ml" => :ml, "100 g" => :grams }[basis]]
    return from_reference(name, url, nutrients, image: image, grams: nil) if !amount && basis == "100 g"

    unless amount
      return portion(name, url, {}, image: image, note: "KFC lists nutrition per 100 g or ml without a matching order size.")
    end

    scaled = nutrients.transform_values { |value| (value * amount / 100).round(2) if value }
    portion(name, url, scaled, image: image, **dimensions)
  end
end
