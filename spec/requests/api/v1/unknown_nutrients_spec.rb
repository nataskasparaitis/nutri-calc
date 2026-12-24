require "rails_helper"

RSpec.describe "Missing nutrients" do
  it "distinguishes omitted, null and zero when saving food labels" do
    owner = create(:user, :admin)
    post api_v1_session_path, params: { email: owner.email, password: owner.password }, as: :json
    post api_v1_items_path, params: { name: "Rye", carbohydrate_per_100g: 0 }, as: :json
    expect(response.parsed_body["item"]).to include("fiber_per_100g" => nil, "carbohydrate_per_100g" => 0)
    path = api_v1_item_path(response.parsed_body.dig("item", "id"))
    patch path, params: { fiber_per_100g: 4.5 }, as: :json
    expect(response.parsed_body["item"]).to include("fiber_per_100g" => 4.5, "carbohydrate_per_100g" => 0)
    patch path, params: { fiber_per_100g: nil }, as: :json
    expect(response.parsed_body["item"]).to include("fiber_per_100g" => nil)
    patch path, params: { fiber_per_100g: " " }, as: :json
    expect(response).to have_http_status(:bad_request)
  end
end
