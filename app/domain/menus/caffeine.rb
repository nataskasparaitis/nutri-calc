# frozen_string_literal: true

class Menus::Caffeine < Menus::Source
  include Menus::Reference

  NAME = "Caffeine"
  FOODS = "https://caffeine.lt/produktu-sudetys/"
  COFFEE = "https://caffeine.lt/kavos-meniu/"
  URL = %r{\Ahttps://caffeine\.lt/(?:produktu-sudetys|kavos-meniu|maistas/[\w-]+)/\z}
  LABELS = {
    calories_per_portion: /\AEnerg/i, protein_per_portion: /\ABaltymai/i, fat_per_portion: /\ARiebalai/i,
    carbohydrate_per_portion: /\AAngliavandeniai/i, salt_per_portion: /\ADruska/i
  }.freeze

  def read
    dishes = page(FOODS).css('.food_single a[href*="/maistas/"]').uniq { |a| a["href"] }
    drinks = page(COFFEE).css(".coffee_modal[id]")
    dishes.filter_map { |link| food(link) } + drinks.filter_map { |modal| drink(modal) }
  end

  private

  def food(link)
    url = link["href"]
    detail = page(url)
    return skip(url, "Unknown label basis") unless detail.css("h5").text.include?("100 g")

    grams = serving_weight(detail)
    rows = detail.css(".modal_food_row").map do |row|
      [ row.css("span").first.text.squish, row.css(".food_table_right").text.squish ]
    end
    from_reference(detail.css("h4").text.squish, url, parse(rows),
      image: photo(link.ancestors(".food_single").first), grams: grams, energy: rows.find { |label, _| label.match?(/\AEnerg/i) }&.last)
  end

  def serving_weight(detail)
    weights = detail.css("p").filter_map do |paragraph|
      text = paragraph.text.squish
      number(text[/\b(?:Porcijos dydis(?: kavinėje)?(?:\s*\/\s*portion size(?: in a cafe)?)?|Grynasis kiekis|Grynas (?:kiekis|svoris)):\s*([\d.,]+)\s*g\.?\z/i, 1])
    end.uniq
    weights.first if weights.one?
  end

  def drink(modal)
    url = "#{COFFEE}##{modal['id']}"
    return skip(url, "Unknown drink basis") unless modal.css("h5").text.include?("100 g")

    rows = modal.css(".food_values").map { |entry| entry.text.squish.split(":", 2) }
    from_reference(modal.css("h5").first.text.squish, url, parse(rows), image: photo(modal), grams: nil)
  end

  def photo(node)
    url = node.css('img[data-src^="https://caffeine.lt/wp-content/uploads/"]').last&.[]("data-src")
    URI::DEFAULT_PARSER.escape(url, /[^\x21-\x7e]/) if url
  end

  def parse(rows)
    LABELS.to_h do |field, pattern|
      value = rows.find { |label, _| pattern.match?(label) }.to_a.last.to_s
      text = field == :calories_per_portion ? value[/([\d.,]+)\s*kcal/i, 1] : value.sub(/g\.?\z/, "")
      [ field, number(text) ]
    end
  end
end
