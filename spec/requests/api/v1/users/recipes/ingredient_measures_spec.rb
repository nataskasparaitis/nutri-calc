require "rails_helper"

RSpec.describe "Recipe ingredient measures" do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user, visibility: "public") }
  let(:bread) do
    create(:item, serving_name: "Slice", serving_grams: 25,
      additional_servings: [ { "name" => "Roll", "grams" => 50 } ])
  end
  let(:path) { api_v1_user_recipe_recipe_items_path(user, recipe) }
  let(:slices) { { serving_name: "Slice", serving_grams: 25, servings: 4 } }

  before do
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  it "changes the measure at equal weight without changing nutrition or adding an ingredient" do
    line = create(:recipe_item, recipe: recipe, item: bread, grams: 100)
    original = Nutrition::RecipeBatch.capture(recipe).basis
    patch "#{path}/#{line.id}", params: slices, as: :json
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch("recipe_item")).to include("measure" => slices.stringify_keys, "grams" => 100)
    expect(recipe.recipe_items.sole.measure).to eq(slices.stringify_keys)
    batch = Nutrition::RecipeBatch.capture(recipe)
    expect(batch.basis).to eq(original)
    expect(batch.details[:ingredients].sole["measure"]).to eq(slices.stringify_keys)

    rolls = { serving_name: "Roll", serving_grams: 50, servings: 2 }
    patch "#{path}/#{line.id}", params: rolls, as: :json
    expect(line.reload.measure).to eq(rolls.stringify_keys)
    expect(line.grams).to eq(100)

    patch "#{path}/#{line.id}", params: { grams: 100 }, as: :json
    expect(response.parsed_body.fetch("recipe_item")).not_to have_key("measure")
    expect(line.reload.measure).to be_nil
  end

  it "keeps the original serving in lists, public recipes and copies after a label change" do
    amount = slices.merge(servings: 1.25)
    post path, params: amount.merge(item_id: bread.id), as: :json
    expect(response).to have_http_status(:created)
    bread.update!(serving_grams: 30)
    get path
    expect(response.parsed_body.fetch("recipe_items").sole).to include("measure" => amount.stringify_keys, "grams" => 31.25)
    get "/api/v1/public_recipes/#{recipe.id}"
    expect(response.parsed_body.dig("recipe", "ingredients").sole).to include("measure" => amount.stringify_keys)
    copy = Users::Recipes::Duplicate.for(user: user, user_id: user.id, id: recipe.id, name: "Toast copy")
    expect(copy.recipe_items.sole.amount).to eq(grams: 31.25, measure: amount.stringify_keys)
  end

  it "does not create ingredients for missing foods or measures" do
    missing_size = create(:item)
    [ missing_size.id, Item.maximum(:id) + 1 ].each do |id|
      post path, params: slices.merge(item_id: id), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(recipe.recipe_items).to be_empty
  end

  it "clears a named measure when switching to an equal number of millilitres" do
    liquid = create(:item, serving_name: "Cup", serving_grams: 100, calories_per_100ml: 25,
      **Item::NUTRIENTS.index_with(nil))
    post path, params: { item_id: liquid.id, servings: 1, serving_name: "Cup", serving_grams: 100 }, as: :json
    line = recipe.recipe_items.sole
    patch "#{path}/#{line.id}", params: { millilitres: 100 }, as: :json
    expect(response).to have_http_status(:ok)
    expect(line.reload.amount).to eq(millilitres: 100)
    expect(line.measure).to be_nil
  end

  it "rejects stale, mixed, missing, oversized or imprecise amounts without overwriting the saved serving" do
    post path, params: slices.merge(item_id: bread.id), as: :json
    line = recipe.recipe_items.sole
    [
      slices.merge(grams: 100), slices.merge(millilitres: 100), slices.merge(serving_name: "Unknown"),
      slices.except(:serving_name), slices.except(:serving_grams), slices.except(:servings),
      slices.merge(serving_grams: 26), slices.merge(servings: 0), slices.merge(servings: 0.001),
      slices.merge(servings: 4000)
    ].each do |invalid|
      patch "#{path}/#{line.id}", params: invalid, as: :json
      expect(response).to have_http_status(:bad_request)
    end
    bread.update!(serving_grams: 25.01)
    patch "#{path}/#{line.id}", params: slices.merge(serving_grams: 25.01, servings: 0.5), as: :json
    expect(response).to have_http_status(:bad_request)
    expect(line.reload.amount).to eq(grams: 100, measure: slices.stringify_keys)
  end
end
