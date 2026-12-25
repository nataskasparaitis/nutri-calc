# frozen_string_literal: true

class Api::V1::RecipeCostsController < Api::V1::CatalogController
  def index
    estimates = compare(Store.where(enabled: true).order(:id).to_a)
    complete, incomplete = estimates.partition(&:complete?)
    ranked = complete.sort_by { |cost| [ cost.subtotal, cost.store.id ] }
    lowest = ranked.take_while { |cost| cost.subtotal == ranked.first.subtotal }
    respond({
      basis: "ingredients_used", cheapest_store_ids: lowest.map { |cost| cost.store.id },
      ranked: ranked.map(&:details), incomplete: incomplete.map(&:details)
    })
  end

  def show
    store = Store.where(enabled: true).find(food_id(:store_id))
    respond(compare([ store ]).sole.details)
  end

  private

  def recipe
    raise Users::Errors::AccessDenied unless food_id(:user_id) == Current.user.id

    @recipe ||= Current.user.recipes.active.includes(recipe_items: :item).find(food_id(:id))
  end

  def compare(stores)
    Pricing::RecipeCost.compare(recipe, stores, quote_options, portion: (positive_amount(:grams) if params.key?(:grams)))
  end
end
