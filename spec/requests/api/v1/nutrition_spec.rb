require "rails_helper"

RSpec.describe "Api::V1::Users::Nutrition" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  it "scales an active catalog item without rounding intermediate values" do
    path = "/api/v1/items/#{item.id}/nutrition"
    get path, params: { grams: "12.5" }
    expect(response.parsed_body.fetch("nutrition")).to include("calories" => 15.43, "salt" => 0.0)
    [ "0", "0.001", "-1", "3g", "100000" ].each do |grams|
      get path, params: { grams: grams }
      expect(response).to have_http_status(:bad_request)
    end
    item.update!(deleted_at: Time.current)
    get path, params: { grams: 1 }
    expect(response).to have_http_status(:not_found)
  end

  it "uses ingredient weights until a final batch weight is supplied" do
    recipe = create(:recipe, user: user)
    path = api_v1_user_recipe_path(user, recipe)
    get "#{path}/nutrition"
    expect(response).to have_http_status(:unauthorized)
    log_in
    get "#{path}/nutrition"
    expect(response.parsed_body).to include("per_100g" => nil, "weight_grams" => 0)
    create(:recipe_item, recipe: recipe, item: item, grams: 100)
    create(:recipe_item, recipe: recipe, grams: 200)
    get "#{path}/nutrition"
    expect(response.parsed_body.dig("total", "calories")).to eq(370.35)
    expect(response.parsed_body.dig("per_100g", "calories")).to eq(123.45)
    patch path, params: { cooked_weight_grams: 250 }, as: :json
    expect(response.parsed_body.dig("recipe", "cooked_weight_grams")).to eq(250)
    get "#{path}/nutrition"
    expect(response.parsed_body.dig("per_100g", "calories")).to eq(148.14)
    patch path, params: { cooked_weight_grams: 0 }, as: :json
    expect(response).to have_http_status(:bad_request)
    patch path, params: { cooked_weight_grams: nil }, as: :json
    expect(recipe.reload.cooked_weight_grams).to be_nil
    get "/api/v1/users/#{user.id}/recipes/#{create(:recipe).id}/nutrition"
    expect(response).to have_http_status(:not_found)
  end
end
