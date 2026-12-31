require "rails_helper"

RSpec.describe "Incomplete food labels" do
  it "recovers one unknown nutrient and preserves known zeroes through reweighing and copying" do
    recipe = create(:recipe)
    bread = create(:item, carbohydrate_per_100g: nil, fat_per_100g: 0)
    create(:recipe_item, recipe: recipe, item: bread, grams: 100)
    create(:recipe_item, recipe: recipe, item: create(:item), grams: 100)
    entry = create(:food_log_entry, :for_recipe, recipe: recipe, user: recipe.user, grams: 50)

    expect(entry.nutrition).to include("carbohydrate" => nil, "fat" => 0)
    bread.update!(carbohydrate_per_100g: 3)
    expect(entry.reload.nutrition["carbohydrate"]).to eq(3.825.to_d)
    entry.reload.update!(grams: 100)
    copy = entry.dup
    copy.save!
    expect(copy.reload.nutrition).to include("carbohydrate" => 7.65, "fat" => 0, "calories" => 123.45)
    expect(Users::FoodLogEntries::Serialize.for(entry: entry)[:nutrition]).to include("carbohydrate" => 7.65)
    expect(Nutrition::Calculate.for(source: recipe)[:totals]["carbohydrate"]).to eq(15.3.to_d)
  end
end
