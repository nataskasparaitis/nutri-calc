# frozen_string_literal: true

# A weighed batch for pricing. Never mutate the recipe or diary snapshot.
class Pricing::RecipeAmounts < Data.define(:ingredients, :weight, :serving_grams)
  Ingredient = Data.define(:item_id, :name, :grams)

  def self.saved(recipe)
    lines = recipe.recipe_items.map { |line| Ingredient.new(line.item_id, line.item.name, line.grams) }
    new(lines, recipe.cooked_weight_grams || lines.sum(&:grams), recipe.serving_grams)
  end

  def self.from_batch(batch, serving_grams: nil)
    lines = batch.used_ingredients.map do |row|
      Ingredient.new(row.fetch("item_id"), row.fetch("name"), row.fetch("grams").to_d)
    end
    new(lines, batch.weight, serving_grams)
  end
end
