# frozen_string_literal: true

class Menus::Source
  attr_reader :skipped

  def initialize(client = Retail::Client.new(self))
    @client = client
    @skipped = []
  end

  def allowed?(url)
    self.class::URL.match?(url)
  end

  private

  def page(url)
    @client.get(url)
  end

  def skip(url, reason)
    skipped << { url: url, reason: reason }
    nil
  end

  def number(text)
    value = text.to_s.gsub(/[[:space:]]/, "").tr(",", ".")
    BigDecimal(value) if value.match?(/\A\d+(?:\.\d+)?\z/)
  end

  def portion(name, url, nutrients, image: nil, grams: nil, ml: nil, note: nil)
    return skip(url, "Incomplete portion for #{name}") if name.blank? || (note.blank? && Item::PORTION_NUTRIENTS.any? { |key| nutrients[key].nil? })

    restaurant = self.class::NAME
    {
      restaurant: restaurant, category: "restaurants", name: "#{restaurant} · #{name.squish}",
      menu_url: url, menu_note: note, image_url: image, package_weight_grams: grams&.to_f, package_volume_ml: ml&.to_f,
      nutrition_source: { "status" => "imported", "unit" => "portion", "url" => url }
    }.merge(nutrients)
  end
end
