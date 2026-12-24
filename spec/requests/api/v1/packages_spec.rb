require "rails_helper"

RSpec.describe "Item packages" do
  let(:admin) { create(:user, :admin) }
  let(:path) { "/api/v1/items" }

  before do
    post api_v1_session_path, params: { email: admin.email, password: admin.password }, as: :json
  end

  it "keeps pack size independent of servings and preserves volume without implying mass" do
    post path, params: attributes_for(:item).merge(
      package_weight_grams: "500.25", package_count: 2, serving_name: "slice", serving_grams: 25
    ), as: :json
    expect(response.parsed_body["item"]).to include("package_weight_grams" => 500.25, "package_count" => 2, "serving_grams" => 25)
    id = response.parsed_body.dig("item", "id")
    patch "#{path}/#{id}", params: { package_weight_grams: nil, package_volume_ml: 750 }, as: :json
    expect(response.parsed_body["item"]).not_to have_key("package_weight_grams")
    get "/api/v1/users/#{admin.id}/export"
    expect(response.parsed_body.dig("export", "created_items", 0, "package_volume_ml")).to eq(750)
  end

  it "rejects invalid quantities before rounding" do
    [ { package_count: 1.5 }, { package_volume_ml: 0 }, { package_weight_grams: "4.123" },
      { package_weight_grams: "wrong" }, { package_weight_grams: -1 } ].each do |change|
      post path, params: attributes_for(:item).merge(change), as: :json
      expect(response).to have_http_status(:bad_request)
    end
  end
end
