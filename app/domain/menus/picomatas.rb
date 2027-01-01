# frozen_string_literal: true

class Menus::Picomatas < Menus::Source
  include Menus::Reference

  NAME = "Picomatas"
  INDEX = "https://www.picomatas.lt/"
  URL = /\A#{Regexp.escape(INDEX)}\z/
  FIELDS = %w[kcal p c f salt].freeze

  def read
    # The public page renders the table from these literals. Never evaluate remote JavaScript.
    script = page(INDEX).css("script").map(&:text).join("\n")
    raise "Missing 100 g basis" unless script.include?("100 g produkto")

    menu = script[/const\s+PIZZAS\s*=\s*\[(.*?)\];/m, 1].to_s
    menu.scan(/\{\s*id:'([\w-]+)'([^{}]*)/).filter_map do |id, body|
      next if body.match?(/\boff:\s*true\b/)

      name = body[/\blt:'([^']+)'/, 1]
      data = FIELDS.map { |key| number(body[/\b#{key}:\s*([\d.]+)\b/, 1]) }
      photo = "#{INDEX}assets/#{id}.webp" unless body.include?("noPhoto:true")
      from_reference(name, "#{INDEX}#nut-#{id}", Item::PORTION_NUTRIENTS.zip(data).to_h, image: photo, grams: nil)
    end
  end
end
