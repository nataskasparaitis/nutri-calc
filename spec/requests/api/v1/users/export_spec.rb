require "rails_helper"

RSpec.describe "Api::V1::Users::Export" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  it "downloads only the owner's data with ingredients and historical nutrition" do
    user.update!(nutrition_goals: { calories: 2000 })
    item.update!(creator: user)
    recipe = create(:recipe, user: user)
    create(:recipe_item, recipe: recipe, item: item)
    entry = create(:food_log_entry, user: user, item: item)
    user.favorite_items.create!(item: item)
    user.favorite_recipes.create!(recipe: recipe)
    user.weight_entries.create!(measured_on: Date.current, kilograms: 72)
    other = create(:food_log_entry).user
    create(:recipe, user: other)
    log_in
    get "#{root}/export"
    expect(response).to have_http_status(:ok)
    expect(response.headers["Content-Disposition"]).to include("attachment", "nutri-calc.json")
    expect(response.headers["Cache-Control"]).to include("no-store")
    expect(response.body).not_to match(/password|sessions|token/)
    expect(response.body).not_to include(other.email)
    data = response.parsed_body.fetch("export")
    expect(data.dig("profile", "email")).to eq(user.email)
    expect(data["nutrition_goals"]).to eq("calories" => 2000)
    expect(data["recipes"].sole.dig("recipe_items", 0, "item", "id")).to eq(item.id)
    expect(data["food_log_entries"].sole["nutrition_snapshot"]).to eq(entry.reload.nutrition_snapshot)
    expect(data["favorite_items"].sole["id"]).to eq(item.id)
    expect(data["favorite_recipe_ids"]).to eq([ recipe.id ])
    expect(data["weight_entries"].sole["kilograms"]).to eq(72)
    expect(data["created_items"].sole["id"]).to eq(item.id)
  end

  it "supports an empty account and rejects unauthorized requests" do
    get "#{root}/export"
    expect(response).to have_http_status(:unauthorized)
    log_in
    get "/api/v1/users/#{create(:user).id}/export"
    expect(response).to have_http_status(:forbidden)
    get "#{root}/export"
    expect(response.parsed_body["export"]).to include("nutrition_goals" => {}, "recipes" => [], "food_log_entries" => [])
  end
end
