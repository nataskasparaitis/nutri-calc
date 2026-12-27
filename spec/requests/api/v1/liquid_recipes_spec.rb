require "rails_helper"

RSpec.describe "Liquid ingredients" do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let(:liquid) do
    create(:item, **Item::NUTRIENTS.index_with(nil), package_volume_ml: 200, calories_per_100ml: 40,
      salt_per_100ml: 0.1, protein_per_100ml: 2)
  end
  let(:root) { "/api/v1/users/#{user.id}" }
  let(:path) { "#{root}/recipes/#{recipe.id}" }
  let(:entries) { "#{root}/food_log_entries" }
  let(:portion) { { recipe_id: recipe.id, eaten_on: Date.current.iso8601, batch_fraction: 0.5 } }
  let(:batch) { Nutrition::RecipeBatch.capture(recipe) }

  before { sign_in_as(user) }

  def add_liquid
    post "#{path}/recipe_items", params: { item_id: liquid.id, millilitres: 150 }, as: :json
    expect(response).to have_http_status(:created)
    expect(json["recipe_item"]).to include("millilitres" => 150)
    expect(json["recipe_item"]).not_to have_key("grams")
    json["recipe_item"]["id"]
  end

  it "changes measures explicitly, preserves ml on copy and never treats ml as g" do
    id = add_liquid
    recipe.update!(visibility: "public")
    get "/api/v1/public_recipes/#{recipe.id}"
    expect(json["recipe"]).to include("weight_grams" => nil)
    expect(json["recipe"]["ingredients"].sole).to include("millilitres" => 150)
    expect(RecipeItem.new(recipe: recipe, millilitres: 5)).not_to be_valid
    get "#{path}/nutrition"
    expect(json).to include("weight_grams" => nil, "per_100g" => nil)
    expect(json.dig("total", "calories")).to eq(60)
    expect(json.dig("batch", "ingredients", 0, "grams_per_ml")).to be_nil
    copy = Users::Recipes::Duplicate.for(user: user, user_id: user.id, id: recipe.id, name: "Another drink")
    expect(copy.recipe_items.sole.millilitres).to eq(150)
    patch "#{path}/recipe_items/#{id}", params: { grams: 10 }, as: :json
    expect(json["recipe_item"]).to include("grams" => 10)
    patch "#{path}/recipe_items/#{id}", params: { millilitres: "50.5" }, as: :json
    expect(json["recipe_item"]).to include("millilitres" => 50.5)
    expect(recipe.recipe_items.sole.grams).to be_nil
    patch "#{path}/recipe_items/#{id}", params: { grams: 10, millilitres: 10 }, as: :json
    expect(response).to have_http_status(:bad_request)
    expect(recipe.recipe_items.build(item: create(:item), grams: 10, millilitres: 1)).not_to be_valid
  end

  it "logs an adjusted half, edits a frozen snapshot and retains fractions when copied" do
    add_liquid
    data = portion.merge(ingredient_millilitres: { liquid.id => 120 }, batch_version: batch.details[:version])
    post entries, params: data, as: :json
    expect(response).to have_http_status(:created)
    entry = user.food_log_entries.sole
    expect(entry.nutrition).to include("calories" => 24, "fat" => nil)
    expect(json["food_log_entry"]).to include("batch_fraction" => 0.5)
    liquid.update!(calories_per_100ml: 99)
    patch "#{entries}/#{entry.id}", params: { batch_fraction: 0.25 }, as: :json
    expect(entry.reload.nutrition["calories"]).to eq(12)
    get "#{entries}/#{entry.id}"
    row = json["food_log_entry"]["batch"]["ingredients"].sole
    expect(row).to include("millilitres" => 120, "per_100ml" => include("calories" => 40))
    Users::FoodLogEntries::Copy.for(user: user, user_id: user.id, id: entry.id, from: Date.current,
      to: Date.tomorrow, key: "liquid-copy")
    expect(user.food_log_entries.order(:id).last.nutrition["calories"]).to eq(12)
    patch "#{entries}/#{entry.id}", params: { grams: 70 }, as: :json
    expect(response).to have_http_status(:bad_request)
  end

  it "requires a measured cooked weight or pack conversion to log by mass" do
    add_liquid
    data = portion.except(:batch_fraction).merge(grams: 75)
    post entries, params: data, as: :json
    expect(response).to have_http_status(:bad_request)
    post entries, params: data.merge(ingredient_millilitres: { liquid.id => 120 },
      batch_version: batch.details[:version]), as: :json
    expect(response).to have_http_status(:bad_request)
    liquid.update!(package_weight_grams: 240)
    converted = Nutrition::RecipeBatch.capture(recipe)
    expect(converted.weight).to eq(180)
    expect(converted.details[:ingredients].sole["grams_per_ml"]).to eq(1.2)
    post entries, params: data, as: :json
    expect(user.food_log_entries.sole.nutrition["calories"]).to eq(25)
    recipe.update!(cooked_weight_grams: 90)
    post entries, params: data, as: :json
    expect(user.food_log_entries.last.nutrition["calories"]).to eq(50)
  end

  it "rejects conflicting units and unknown ingredient ids" do
    add_liquid
    [ { batch_version: batch.details[:version] }, { grams: 1 }, { batch_fraction: 1.1 }, { recipe_id: nil, item_id: liquid.id },
      { ingredient_millilitres: { 0 => 10 } }, { ingredient_millilitres: { liquid.id + 1 => 10 } },
      { ingredient_grams: { liquid.id => 5 } }, { ingredient_millilitres: { liquid.id => 0 } } ].each do |bad|
      data = portion.merge(bad)
      data[:batch_version] = batch.details[:version] if bad.keys.first.to_s.start_with?("ingredient")
      post entries, params: data, as: :json
      expect(response.status).to be_in([ 400, 422 ])
    end
    expect(user.food_log_entries).to be_empty
  end

  it "filters mixed recipes, prices by pack volume and recalculates a changed share" do
    add_liquid
    solid = create(:item, calories_per_100g: 200, package_weight_grams: 100)
    create(:recipe_item, recipe: recipe, item: solid, grams: 30)
    expect(Recipes::NutrientFilter.apply(Recipe.all, "min_calories" => 120)).to include(recipe)
    expect(Recipes::NutrientFilter.apply(Recipe.all, "min_calories" => 121)).not_to include(recipe)
    expect(Recipes::NutrientFilter.apply(Recipe.all, "min_fat" => 0)).not_to include(recipe)
    store = create(:store)
    [ liquid, solid ].each do |item|
      create(:item_price, store_item: create(:store_item, item: item, store: store), price_cents: 200)
    end
    get "#{path}/cost", params: { store_id: store.id, batch_fraction: 0.5 }
    expect(json["total_cents"]).to eq(210)
    expect(json.dig("portion_costs", "cents")).to include("requested" => 105, "per_100g" => nil)
    expect(json["ingredients"].first).to include("millilitres" => 150)
    post "#{path}/cost", params: { store_id: store.id, batch_fraction: 0.25,
      batch_version: batch.details[:version], ingredient_millilitres: { liquid.id => 100 },
      ingredient_grams: { solid.id => 20 } }, as: :json
    expect(json.dig("portion_costs", "cents", "requested")).to eq(35)
    get "#{path}/cost", params: { store_id: store.id, batch_fraction: 0.5, grams: 50 }
    expect(response).to have_http_status(:bad_request)
  end
end
