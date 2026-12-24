# frozen_string_literal: true

class Api::V1::RecipeCostsController < Api::V1::CatalogController
  def index
    estimates = Store.where(enabled: true).order(:id).map { |store| estimate(store) }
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
    respond(estimate(store).details)
  end

  private

  def recipe
    raise Users::Errors::AccessDenied unless food_id(:user_id) == Current.user.id

    @recipe ||= Current.user.recipes.active.includes(:recipe_items).find(food_id(:id))
  end

  def estimate(store)
    Pricing::RecipeCost.new(recipe, store, quote_options.merge(packs: 1), portion: (positive_amount(:grams) if params.key?(:grams)))
  end
end
