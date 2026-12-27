# frozen_string_literal: true

# A weighed batch for pricing. Never mutate the recipe or diary snapshot.
class Pricing::RecipeAmounts < Data.define(:ingredients, :weight, :serving_grams)
  Ingredient = Data.define(:item_id, :name, :unit, :amount) do
    def size_field
      unit == :millilitres ? :package_volume_ml : :package_weight_grams
    end
  end

  def self.saved(recipe)
    from_batch(Nutrition::RecipeBatch.capture(recipe), serving_grams: recipe.serving_grams)
  end

  def self.from_batch(batch, serving_grams: nil)
    lines = batch.used_ingredients.map do |row|
      unit = row.key?("millilitres") ? :millilitres : :grams
      Ingredient.new(row.fetch("item_id"), row.fetch("name"), unit, row.fetch(unit.to_s).to_d)
    end
    new(lines, batch.weight, serving_grams)
  end
end
