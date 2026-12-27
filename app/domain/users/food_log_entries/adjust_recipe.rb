# frozen_string_literal: true

class Users::FoodLogEntries::AdjustRecipe
  def self.call(entry, attributes)
    return unless attributes.key?(:adjustment)
    raise ActionController::ParameterMissing, :recipe_id unless entry.recipe_id && !entry.item_id && !entry.millilitres

    batch = if entry.new_record?
      Nutrition::RecipeBatch.capture(entry.recipe)
    else
      raise Nutrition::RecipeBatch::Changed if entry.will_save_change_to_recipe_id? || !entry.nutrition_snapshot["batch"]

      Nutrition::RecipeBatch.new(entry.nutrition_snapshot["batch"])
    end
    adjusted = batch.adjusted(attributes.fetch(:adjustment))
    basis = adjusted.basis
    unless entry.batch_fraction || attributes.key?(:grams) || attributes.key?(:servings)
      entry.grams = basis[:weight] if entry.new_record? || entry.grams == batch.weight
    end
    entry.store_nutrition(basis, adjusted)
  end
end
