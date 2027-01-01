# frozen_string_literal: true

class Menus::Hesburger < Menus::Source
  NAME = "Hesburger"
  TABLE = "https://www.hesburger.lt/maistin---vert---ir-alergenai"
  URL = %r{\Ahttps://www\.hesburger\.lt/(?:maistin---vert---ir-alergenai|gaminiai/(?:[\w-]+/){1,2}[\w-]+)\z}
  COLUMNS = {
    calories_per_portion: /kcal/i, fat_per_portion: /riebalai/i, carbohydrate_per_portion: /angliavandeni/i,
    protein_per_portion: /baltymai/i, salt_per_portion: /druska/i
  }.freeze

  def read
    entries = page(TABLE).css("table").flat_map { |table| products(table) }
    entries.uniq { |entry| entry.first }.filter_map do |name, url, nutrients|
      detail = page(url)
      size = detail.at_css("#annostxt")&.parent&.text.to_s
      weight = size[/(\d+(?:[,.]\d+)?)\s*g\b/i, 1]
      volume = Retail::Quantity.parse(name[/\d+(?:[.,]\d+)?\s*m?l\z/i])[:package_volume_ml]
      name = "Pieno kokteilis · #{name}" if url.include?("/pieno-kokteiliai/")
      portion(name, url, nutrients, image: detail.at_css(".product-image img")&.[]("src"),
        grams: number(weight), ml: volume)
    end
  end

  private

  def products(table)
    headers = table.css("th").map(&:text)
    indexes = COLUMNS.transform_values { |pattern| headers.index { |text| pattern.match?(text) } }
    table.css("td a[href]").map do |link|
      cells = link.ancestors("tr").first.css("td")
      values = indexes.transform_values { |index| number(cells[index]&.text) if index }
      [ link.text.squish, link["href"], values ]
    end
  end
end
