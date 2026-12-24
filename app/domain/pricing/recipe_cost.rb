# frozen_string_literal: true

class Pricing::RecipeCost
  def initialize(recipe, store, options)
    @recipe = recipe
    @store = store
    @ingredients = recipe.recipe_items.to_a
    @offers = Pricing::Market.new([ store ], options).offers(@ingredients.map(&:item_id)).group_by { |row| row[:item_id] }
  end

  def details
    {
      store: @store.details, missing_item_ids: missing, complete: complete?,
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

  def missing
    @missing ||= @ingredients.map(&:item_id) - lines.pluck(:item_id)
  end

  def lines
    @lines ||= @ingredients.filter_map do |ingredient|
      choices = @offers.fetch(ingredient.item_id, []).filter_map do |offer|
        grams = offer[:listing][:package_weight_grams]
        next unless grams

        amount = offer[:quote][:total_cents] * ingredient.grams / grams.to_d
        offer.merge(grams: ingredient.grams.to_f, cost_cents: amount)
      end
      choices.min_by { |line| line[:cost_cents] }
    end
  end
end
