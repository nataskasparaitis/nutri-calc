require "rails_helper"

RSpec.describe "Volume labels" do
  let(:admin) { create(:user, admin: true) }
  let(:drink) { Item.create!(name: "Milk", package_volume_ml: 500, calories_per_100ml: 53, salt_per_100ml: 0) }
  let(:logs) { api_v1_user_food_log_entries_path(admin) }
  let(:payload) { { item_id: drink.id, millilitres: 250, eaten_on: "2026-03-16" } }

  before { post api_v1_session_path, params: { email: admin.email, password: admin.password }, as: :json }

  it "keeps units separate through creation, preview and recipe calculation" do
    post api_v1_items_path, params: { name: "Juice", calories_per_100ml: 42, package_volume_ml: 500 }, as: :json
    expect(response.parsed_body.fetch("item")).to include("calories_per_100ml" => 42, "calories_per_100g" => nil)
    path = "/api/v1/items/#{drink.id}/nutrition"
    get path, params: { millilitres: 250 }
    expect(response.parsed_body.fetch("nutrition")).to include("calories" => 132.5, "salt" => 0, "protein" => nil)
    get path, params: { millilitres: 100, grams: 100 }
    expect(response).to have_http_status(:bad_request)
    get path, params: { grams: 120 }
    expect(response.parsed_body.fetch("nutrition")["calories"]).to be_nil
    drink.update!(package_volume_ml: nil, package_weight_grams: 100)
    expect(Nutrition::Calculate.for(source: drink)[:totals]["calories"]).to be_nil
    drink.update!(package_volume_ml: 500)
    expect(drink.update(calories_per_100g: 50)).to be(false)
    drink.reload.update!(package_weight_grams: 400)
    recipe = create(:recipe, user: admin)
    create(:recipe_item, item: drink, recipe: recipe, grams: 200)
    expect(Nutrition::Calculate.for(source: recipe)[:totals]["calories"]).to eq(132.5)
    expect(ImportRow.new(proposal: { salt_per_100ml: 0 }).details["missing"]).to include("fat_per_100ml")
  end

  it "logs an unlabelled bottle by volume without assuming a density or zero calories" do
    drink.update!(calories_per_100ml: nil, salt_per_100ml: nil)
    post logs, params: payload, as: :json
    expect(response).to have_http_status(:created)
    entry = response.parsed_body.fetch("food_log_entry")
    expect(entry).to include("millilitres" => 250)
    expect(entry.fetch("nutrition").values).to all(be_nil)
    drink.update!(calories_per_100g: 0)
    expect(drink.volume_label?).to be(false)
    drink.update!(calories_per_100g: nil, package_weight_grams: 400)
    expect(drink.volume_label?).to be(false)
  end

  it "edits, reports and copies a volume snapshot without re-reading the label" do
    post logs, params: payload, as: :json
    expect(response).to have_http_status(:created)
    entry = response.parsed_body.fetch("food_log_entry")
    expect(entry).to include("millilitres" => 250)
    expect(entry).not_to have_key("grams")
    drink.update!(calories_per_100ml: 75)
    path = api_v1_user_food_log_entry_path(admin, entry.fetch("id"))
    patch path, params: { millilitres: 150 }, as: :json
    expect(response.parsed_body.dig("food_log_entry", "nutrition", "calories")).to eq(79.5)
    day = Date.new(2026, 3, 17)
    Users::FoodLogEntries::Copy.for(user: admin, user_id: admin.id, id: entry["id"], from: nil, to: day, key: "volume")
    totals = Users::Nutrition::Report.for(user: admin, dates: [ day ])
    expect(totals.fetch(day)[:totals]["calories"]).to eq(79.5)
    patch path, params: { item_id: create(:item).id, grams: 30 }, as: :json
    expect(response.parsed_body.fetch("food_log_entry")).to include("grams" => 30)
  end

  it "rejects mixed measures, unknown volume labels and invalid precision" do
    [ { servings: 1 }, { grams: 5 }, { millilitres: "0.001" } ].each do |attrs|
      post logs, params: payload.merge(attrs), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    post logs, params: payload.merge(item_id: create(:item).id), as: :json
    expect(response).to have_http_status(:bad_request)
    post logs, params: payload.except(:item_id).merge(recipe_id: create(:recipe, user: admin).id), as: :json
    expect(response).to have_http_status(:bad_request)
    expect(FoodLogEntry.new(item: drink, grams: 5, millilitres: 10)).not_to be_valid
  end
end
