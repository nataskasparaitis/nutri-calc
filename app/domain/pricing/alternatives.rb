# frozen_string_literal: true

class Pricing::Alternatives
  def initialize(group, market)
    @group = group
    @market = market
  end

  def call(filters)
    foods = candidates(filters).index_by(&:item_id)
    offers = @market.offers(foods.keys).filter_map do |offer|
      entry = foods.fetch(offer[:item_id])
      value = unit_price(offer)
      next unless value
      next if filters[:maximum_price] && value > filters[:maximum_price]
      next if filters[:discounts_only] == "true" && offer[:quote][:savings_cents].to_i.zero?

      if filters[:protein_cost]
        protein = entry.item.protein_per_100g
        next unless @group.unit == "kg" && protein && protein.positive?

        # A kilogram contains 10 times the grams of protein stated per 100 g.
        value = value * 10 / protein
        offer[:eur_per_100g_protein] = value.round(2).to_f
      end

      offer.merge(brand: entry.brand, name: entry.item.name, protein_per_100g: entry.item.protein_per_100g, rank: value)
    end
    offers.sort_by! { |row| [ row[:rank], row[:listing]["id"] ] }
    offers.each { |row| row.delete(:rank) }
  end

  private

  def candidates(filters)
    scope = @group.alternatives.joins(:item).includes(:item).merge(Item.active)
    scope = scope.where(brand: filters[:brand]) if filters[:brand]
    scope = scope.where("items.protein_per_100g >= ?", filters[:minimum_protein]) if filters[:minimum_protein]
    scope
  end

  def unit_price(offer)
    field = AlternativeGroup::UNITS.fetch(@group.unit)
    quantity = offer[:listing][field]
    return unless quantity

    factor = @group.unit == "piece" ? 1 : 1000
    quote = offer[:quote]
    quote[:total_cents].to_d * factor / (100 * quantity.to_d * quote[:packs])
  end
end
