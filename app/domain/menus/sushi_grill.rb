# frozen_string_literal: true

class Menus::SushiGrill < Menus::Source
  include Menus::LithuanianPanel

  NAME = "Sushi & Grill Ringaudai"
  INDEX = "https://sushiandgrillringaudai.lt/meniu/"
  URL = /\A#{Regexp.escape(INDEX)}\z/

  def read
    page(INDEX).css("li.it[id]").filter_map do |dish|
      dish.css("h3 i").remove
      title = dish.css("h3").text.squish
      group = dish.ancestors("section").first&.css("h2")&.text.to_s.squish
      name = [ group, title ].compact_blank.join(" · ")
      url = "#{INDEX}##{dish['id']}"
      kcal = dish.css(".nk b").text[/\d+/]
      next skip(url, "Missing portion or name") if !kcal || title.blank?

      macros = dish.css(".mleg div").map { |line| line.text.squish }.join(" ")
      data = parse_panel("#{kcal} kcal #{macros}")
      grams = number(dish.css(".nk em").text[/(\d+)\s*g\b/, 1])
      path = dish.at_css('img[src^="/img/"]')&.[]("src")
      image = URI.join(INDEX, path).to_s if path
      row = portion(name, url, data, image: image, grams: grams, note: "The restaurant estimates one serving from typical ingredients and weights.")
      row[:nutrition_source]["estimated"] = true
      row
    end
  end
end
