require "rails_helper"

RSpec.describe "Diary nutrition recovery" do
  let(:admin) { create(:user, admin: true) }
  let(:user) { create(:user) }
  let(:day) { Date.new(2026, 12, 30) }
  let(:path) { api_v1_user_food_log_entries_path(user) }
  let(:drink) { Item.create!(name: "Milk", package_volume_ml: 500, calories_per_100ml: 53, salt_per_100ml: 0) }
  let(:bread) { create(:item, serving_name: "Slice", serving_grams: 25, protein_per_100g: nil) }

  it "fills a volume entry after an admin updates its label without changing its basis" do
    log = create(:food_log_entry, user: user, item: drink, grams: nil, millilitres: 250, eaten_on: day)
    sign_in_as(admin)
    patch "/api/v1/items/#{drink.id}", params: { protein_per_100ml: 3.2 }, as: :json
    expect(response).to have_http_status(:ok)
    sign_in_as(user)
    get "#{path}/#{log.id}"
    saved = json.fetch("food_log_entry")
    expect(saved.dig("basis", "totals")).to include("calories" => 53, "protein" => 3.2, "salt" => 0)
    expect(saved["nutrition"]).to include("calories" => 132.5, "protein" => 8, "fat" => nil)
    patch "#{path}/#{log.id}", params: { millilitres: 150 }, as: :json
    expect(json.dig("food_log_entry", "nutrition", "protein")).to eq(4.8)
  end

  it "keeps the original count and serving weight even if the new label changes the serving" do
    sign_in_as(user)
    post path, params: { item_id: bread.id, servings: 2, eaten_on: day }, as: :json
    log = json.fetch("food_log_entry")
    bread.update!(protein_per_100g: 8, serving_grams: 40)
    get "#{path}/#{log["id"]}"
    expect(json["food_log_entry"]).to include("measure" => log.fetch("measure"), "grams" => 50)
    expect(json.dig("food_log_entry", "nutrition", "protein")).to eq(4)
  end

  it "uses the saved batch, including adjustments and extras, until every used label supplies the nutrient" do
    sign_in_as(user)
    recipe = create(:recipe, user: user, cooked_weight_grams: 200)
    line = create(:recipe_item, recipe: recipe, item: bread, grams: 100)
    version = Nutrition::RecipeBatch.capture(recipe).details[:version]
    post path, params: { recipe_id: recipe.id, batch_version: version, eaten_on: day, grams: 50,
      ingredient_servings: { bread.id => { serving_name: "Slice", servings: 2 } },
      extra_ingredients: { drink.id => drink.ingredient_version }, ingredient_millilitres: { drink.id => 100 } }, as: :json
    log = json.fetch("food_log_entry")
    target = "#{path}/#{log.fetch("id")}"
    line.destroy!
    recipe.update!(cooked_weight_grams: 400)
    bread.update!(protein_per_100g: 8, serving_grams: 40)
    get target
    expect(json.dig("food_log_entry", "nutrition", "protein")).to be_nil
    drink.update!(protein_per_100ml: 3.2)
    get target
    saved = json.fetch("food_log_entry")
    expect(saved.dig("nutrition", "protein")).to eq(1.8)
    expect(saved.dig("nutrition", "calories")).to eq(log.dig("nutrition", "calories"))
    expect(saved.dig("batch", "cooked_weight_grams")).to eq(200)
    bread_row, extra = saved.dig("batch", "ingredients")
    expect(bread_row.fetch("measure")).to include("serving_grams" => 25, "servings" => 2)
    expect(extra).to include("extra" => true, "millilitres" => 100, "recovered_nutrients" => [ "protein" ])
    patch target, params: { batch_version: log.dig("batch", "version"), ingredient_grams: { bread.id => 100 } }, as: :json
    expect(response).to have_http_status(:conflict)
    patch target, params: { batch_version: saved.dig("batch", "version"), ingredient_grams: { bread.id => 100 } }, as: :json
    expect(json.dig("food_log_entry", "nutrition", "protein")).to eq(2.8)
  end
end
