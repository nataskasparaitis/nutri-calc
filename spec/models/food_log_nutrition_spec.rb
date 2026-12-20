require "rails_helper"

RSpec.describe FoodLogEntry, "nutrition snapshots" do
  it "uses the original label after edits, even when reweighing" do
    entry = create(:food_log_entry, grams: 100)
    entry.item.update!(calories_per_100g: 200)
    entry.update!(grams: 200)
    expect(entry.reload.nutrition["calories"]).to eq(246.9)
    entry.update!(item: create(:item, calories_per_100g: 300))
    expect(entry.reload.nutrition["calories"]).to eq(600)
  end

  it "captures ingredient totals and cooked weight, then refreshes when replacing the recipe" do
    recipe = create(:recipe, cooked_weight_grams: 150)
    ingredient = create(:recipe_item, recipe: recipe, grams: 300)
    entry = create(:food_log_entry, :for_recipe, recipe: recipe, user: recipe.user, grams: 50)
    ingredient.destroy!
    recipe.update!(cooked_weight_grams: nil)
    expect(entry.reload.nutrition["calories"]).to eq(123.45)
    entry.update!(recipe: create(:recipe, user: recipe.user))
    expect(entry.reload.nutrition).to be_nil
  end
end
