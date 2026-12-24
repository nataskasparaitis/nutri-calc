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

  it "distinguishes an empty cooked batch from a measured zero" do
    recipe = create(:recipe, cooked_weight_grams: 500)
    entry = create(:food_log_entry, :for_recipe, recipe: recipe, user: recipe.user, grams: 250)
    expect(entry.nutrition.values).to all(be_nil)
    day = Users::Nutrition::Daily.for(user: recipe.user, date: entry.eaten_on)
    expect(day[:unknown_entries]).to eq(1)
    expect(day[:missing_counts].values).to all(eq(1))

    create(:recipe_item, recipe: recipe, item: create(:item, salt_per_100g: 0))
    expect(Nutrition::Calculate.for(source: recipe)[:totals]["salt"]).to eq(0)
    export = Users::Export.for(user: recipe.user)
    expect(export[:food_log_entries].sole[:nutrition]["salt"]).to be_nil
  end
end
