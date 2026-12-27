require "rails_helper"

RSpec.describe "Diary ingredient adjustments" do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let(:curd) { create(:item, name: "Varškė", calories_per_100g: 120, protein_per_100g: 17) }
  let(:jam) { create(:item, name: "Aviečių uogienė", calories_per_100g: 250, salt_per_100g: nil) }
  let(:path) { "/api/v1/users/#{user.id}/food_log_entries" }
  let(:nutrition) { "/api/v1/users/#{user.id}/recipes/#{recipe.id}/nutrition" }
  let(:base) { { recipe_id: recipe.id, eaten_on: "2026-03-16", meal: "lunch" } }

  before do
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    create(:recipe_item, recipe: recipe, item: curd, grams: 200)
    create(:recipe_item, recipe: recipe, item: jam, grams: 80)
  end

  def adjust(grams, batch = nil)
    unless batch
      get nutrition
      batch = json.fetch("batch")
    end
    { ingredient_grams: { jam.id => grams }, batch_version: batch.fetch("version") }
  end

  it "logs the adjusted batch without changing the saved recipe or a previous log" do
    post path, params: base.merge(grams: 280), as: :json
    original = json.fetch("food_log_entry")
    expect(original.dig("nutrition", "calories")).to eq(440)
    post path, params: base.merge(adjust(60)), as: :json
    expect(response).to have_http_status(:created)
    log = json.fetch("food_log_entry")
    expect(log).to include("grams" => 260, "meal" => "lunch")
    expect(log["nutrition"]).to include("calories" => 390, "salt" => nil, "protein" => 34)
    expect(log.dig("batch", "ingredients").pluck("grams")).to eq([ 200, 60 ])
    get nutrition
    expect(json.dig("total", "calories")).to eq(440)
    expect(json.dig("batch", "ingredients").pluck("grams")).to eq([ 200, 80 ])
    get "#{path}/#{original["id"]}"
    expect(json.fetch("food_log_entry")).to eq(original)
    get path
    expect(json["food_log_entries"].first).not_to have_key("batch")
    expect(Users::Nutrition::Daily.for(user: user, date: Date.iso8601(base[:eaten_on]))[:nutrition]["calories"][:consumed]).to eq(830)
  end

  it "edits saved amounts against the original labels and preserves them when copied" do
    post path, params: base.merge(grams: 280), as: :json
    log = json.fetch("food_log_entry")
    target = "#{path}/#{log["id"]}"
    jam.update!(calories_per_100g: 20, name: "Changed")
    recipe.recipe_items.destroy_all
    recipe.update!(cooked_weight_grams: 900)
    patch target, params: adjust(60, log["batch"]), as: :json
    expect(response).to have_http_status(:ok)
    updated = json.fetch("food_log_entry")
    expect(updated.dig("batch", "ingredients").last["name"]).to eq("Aviečių uogienė")
    expect(updated["grams"]).to eq(260)
    get path, params: { eaten_on: base[:eaten_on] }
    summary = json.fetch("food_log_entries").sole
    expect(summary.fetch("batch_weight_grams")).to eq(260)
    expect(summary).not_to have_key("batch")
    expect(updated.dig("nutrition", "calories")).to eq(390)
    patch target, params: adjust(30, log["batch"]), as: :json
    expect(response).to have_http_status(:conflict)
    patch target, params: { meal: "snack" }, as: :json
    expect(json.dig("food_log_entry", "batch")).to eq(updated["batch"])
    post "#{target}/duplicate", params: { to: "2026-03-17" }, headers: { "Idempotency-Key" => "portion" }, as: :json
    get "#{path}/#{json["entry_ids"].sole}"
    expect(json.dig("food_log_entry", "batch")).to eq(updated["batch"])
    patch target, params: { grams: 130 }, as: :json
    expect(json.dig("food_log_entry", "nutrition", "calories")).to eq(195)
    patch target, params: adjust("60.50", updated["batch"]), as: :json
    expect(json.dig("food_log_entry", "grams")).to eq(130)
    expect(json.dig("food_log_entry", "batch", "ingredients").last["grams"]).to eq(60.5)
    patch target, params: { recipe_id: nil, item_id: jam.id }, as: :json
    expect(json["food_log_entry"]).not_to have_key("batch")
  end

  it "supports omissions, measured cooked yields and named servings" do
    recipe.update!(cooked_weight_grams: 250, serving_name: "Bowl", serving_grams: 60)
    post path, params: base.merge(adjust(0), servings: 1, cooked_weight_grams: 120), as: :json
    saved = json.fetch("food_log_entry")
    expect(saved).to include("grams" => 60)
    expect(saved["nutrition"]).to include("calories" => 120, "salt" => 0.01)
    expect(saved.dig("batch", "cooked_weight_grams")).to eq(120)
    expect(recipe.reload.cooked_weight_grams).to eq(250)
    post path, params: base.merge(adjust(60), grams: 125), as: :json
    expect(json.dig("food_log_entry", "nutrition", "calories")).to eq(195)
  end

  it "rejects malformed, empty, stale and unrelated adjustments" do
    valid = adjust(60)
    [ nil, {}, [], "60", { curd.id => 0, jam.id => 0 }, { "0" => 1 }, { "1a" => 2 },
      { 999_999_999 => 1 }, { jam.id => -1 }, { jam.id => 100_000 }, { jam.id => 1.333 },
      { jam.id => nil }, { jam.id => { grams: 1 } } ].each do |bad|
      post path, params: base.merge(valid, ingredient_grams: bad), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    post path, params: base.merge(valid, recipe_id: nil, item_id: curd.id, grams: 200), as: :json
    expect(response).to have_http_status(:bad_request)
    post path, params: base.merge(valid, millilitres: 80), as: :json
    expect(response).to have_http_status(:bad_request)
    post path, params: base.merge(valid, recipe_id: create(:recipe).id), as: :json
    expect(response).to have_http_status(:not_found)
    jam.update!(calories_per_100g: 150)
    post path, params: base.merge(valid), as: :json
    expect(response).to have_http_status(:conflict)
    expect(user.food_log_entries).to be_empty
  end

  it "leaves old totals intact if the original ingredient breakdown is unavailable" do
    entry = create(:food_log_entry, :for_recipe, recipe: recipe, user: user, grams: 280)
    entry.update!(nutrition_snapshot: entry.nutrition_snapshot.except("batch"))
    patch "#{path}/#{entry.id}", params: adjust(50), as: :json
    expect(response).to have_http_status(:conflict)
    patch "#{path}/#{entry.id}", params: { grams: 140 }, as: :json
    expect(json.dig("food_log_entry", "nutrition", "calories")).to eq(220)
    patch "#{path}/#{entry.id}", params: adjust(50).merge(recipe_id: create(:recipe, user: user).id), as: :json
    expect(response).to have_http_status(:conflict)
  end
end
