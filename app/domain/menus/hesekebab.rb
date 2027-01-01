# frozen_string_literal: true

class Menus::Hesekebab < Menus::Source
  NAME = "Döner HeseKebab & Gyros"
  ROOT = "https://www.hesburger.lt/doner-hesekebab-----gyros/gaminiai"
  URL = %r{\A#{Regexp.escape(ROOT)}(?:/[\w-]+/[\w-]+)?\z}

  def read
    links = page(ROOT).css("a[href]").map { |link| link["href"] }.uniq
    links.select { |url| url != ROOT && allowed?(url) }.filter_map { |url| product(url) }
  end

  private

  def product(url)
    detail = page(url)
    name = detail.css(".product-holder h2").first&.text.to_s.squish
    # The promotion and standard plate have separate recipes under the same title.
    name += " (akcija)" if url.include?("/akcijos/") && name.present?

    # The calculator repeats IDs and can show a sauce instead of the selected dish.
    panel = detail.css("#tuotteenravintoarvot").find { |node| node.at_css(".foodstuff-value") }
    return skip(url, "Missing dish panel") unless panel

    values = panel.css(".foodstuff-value")
    nutrients = Menus::Hesburger::COLUMNS.transform_values do |pattern|
      cell = values.find { |value| pattern.match?(value.parent.text) }
      number(cell&.text)
    end
    grams = number(panel.text[/porcija\s*(\d+(?:[,.]\d+)?)\s*g\b/i, 1])
    portion(name, url, nutrients, grams: grams, image: detail.at_css(".product-image img")&.[]("src"))
  end
end
