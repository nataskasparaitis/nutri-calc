# frozen_string_literal: true

class Menus::ZenBowl < Menus::Source
  include Menus::LithuanianPanel

  NAME = "ZenBowl"
  INDEX = "https://www.zenbowl.lt/menu"
  URL = /\A#{Regexp.escape(INDEX)}\/?\z/

  def read
    page(INDEX).css(".fluid-engine").filter_map do |section|
      content = section.css(".sqs-html-content")
      title = content.css("h2").text.squish
      panel = content.text.squish.split(/Maistinė vertė:/i, 2)[1]
      next unless panel && title.present?

      url = "#{INDEX}##{title.parameterize}"
      next skip(url, "Ambiguous serving") unless panel.scan(/kcal/i).one? && !panel.match?(/100\s*(?:g|ml)\b/i)

      image = section.at_css('img[src^="https://images.squarespace-cdn.com/"]')&.[]("src")
      portion(title, url, parse_panel(panel), image: image, note: "Values are for one menu serving.")
    end.uniq { |row| row[:menu_url] }
  end
end
