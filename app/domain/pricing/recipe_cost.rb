# frozen_string_literal: true

class Pricing::RecipeCost
  attr_reader :store

  def self.compare(batch, stores, options, portion: nil, fraction: nil)
    by_item = batch.ingredients.index_by(&:item_id)
    offers = Pricing::Market.new(stores, options).offers(by_item.keys) do |listing|
      ingredient = by_item.fetch(listing.item_id)
      size = listing[ingredient.size_field]
      (ingredient.amount / size).ceil if size
    end
    by_store = offers.group_by { |row| row.dig(:store, :id) }
    stores.map { |store| new(batch, store, by_store.fetch(store.id, []), portion, fraction) }
  end

  def initialize(batch, store, offers, portion, fraction)
    @fraction = fraction
    @portion = portion
    @batch = batch
    @store = store
    @ingredients = batch.ingredients
    @offers = offers.group_by { |row| row[:item_id] }
  end

  def details
    {
      portion_costs: portions, store: @store.details, missing_item_ids: missing, complete: complete?,
      missing_names: @ingredients.index_by(&:item_id).slice(*missing).transform_values(&:name),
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
    weight = @batch.weight
    amounts = { per_100g: 100, serving: @batch.serving_grams, requested: @portion }
    costs = amounts.transform_values do |grams|
      (subtotal * grams / weight).round if grams && complete? && weight&.positive?
    end
    costs[:requested] = (subtotal * @fraction).round if @fraction && complete?
    { weight_grams: weight&.to_f, **(@fraction ? { requested_fraction: @fraction.to_f } : {}), requested_grams: @portion&.to_f, cents: costs }
  end

  def missing
    @missing ||= @ingredients.map(&:item_id) - lines.pluck(:item_id)
  end

  def lines
    @lines ||= @ingredients.filter_map do |ingredient|
      choices = @offers.fetch(ingredient.item_id, []).map do |offer|
        size = offer[:listing][ingredient.size_field]
        quote = offer[:quote]
        amount = quote[:total_cents] * ingredient.amount / (size.to_d * quote[:packs])
        offer.merge(ingredient.unit => ingredient.amount.to_f, cost_cents: amount)
      end
      choices.min_by { |line| line[:cost_cents] }
    end
  end
end
