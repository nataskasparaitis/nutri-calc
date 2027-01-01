# frozen_string_literal: true

class Menus::Subway < Menus::Source
  NAME = "Subway"
  MENU = "https://mysubway.lt/menu"
  PDF = "https://mysubway.sk/pdf/lt/nutrition.pdf"
  URL = %r{\A(?:https://mysubway\.lt/menu/?|https://mysubway\.sk/pdf/lt/nutrition\.pdf)\z}
  ALIASES = {
    "Kalakutienos sumuštinis" => "Kalakutiena", "Kiaušinis ir kumpis" => "Be lukšto virtas kiaušinis ir kumpis",
    "Itališkas B.M.T.®" => "Italian B.M.T.®", "Steak & cheese" => "Steak & Cheese Sub",
    "Barbekiu šonkauliukai" => "BBQ šonkauliukai"
  }.freeze

  def read
    @sheet = Menus::SubwaySheet.read(@client.download(PDF))
    page(MENU).css(".jet-smart-listing__post").flat_map do |card|
      link = card.at_css('.jet-smart-listing__post-title a[href^="https://mysubway.lt/menu-item/"]')
      next [] unless link

      name = link.text.squish
      image = card.at_css('img[src^="https://mysubway.lt/wp-content/"]')&.[]("src")
      items(name, link["href"], image)
    end.compact.uniq { |row| row[:menu_url] }
  end

  private

  def items(name, url, image)
    matches = matching_entries(name)
    if matches.empty?
      return [ portion(name, url, {}, image: image, note: "No confirmed match in the #{@sheet.edition} Lithuanian nutrition sheet.") ]
    end

    matches.flat_map do |entry|
      if entry.section == :sandwich
        [ 1, 2 ].map { |count| build("#{name} · #{15 * count} cm", "#{url}##{15 * count}-cm", image, entry, count) }
      else
        label = entry.section == :cookie ? cookie_name(entry.name) : entry.name
        [ build(label, "#{url}##{label.parameterize}", image, entry, 1) ]
      end
    end
  end

  def matching_entries(name)
    case name
    when "Waffle Fries"
      @sheet.entries.select { |e| e.section == :side && e.name.match?(/\AWaffle Fries \(\d+g\)\z/) }
    when "Sausainiai"
      @sheet.entries.select { |e| e.section == :cookie }
    else
      label = ALIASES.fetch(name, name)
      @sheet.entries.select { |e| e.section == :sandwich && e.name.casecmp?(label) }
    end
  end

  def cookie_name(label)
    # The PDF overlaps the end of the vegan cookie name with the next line.
    flavor = case label
    when /sūrio pyragas\z/ then "Avietės ir sūrio pyragas"
    when /\AVeganiškas šokoladinis/ then "Veganiškas šokoladinis su šokolado gabaliukais"
    else label
    end
    "Sausainis · #{flavor}"
  end

  def build(name, url, image, entry, count)
    values = entry.nutrients.transform_values { |v| v * count }
    row = portion(name, url, values, grams: entry.weight * count, image: image,
      note: "Standard recipe from Subway Lithuania (#{@sheet.edition}). Custom ingredients can change the totals.")
    row[:nutrition_source]["url"] = PDF
    row
  end
end
