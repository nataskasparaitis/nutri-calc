require "rails_helper"

RSpec.describe "Api::V1::Users::Servings" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  let(:path) { "#{root}/food_log_entries" }
  let(:attributes) { { eaten_on: "2026-03-16", servings: 1.5, meal: "lunch" } }

  it "converts named servings once and keeps grams after label changes" do
    user.update!(admin: true)
    item.update!(creator: user)
    log_in
    patch api_v1_item_path(item), params: { serving_name: "egg", serving_grams: 60 }, as: :json
    expect(response.parsed_body.dig("item", "serving_name")).to eq("egg")
    post path, params: attributes.merge(item_id: item.id), as: :json
    expect(response.parsed_body.fetch("food_log_entry")).to include("meal" => "lunch", "grams" => 90)
    entry = user.food_log_entries.sole
    item.reload.update!(serving_grams: 55)
    patch "#{path}/#{entry.id}", params: { meal: "snack" }, as: :json
    expect(entry.reload.grams).to eq(90)
    patch "#{path}/#{entry.id}", params: { servings: 2 }, as: :json
    expect(entry.reload.grams).to eq(110)
    patch api_v1_item_path(item), params: { serving_name: nil, serving_grams: nil }, as: :json
    expect(item.reload.serving_grams).to be_nil
    expect(entry.reload.grams).to eq(110)
  end

  it "accepts a recipe serving" do
    log_in
    post "#{root}/recipes", params: { name: "Pie", serving_name: "slice", serving_grams: 70 }, as: :json
    post path, params: attributes.merge(recipe_id: user.recipes.sole.id), as: :json
    expect(response.parsed_body.dig("food_log_entry", "grams")).to eq(105)
    recipe = user.recipes.sole
    patch "#{root}/recipes/#{recipe.id}", params: { serving_name: nil, serving_grams: nil }, as: :json
    expect(recipe.reload.serving_name).to be_nil
  end

  it "requires a defined serving, exactly one amount and a known meal" do
    log_in
    post path, params: attributes.merge(item_id: item.id), as: :json
    expect(response).to have_http_status(:bad_request)
    item.update!(serving_grams: 50, serving_name: "bar")
    [ {}, { item_id: item.id, grams: 20 }, { item_id: item.id, meal: "random" } ].each do |change|
      expect { post path, params: attributes.merge(change), as: :json }.not_to change(FoodLogEntry, :count)
      expect(response).to have_http_status(:bad_request)
    end
  end
end
