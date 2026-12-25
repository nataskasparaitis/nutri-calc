# frozen_string_literal: true

class Pricing::RecipeCost
  attr_reader :store

  def self.compare(recipe, stores, options, portion: nil)
    by_item = recipe.recipe_items.index_by(&:item_id)
    offers = Pricing::Market.new(stores, options).offers(by_item.keys) do |listing|
      size = listing.package_weight_grams
      (by_item.fetch(listing.item_id).grams / size).ceil if size
    end
    by_store = offers.group_by { |row| row.dig(:store, :id) }
    stores.map { |store| new(recipe, store, by_store.fetch(store.id, []), portion) }
  end

  def initialize(recipe, store, offers, portion)
    @portion = portion
    @recipe = recipe
    @store = store
    @ingredients = recipe.recipe_items.to_a
    @offers = offers.group_by { |row| row[:item_id] }
  end

  def details
    {
      portion_costs: portions, store: @store.details, missing_item_ids: missing, complete: complete?,
      missing_names: @ingredients.index_by(&:item_id).slice(*missing).transform_values { |line| line.item.name },
      subtotal_cents: subtotal.round, total_cents: (subtotal.round if complete?),
      ingredients: lines.map { |line| line.merge(cost_cents: line[:cost_cents].round) }
    }
  end

  def complete?
    @ingredients.any? && missing.empty?
  end

  def subtotal
    @subtotal ||= lines.sum(0.to_d) { |line| line[:cost_cents] }
  end

  private

  def portions
    weight = @recipe.cooked_weight_grams || @ingredients.sum(&:grams)
    amounts = { per_100g: 100, serving: @recipe.serving_grams, requested: @portion }
    costs = amounts.transform_values do |grams|
      (subtotal * grams / weight).round if grams && complete? && weight.positive?
    end
    { weight_grams: weight.to_f, requested_grams: @portion&.to_f, cents: costs }
  end

  def missing
    @missing ||= @ingredients.map(&:item_id) - lines.pluck(:item_id)
  end

  def lines
    @lines ||= @ingredients.filter_map do |ingredient|
      choices = @offers.fetch(ingredient.item_id, []).map do |offer|
        grams = offer[:listing][:package_weight_grams]
        quote = offer[:quote]
        amount = quote[:total_cents] * ingredient.grams / (grams.to_d * quote[:packs])
        offer.merge(grams: ingredient.grams.to_f, cost_cents: amount)
      end
      choices.min_by { |line| line[:cost_cents] }
    end
  end
end
