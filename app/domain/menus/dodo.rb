# frozen_string_literal: true

class Menus::Dodo < Menus::Source
  include Menus::Reference
  include Menus::LithuanianPanel

  NAME = "Dodo Pizza"
  INDEX = "https://new-food.bolt.eu/lt-lt/9-vilnius/restaurant/129965-dodo-pizza-antakalnio-g"
  URL = /\A#{Regexp.escape(INDEX)}\z/

  def read
    dishes = page(INDEX).css('[data-testid="dish-row"]')
    dishes.filter_map do |dish|
      title = dish.css("h3").text.squish
      section = dish.ancestors("section").first&.css("h2")&.text.to_s.squish
      next if title.blank? || section == "Kitos prekės"

      url = "#{INDEX}##{title.parameterize}"
      image = dish.at_css('img[src^="https://images.bolt.eu/"]')&.[]("src")
      if section == "Kombo"
        # The listing sums per-100 g figures of different foods in these bundles.
        row = portion(title, url, {}, image: image, note: "Select the individual dishes to estimate this meal.")
        row[:nutrition_source]["configurable"] = true
        next row
      end

      panel = dish.css("span").map(&:text).join(" ").squish.split(/100\s*g\b/i, 2)[1]
      unless panel && panel.scan(/kcal/i).one?
        next portion(title, url, {}, image: image, note: "No confirmed nutrition panel for this menu item.")
      end

      from_reference(title, url, parse_panel(panel), image: image, grams: nil)
    end.uniq { |row| row[:menu_url] }
  end
end
