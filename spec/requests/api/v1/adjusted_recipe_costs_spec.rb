require "rails_helper"

RSpec.describe "Adjusted recipe estimates" do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user, serving_name: "Bowl", serving_grams: 100) }
  let(:store) { create(:store) }
  let(:curd) { create(:item, name: "Varškė") }
  let(:jam) { create(:item, name: "Aviečių uogienė") }
  let(:path) { "/api/v1/users/#{user.id}/recipes/#{recipe.id}/cost" }
  let(:version) { Nutrition::RecipeBatch.capture(recipe).details[:version] }
  let(:weights) { { jam.id => 60 } }
  let(:preview) { { store_id: store.id, grams: 130, batch_version: version, ingredient_grams: weights } }

  def price(shop, food, size, cents, **offer)
    listing = create(:store_item, item: food, store: shop, package_weight_grams: size)
    create(:item_price, store_item: listing, price_cents: cents, **offer)
  end

  before do
    sign_in_as(user)
    create(:recipe_item, recipe: recipe, item: curd, grams: 200)
    create(:recipe_item, recipe: recipe, item: jam, grams: 80)
    price(store, curd, 200, 100)
    price(store, jam, 300, 240)
  end

  it "includes a one-off ingredient in the quote without adding it to the recipe" do
    oats = create(:item)
    price(store, oats, 500, 300)
    post path, params: preview.merge(grams: 150, extra_ingredients: { oats.id => oats.ingredient_version },
      ingredient_grams: weights.merge(oats.id => 40)), as: :json
    expect(response).to have_http_status(:ok)
    expect(json["total_cents"]).to eq(172)
    expect(json.dig("portion_costs", "cents", "requested")).to eq(86)
    expect(recipe.recipe_items.count).to eq(2)
    expect(user.food_log_entries).to be_empty
  end

  it "prices a serving count using its batch weight" do
    jam.update!(serving_name: "Spoon", serving_grams: 20)
    servings = { jam.id => { serving_name: "Spoon", servings: 3 } }
    post path, params: preview.except(:ingredient_grams).merge(ingredient_servings: servings), as: :json
    expect(response).to have_http_status(:ok)
    expect(json["ingredients"].last).to include("grams" => 60, "cost_cents" => 48)
    expect(json.dig("portion_costs", "cents", "requested")).to eq(74)
  end

  it "prices the changed ingredients and weighed portion without saving the draft" do
    post path, params: preview, as: :json
    expect(response).to have_http_status(:ok)
    expect(json["ingredients"].pluck("grams", "cost_cents")).to eq([ [ 200, 100 ], [ 60, 48 ] ])
    expect(json["total_cents"]).to eq(148)
    expect(json["portion_costs"]).to include("weight_grams" => 260,
      "cents" => { "per_100g" => 57, "requested" => 74, "serving" => 57 })
    expect(user.food_log_entries).to be_empty
    get path, params: { store_id: store.id }
    expect(json["total_cents"]).to eq(164)
    expect(json.dig("portion_costs", "weight_grams")).to eq(280)
  end

  it "rechecks the cheapest store and ignores missing offers for zero-weight ingredients" do
    other = create(:store)
    partial = create(:store)
    price(other, curd, 200, 135)
    price(other, jam, 300, 90)
    price(partial, curd, 200, 75)
    get "#{path}s"
    expect(json["cheapest_store_ids"]).to eq([ other.id ])
    post "#{path}s", params: preview.except(:store_id), as: :json
    expect(json["cheapest_store_ids"]).to eq([ store.id ])
    expect(json["ranked"].pluck("total_cents")).to eq([ 148, 153 ])
    incomplete = json["incomplete"].find { |row| row.dig("store", "id") == partial.id }
    expect(incomplete["missing_item_ids"]).to eq([ jam.id ])
    expect(incomplete.dig("portion_costs", "cents", "requested")).to be_nil
    post "#{path}s", params: preview.merge(ingredient_grams: { jam.id => 0 }), as: :json
    expect(json["cheapest_store_ids"]).to eq([ partial.id ])
    expect(json["ranked"].first["ingredients"].sole["item_id"]).to eq(curd.id)
  end

  it "checks pack thresholds, card eligibility and cooked weight on the new amounts" do
    deal = create(:store)
    price(deal, curd, 200, 100, buy: 2, pay: 1, loyalty: "rimi")
    data = preview.merge(store_id: deal.id, cooked_weight_grams: 250, grams: 125,
      ingredient_grams: { curd.id => "200.01", jam.id => 0 })
    post path, params: data, as: :json
    expect(json["total_cents"]).to eq(100)
    post path, params: data.merge(cards: "rimi"), as: :json
    expect(json.dig("ingredients", 0, "quote")).to include("packs" => 2, "promotion" => true)
    expect(json["total_cents"]).to eq(50)
    expect(json.dig("portion_costs", "cents", "requested")).to eq(25)
    post path, params: data.merge(cards: "rimi", ingredient_grams: { jam.id => 0 }), as: :json
    expect(json.dig("ingredients", 0, "quote")).to include("packs" => 1, "promotion" => false)
    expect(json["total_cents"]).to eq(100)
  end

  it "uses the diary snapshot after recipe edits and never modifies that entry" do
    entry = create(:food_log_entry, :for_recipe, recipe: recipe, user: user, grams: 280)
    data = preview.merge(food_log_entry_id: entry.id)
    snapshot = entry.nutrition_snapshot
    recipe.recipe_items.destroy_all
    recipe.update!(deleted_at: Time.current)
    post path, params: data, as: :json
    expect(json["total_cents"]).to eq(148)
    expect(json.dig("portion_costs", "cents")).to include("requested" => 74, "serving" => nil)
    expect(entry.reload.nutrition_snapshot).to eq(snapshot)
    post "#{path}s", params: data.merge(batch_version: "old"), as: :json
    expect(response).to have_http_status(:conflict)
    entry.update!(nutrition_snapshot: snapshot.except("batch"))
    post path, params: data, as: :json
    expect(response).to have_http_status(:conflict)
  end

  it "rejects stale batches, unrelated IDs and invalid amounts on both endpoints" do
    [ path, "#{path}s" ].each do |url|
      [ { jam.id => -1 }, { jam.id => "0.001" }, { jam.id => 0, curd.id => 0 }, { create(:item).id => 20 } ].each do |bad|
        post url, params: preview.merge(ingredient_grams: bad), as: :json
        expect(response).to have_http_status(:bad_request)
      end
      post url, params: preview.merge(batch_version: "old"), as: :json
      expect(response).to have_http_status(:conflict)
      post url, params: preview.merge(food_log_entry_id: create(:food_log_entry).id), as: :json
      expect(response).to have_http_status(:not_found)
    end
    sign_in_as(create(:user))
    post path, params: preview, as: :json
    expect(response).to have_http_status(:forbidden)
  end
end
