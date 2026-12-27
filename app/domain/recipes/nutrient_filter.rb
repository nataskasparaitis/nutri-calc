# frozen_string_literal: true

class Recipes::NutrientFilter
  def self.apply(scope, params)
    ingredients = RecipeItem.joins(:item).group(:recipe_id)
    Nutrition::Calculate::NUTRIENTS.each do |name|
      low = bound(params, "min_#{name}")
      high = bound(params, "max_#{name}")
      next unless low || high
      raise ActionController::ParameterMissing, name if low && high && low > high

      # The column comes only from the fixed nutrient list. A single missing
      # value makes the total unknown, just as on the recipe detail endpoint.
      column = "CASE WHEN recipe_items.millilitres IS NOT NULL THEN items.#{name}_per_100ml " \
        "ELSE COALESCE(items.#{name}_per_100g, items.#{name}_per_100ml * items.package_volume_ml / " \
        "NULLIF(items.package_weight_grams, 0)) END"
      total = "SUM((#{column}) * COALESCE(recipe_items.grams, recipe_items.millilitres)) / 100"
      ingredients = ingredients.having("COUNT(#{column}) = COUNT(*)")
      ingredients = ingredients.having("#{total} >= ?", low) if low
      ingredients = ingredients.having("#{total} <= ?", high) if high
    end
    return scope if ingredients.having_clause.empty?

    scope.where(id: ingredients.select(:recipe_id))
  end

  def self.bound(params, key)
    return unless params.key?(key)

    value = params[key].to_s
    raise ActionController::ParameterMissing, key unless value.match?(/\A\d{1,9}(?:\.\d{1,2})?\z/)

    value.to_d
  end
end
