# frozen_string_literal: true

class Api::V1::RecipeCostsController < Api::V1::CatalogController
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
