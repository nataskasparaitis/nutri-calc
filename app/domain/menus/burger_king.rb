# frozen_string_literal: true

class Menus::BurgerKing < Menus::Source
  NAME = "Burger King"
  HOST = "https://www.burgerking.lt"
  URL = %r{\Ahttps://www\.burgerking\.lt/meniu/(?:[\w-]+/){0,2}\z}
  LABELS = {
    calories_per_portion: "Energija", protein_per_portion: "Baltymai", fat_per_portion: "Riebalai",
    carbohydrate_per_portion: "Angliavandeniai", salt_per_portion: "Druska"
  }.freeze

  def read
    categories = links("/meniu/", %r{\A/meniu/[\w-]+/\z})
    paths = categories.flat_map { |path| links(path, %r{\A/meniu/[\w-]+/[\w-]+/\z}) }.uniq
    # Some meal listings repeat the burger panel. Prefer its standalone page.
    paths.sort_by { |path| [ path.include?("/Komplektai/") ? 1 : 0, path ] }
      .filter_map { |path| product(HOST + path) }.uniq { |row| row[:name] }
  end

  private

  def links(path, pattern)
    page(HOST + path).css("a[href]").map { |link| link["href"] }.grep(pattern).uniq
  end

  def product(url)
    detail = page(url)
    name = detail.css("h1").text.squish
    return if name.downcase.end_with?(" komplektas")

    path = detail.css('img[src^="/images/optimized/products/"]').first&.[]("src")
    image = HOST + path if path
    if detail.text.include?("Nėra maistingumo informacijos")
      return portion(name, url, {}, image: image, note: "Burger King does not publish nutrition for this drink.")
    end

    table = detail.css("table").find { |t| t.css("th").text.include?("Porcijoje") }
    return skip(url, "Missing portion table") unless table

    values = table.css("tbody tr").filter_map do |row|
      label, value = row.css("td").map { |td| td.text.squish }
      match = value.to_s.match(/\A([\d ,\.]+) (kcal|g)\z/)
      [ label, number(match[1]) ] if match && match[2] == (label == "Energija" ? "kcal" : "g")
    end.to_h
    portion(name, url, LABELS.transform_values { |label| values[label] }, grams: values["Svoris"], image: image)
  end
end
