require "rails_helper"

RSpec.describe "Extra ingredients for one diary entry" do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let(:bread) { create(:item, calories_per_100g: 200, serving_name: "Slice", serving_grams: 25) }
  let(:cheese) { create(:item, calories_per_100g: 300) }
  let!(:line) { create(:recipe_item, recipe: recipe, item: cheese, grams: 50) }
  let(:path) { "/api/v1/users/#{user.id}/food_log_entries" }
  let(:base) { { recipe_id: recipe.id, eaten_on: "2026-12-30" } }
  let(:version) { Nutrition::RecipeBatch.capture(recipe).details[:version] }
  let(:extra) { { extra_ingredients: { bread.id => bread.ingredient_version }, ingredient_grams: { bread.id => 75 } } }

  before { sign_in_as(user) }

  it "adds slices to a partial batch and preserves their label when copied, edited and removed" do
    get "/api/v1/items/#{bread.id}"
    stamp = json.fetch("item").fetch("ingredient_version")
    post path, params: base.merge(batch_version: version, grams: 50, extra_ingredients: { bread.id => stamp },
      ingredient_servings: { bread.id => { serving_name: "Slice", servings: 2 } }), as: :json
    expect(response).to have_http_status(:created)
    entry = json.fetch("food_log_entry")
    expect(entry.dig("nutrition", "calories")).to eq(125)
    expect(entry.dig("batch", "ingredients").last).to include("extra" => true, "grams" => 50)
    expect(recipe.recipe_items.reload.to_a).to eq([ line ])

    bread.update!(calories_per_100g: 500, serving_grams: 40, deleted_at: Time.current)
    post "#{path}/#{entry["id"]}/duplicate", params: { to: "2026-12-31" }, headers: { "Idempotency-Key" => "copy-extra" }, as: :json
    target = "#{path}/#{json["entry_ids"].sole}"
    patch target, params: { batch_version: entry.dig("batch", "version"), grams: 125,
      ingredient_servings: { bread.id => { serving_name: "Slice", servings: 3 } } }, as: :json
    updated = json.fetch("food_log_entry")
    expect(updated.dig("nutrition", "calories")).to eq(300)
    patch target, params: { batch_version: updated.dig("batch", "version"), ingredient_grams: { bread.id => 0 } }, as: :json
    expect(json.dig("food_log_entry", "batch", "ingredients").sole.fetch("item_id")).to eq(cheese.id)
    expect(json.dig("food_log_entry", "grams")).to eq(50)
    get "#{path}/#{entry["id"]}"
    expect(json.fetch("food_log_entry")).to eq(entry)
  end

  it "adds several foods to a saved entry, using a fraction for liquids with no gram conversion" do
    juice = create(:item, **Item::NUTRIENTS.index_with(nil), calories_per_100ml: 40)
    post path, params: base.merge(grams: 50), as: :json
    target = "#{path}/#{json.dig("food_log_entry", "id")}"
    patch target, params: extra.merge(batch_version: version, batch_fraction: 0.5,
      extra_ingredients: { bread.id => bread.ingredient_version, juice.id => juice.ingredient_version },
      ingredient_millilitres: { juice.id => 100 }), as: :json
    expect(response).to have_http_status(:ok)
    expect(json.dig("food_log_entry", "nutrition", "calories")).to eq(170)
    expect(json.dig("food_log_entry", "batch", "ingredients").last).to include("extra" => true, "millilitres" => 100)
    expect(recipe.recipe_items.count).to eq(1)
  end

  it "keeps the estimate attribution only in the adjusted log" do
    source = { "name" => "Estimated bread", "url" => "https://example.com/bread" }
    bread.update!(nutrition_estimate: source)
    post path, params: base.merge(batch_version: version).merge(extra), as: :json
    expect(json.dig("food_log_entry", "estimated")).to be(true)
    expect(json.dig("food_log_entry", "batch", "ingredients").last.fetch("estimate")).to eq(source)
    expect(Nutrition::RecipeBatch.capture(recipe).details[:version]).to eq(version)
  end

  it "rejects duplicates, missing amounts, malformed versions and incompatible units" do
    [
      extra.merge(extra_ingredients: { cheese.id => cheese.ingredient_version }, ingredient_grams: { cheese.id => 40 }),
      extra.merge(ingredient_grams: { cheese.id => 40 }),
      extra.merge(extra_ingredients: { bread.id => [] }),
      extra.except(:ingredient_grams).merge(ingredient_millilitres: { bread.id => 75 }),
      extra.merge(ingredient_millilitres: { bread.id => 75 })
    ].each do |bad|
      post path, params: base.merge(batch_version: version).merge(bad), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(user.food_log_entries).to be_empty
  end

  it "rejects changed and retired extras without saving the draft" do
    draft = base.merge(batch_version: version).merge(extra)
    bread.update!(calories_per_100g: 120)
    post path, params: draft, as: :json
    expect(response).to have_http_status(:conflict)
    bread.update!(deleted_at: Time.current)
    post path, params: draft, as: :json
    expect(response).to have_http_status(:conflict)
    expect(user.food_log_entries).to be_empty
  end
end
