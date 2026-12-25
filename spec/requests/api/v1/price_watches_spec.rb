require "rails_helper"

RSpec.describe "Private price watches" do
  let(:user) { create(:user) }
  let(:food) { create(:item, package_weight_grams: 500) }
  let(:path) { "/api/v1/price_watches" }

  before { sign_in_as(user) }

  it "watches one favorite with eligibility, edits a threshold and enforces ownership" do
    favorite = user.favorite_items.create!(item: food)
    post path, params: { favorite_item_id: favorite.id, unit: "kg", store_id: create(:store).id, target_cents: 500, cards: "iki" }
    url = "#{path}/#{json.dig("watch", "id")}"
    expect(json.dig("watch", "item_id")).to eq(food.id)
    get path
    expect(json.dig("watches", 0, "target", "name")).to eq(food.name)
    patch url, params: { store_id: nil }, as: :json
    expect(json.dig("watch", "store_id")).to be_nil
    patch url, params: { target_cents: 450, paused: true }, as: :json
    expect(json["watch"]).to include("paused" => true, "target_cents" => 450)
    patch url, params: { paused: "sometimes" }
    expect(response).to have_http_status(:bad_request)
    sign_in_as(create(:user))
    get path
    expect(json["watches"]).to be_empty
    delete url
    expect(response).to have_http_status(:not_found)
    sign_in_as(user)
    delete url
    expect(response).to have_http_status(:no_content)
  end

  it "watches an item or a group and rejects mismatched units" do
    post path, params: { unit: "pack", item_id: food.id, alternative_group_id: 1 }
    expect(response).to have_http_status(:bad_request)
    post path, params: { unit: "pack" }
    expect(response).to have_http_status(:bad_request)
    post path, params: { unit: "litre", item_id: food.id }
    expect(response).to have_http_status(:bad_request)
    post path, params: { unit: "pack", item_id: food.id }
    expect(response).to have_http_status(:created)
    group = AlternativeGroup.create!(unit: "kg", name: "Chicken")
    post path, params: { unit: "kg", alternative_group_id: group.id }
    expect(response).to have_http_status(:created)
    get path
    expect(json.dig("watches", 0, "target")).to include("name" => "Chicken", "unit" => "kg")
  end
end
