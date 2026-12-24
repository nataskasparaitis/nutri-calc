require "rails_helper"

RSpec.describe "Store listings" do
  let(:store) { Store.create!(source: "rimi", area: "Klaipeda") }
  let(:food) { create(:item, package_weight_grams: 500) }
  let(:path) { "/api/v1/store_items" }
  let(:data) do
    { store_id: store.id, external_id: "123", original_name: "Bread", source_url: "https://example.com/123",
      item_id: food.id, package_weight_grams: 500 }
  end

  it "links two offers, protects manual labels and rejects identity conflicts" do
    sign_in_as(create(:user, :admin))
    post path, params: data.merge(package_weight_grams: 400), as: :json
    expect(response).to have_http_status(:bad_request)
    other = Store.create!(source: "barbora", area: "Klaipeda")
    [ store, other ].each do |source|
      post path, params: data.merge(store_id: source.id), as: :json
      expect(response).to have_http_status(:created)
    end
    post path, params: data, as: :json
    expect(response).to have_http_status(:ok)
    post path, params: data.merge(item_id: create(:item).id), as: :json
    expect(response).to have_http_status(:bad_request)
    expect(food.reload.name).not_to eq("Bread")
    get path, params: { item_id: food.id }
    expect(json["listings"].pluck("store_id")).to eq([ store.id, other.id ])
  end

  it "shares confirmed pack data without permitting a silent change to a different size" do
    sign_in_as(create(:user, :admin))
    post path, params: data.except(:package_weight_grams), as: :json
    expect(json.dig("listing", "package_weight_grams")).to eq(500)
    expect(food.update(package_weight_grams: 400)).to be(false)
    expect(food.reload.update(package_count: 2)).to be(true)
  end

  it "requires catalog access" do
    sign_in_as(create(:user))
    post path, params: data
    expect(response).to have_http_status(:forbidden)
  end
end
