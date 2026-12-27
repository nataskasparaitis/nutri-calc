# frozen_string_literal: true

class Api::V1::RecipeCostsController < Api::V1::CatalogController
  include RecipeAdjustments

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

  def compare(stores)
    raise Users::Errors::AccessDenied unless food_id(:user_id) == Current.user.id

    portion = positive_amount(:grams) if params.key?(:grams)
    fraction = positive_amount(:batch_fraction) if params.key?(:batch_fraction)
    raise ActionController::ParameterMissing, :batch_fraction if fraction && (portion || fraction > 1)

    Pricing::RecipeCost.compare(amounts, stores, quote_options, portion: portion, fraction: fraction)
  end

  def amounts
    if params.key?(:food_log_entry_id)
      entry = Current.user.food_log_entries.find_by!(id: food_id(:food_log_entry_id), recipe_id: food_id(:id))
      snapshot = entry.nutrition_snapshot["batch"]
      raise Nutrition::RecipeBatch::Changed unless snapshot

      # A logged meal only retains its own measured yield and portion grams.
      batch = Nutrition::RecipeBatch.new(snapshot)
      return Pricing::RecipeAmounts.from_batch(batch.adjusted(adjustment))
    end

    recipes = Current.user.recipes.active
    if request.post? || adjustment_requested?
      recipe = recipes.find(food_id(:id))
      batch = Nutrition::RecipeBatch.capture(recipe).adjusted(adjustment)
      Pricing::RecipeAmounts.from_batch(batch, serving_grams: recipe.serving_grams)
    else
      Pricing::RecipeAmounts.saved(recipes.find(food_id(:id)))
    end
  end
end
