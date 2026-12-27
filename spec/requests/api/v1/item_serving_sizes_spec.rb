require "rails_helper"

RSpec.describe "Food serving sizes" do
  let(:admin) { create(:user, :admin) }
  let(:user) { create(:user) }
  let(:items) { "/api/v1/items" }
  let(:logs) { "/api/v1/users/#{user.id}/food_log_entries" }
  let(:sizes) { [ { name: "Tomato", grams: 120 }, { name: "Slice", grams: 20.5 } ] }
  let(:item) { create(:item, serving_name: "Tomato", serving_grams: 120) }

  before { sign_in_as(admin) }

  it "saves named choices and freezes the whole set for later count and measure changes" do
    post items, params: { name: "Test tomatoes", serving_sizes: sizes, calories_per_100g: 20 }, as: :json
    expect(response).to have_http_status(:created)
    food = json.fetch("item")
    expect(food).to include("serving_name" => "Tomato", "serving_grams" => 120, "serving_sizes" => sizes.as_json)
    sign_in_as(user)
    post logs, params: { item_id: food["id"], servings: 2, serving_name: "Slice", eaten_on: "2026-03-16" }, as: :json
    entry = json.fetch("food_log_entry")
    expect(entry["grams"]).to eq(41)
    expect(entry.dig("nutrition", "calories")).to eq(8.2)
    expect(entry["measure"]).to include("serving_name" => "Slice", "serving_grams" => 20.5, "servings" => 2)
    path = "#{logs}/#{entry["id"]}"
    sign_in_as(admin)
    patch "#{items}/#{food["id"]}", params: { serving_sizes: [ { name: "Slice", grams: 10 } ] }, as: :json
    expect(json["item"]).to include("serving_grams" => 10)
    sign_in_as(user)
    patch path, params: { servings: 1.5, serving_name: "Slice" }, as: :json
    expect(json.dig("food_log_entry", "grams")).to eq(30.75)
    patch path, params: { servings: 1.5, serving_name: "Tomato" }, as: :json
    expect(json.dig("food_log_entry", "grams")).to eq(180)
    patch path, params: { servings: 1 }, as: :json
    expect(json.dig("food_log_entry", "grams")).to eq(120)
  end

  it "upgrades a single size, preserves it on unrelated edits and lets an admin clear the list" do
    path = "#{items}/#{item.id}"
    patch path, params: { serving_sizes: sizes }, as: :json
    expect(json.dig("item", "serving_sizes")).to eq(sizes.as_json)
    patch path, params: { name: "Garden tomatoes" }, as: :json
    expect(json.dig("item", "serving_sizes")).to eq(sizes.as_json)
    sign_in_as(user)
    post logs, params: { item_id: item.id, servings: 2, eaten_on: "2026-03-16" }, as: :json
    expect(json.dig("food_log_entry", "grams")).to eq(240)
    patch path, params: { serving_sizes: [] }, as: :json
    expect(response).to have_http_status(:forbidden)
    sign_in_as(admin)
    patch path, params: { serving_sizes: [] }, as: :json
    expect(response).to have_http_status(:ok)
    expect(item.reload.attributes.values_at("serving_name", "serving_grams", "additional_servings")).to all(be_nil)
  end

  it "rejects mixed formats, invalid rows, imprecise weights and ambiguous names atomically" do
    invalid = [ nil, "Slice", [ "Slice" ], [ { name: 7, grams: 5 } ], [ { name: " ", grams: 5 } ],
      [ { name: "a" * 61, grams: 40 } ], [ { name: "Half" } ], [ { name: "Half", grams: 0 } ],
      [ { name: "Slice", grams: "1.555" } ], [ *sizes, { name: " slice ", grams: 8 } ] ]
    invalid.each do |value|
      patch "#{items}/#{item.id}", params: { serving_sizes: value }, as: :json
      expect(response).to have_http_status(:bad_request)
    end
    patch "#{items}/#{item.id}", params: { serving_sizes: sizes, serving_grams: 15 }, as: :json
    expect(response).to have_http_status(:bad_request)
    expect(item.reload.serving_grams).to eq(120)
    expect(item.additional_servings).to be_nil
  end

  it "does not accept an unknown or unpaired serving choice" do
    sign_in_as(user)
    [ { servings: 1, serving_name: "Other" }, { serving_name: "Tomato", grams: 2 } ].each do |change|
      post logs, params: change.merge(item_id: item.id, eaten_on: "2026-03-16"), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(user.food_log_entries).to be_empty
  end
end
