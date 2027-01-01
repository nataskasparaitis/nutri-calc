# frozen_string_literal: true

# A reviewed alias binds an exact menu variant and pack size to a local shop listing.
# Never use fuzzy search, a restaurant name alone, or a similarly named flavour.
class Menus::RetailMatch
  BARBORA = "https://barbora.lt/p"
  IKI = "https://www.lastmile.lt/chain/IKI/product"
  LISTINGS = {
    "Fresh Post · Greipfruto skonio gėrimas Bundaberg, 375 ml." => [ 375, "#{BARBORA}/gerimas-bundaberg-greipfrutu-skonio-375-ml" ],
    "Fresh Post · Tradicinio skonio gėrimas Bundaberg, 375 ml." => [ 375, "#{BARBORA}/tradicinis-gazuotas-gerimas-bundaberg-375-ml" ],
    "Fresh Post · Raud. apelsinų skonio gėrimas Bundaberg, 375 ml." => [ 375, "#{BARBORA}/gazuotas-gerimas-bundaberg-raudonuju-apelsinu-skonio-375-ml" ],
    "KFC · Nealkoholinis alus GO Wheat 0,5% (0,5 l)" => [ 500, "#{IKI}/Nealkoholinis-kvietinis-alus-GO-WHEAT-05percent-500-ml-231230" ],
    "KFC · Nealkoholinis alaus kokteilis Utenos Radler Mango 0,0% (0,5 l)" => [ 500, "#{IKI}/Nealkoholinis-alaus-kokteilis-UTENOS-RADLER-MANGO-0percent-500-ml-260357" ],
    "KFC · Alaus kokteilis GARAGE HARDCORE Orange 6% (0,5 l)" => [ 500, "#{IKI}/Alaus-kokteilis-GARAGE-HARD-ORANGE-6percent-500-ml-288372" ],
    "Dodo Pizza · Fuzetea Peach 0,5 l" => [ 500, "#{IKI}/Negazuotas-persiku-skonio-gaivusis-arbatos-gerimas-FUZETEA-500-ml-245694" ]
  }.freeze

  # Label values per 100 ml or 100 g, in Item::PORTION_NUTRIENTS order.
  BOTTLES = {
    "Fresh Post · Pasiflorų skonio gėrimas Bundaberg, 375 ml." =>
      [ 375, "https://intermarket.lt/gaivusis-gazuotas-pasifloru-gerimas-bundaberg-375-ml", [ 47, 0, 11.5, 0, 0.02 ] ],
    "Fresh Post · Imbierų skonio gėrimas Bundaberg, 375 ml." =>
      [ 375, "https://wolt.com/lt/ltu/vilnius/venue/rokiskio-mesine/bundaberg-imbieru-skonio-limonadas-itemid-667529ca31ac8393fb5c2117", [ 44, 0, 10.7, 0, 0.03 ] ]
  }.freeze
  PACKS = {
    "4779050812128" => [ 180, "https://prodstock.com/product/macadamia-nut-farm-macadamia-nut-butter-smooth-180-g-6-3-oz/",
      [ 718, 7.8, 12.6, 70.7, 0 ] ]
  }.freeze

  def self.fill(row)
    return row if row.slice(*Item::PORTION_NUTRIENTS, *Item::LABEL_FIELDS).compact.any?

    new(row).fill
  end

  def initialize(row)
    @row = row
  end

  def fill
    name = @row[:name]
    code = @row.dig(:nutrition_source, "ean")
    if code
      from_barcode(code)
    elsif LISTINGS.key?(name)
      size, url = LISTINGS.fetch(name)
      matches = StoreItem.confirmed.where(source_url: url).distinct.limit(2).pluck(:item_id)
      return @row unless matches.one?

      from_item(Item.active.find_by(id: matches.first), :package_volume_ml, size, url)
    elsif BOTTLES.key?(name)
      scaled(:package_volume_ml, *BOTTLES.fetch(name))
    else
      @row
    end
  end

  private

  def from_barcode(code)
    return @row unless Items::Barcode.valid?(code)

    item = Item.active.find_by(restaurant: nil, gtin: code.rjust(14, "0"))
    return from_item(item, :package_weight_grams, @row[:package_weight_grams], @row[:menu_url]) if item

    return @row unless PACKS.key?(code) && PACKS.fetch(code).first == @row[:package_weight_grams]

    scaled(:package_weight_grams, *PACKS.fetch(code))
  end

  def from_item(item, field, size, url)
    return @row unless item && size && item[field] == size && item.restaurant.nil? && !item.nutrition_estimate?
    return @row unless item.volume_label? == (field == :package_volume_ml)

    basis = item.volume_label? ? Nutrition::Calculate.volume(item) : Nutrition::Calculate.for(source: item)
    values = basis.fetch(:totals).values_at("calories", "protein", "carbohydrate", "fat", "salt")
    return @row if values.any?(&:nil?) || values[1, 3].sum > 100

    scaled(field, size, url, values, item.id)
  end

  def scaled(field, size, url, values, item_id = nil)
    return @row if @row[field] && @row[field] != size

    panel = Item::PORTION_NUTRIENTS.zip(values.map { |n| (n.to_d * size.to_d / 100).round(2) }).to_h
    source = @row.fetch(:nutrition_source).merge("label_url" => url, "grocery_id" => item_id).compact
    @row.merge(panel).merge(field => size, nutrition_source: source, menu_note: "Based on the packaged product’s nutrition label.")
  end
end
