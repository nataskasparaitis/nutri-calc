# frozen_string_literal: true

class Catalog::BarboraProduct
  NUTRIENTS = { "calories" => :calories_per_100g, "fat" => :fat_per_100g, "protein" => :protein_per_100g,
    "carbohydrates" => :carbohydrate_per_100g, "salt" => :salt_per_100g }.freeze

  def initialize(page, url)
    @page = page
    @url = url
    @data = Retail::BarboraData.new(page)
  end

  def read
    root = @page.at_css('[data-cnstrc-product-detail="true"][data-cnstrc-item-id]')
    raise Retail::Client::Failure unless root

    id = root["data-cnstrc-item-id"]
    row = @data.objects.find { |o| o["id"] == id && o["status"] == "active" && Catalog::BarboraPages.grocery?(o) }
    return unless row && @url == "https://barbora.lt/p/#{row['url']}"

    name = root.css("h1").text.squish
    return unless name.present? && name == row["title"].to_s.squish

    unit = @data.expand(row["comparativeUnit"].to_h)["type"]
    pack = quantity(name, unit, row["netAmount"])
    pack.merge!(Retail::PackWeight.read(name, pack[:package_volume_ml]))
    nutrients = label(row) if unit == "kg" && pack[:package_weight_grams]
    if unit == "l" && pack[:package_volume_ml] && !pack[:package_weight_grams]
      nutrients = Retail::Label.by_volume(label(row))
    end
    {
      source_url: @url, external_id: id, name: name, category: row["categoryPathUrl"],
      barcode: Retail::ProductBarcode.read(row),
      image_url: @data.image(row), price: Retail::BarboraOffer.new(root).read
    }.merge(pack).merge(nutrients.to_h).compact
  end

  private

  def quantity(name, unit, amount)
    size = Retail::Quantity.parse(name.downcase[Retail::ProductKey::PACK])
    key = { "kg" => :package_weight_grams, "l" => :package_volume_ml }[unit]
    return size unless key && amount.is_a?(Numeric) && amount.positive?
    return { key => amount } if size.empty?
    return {} if size[key] && size[key] != amount

    size
  end

  def label(row)
    fields = @data.expand(row["nutrients"].to_h)
    NUTRIENTS.each_with_object({}) do |(key, attr), result|
      next unless fields[key].is_a?(Hash)

      value = @data.expand(fields[key])["value"]
      result[attr] = value if value.is_a?(Numeric)
    end
  end
end
