require "rails_helper"

RSpec.describe "Reviewed food substitutes" do
  let(:path) { "/api/v1/alternative_groups" }
  let(:chicken) { create(:item, package_weight_grams: 500) }

  it "requires a compatible pack and an explicit review of cut and preparation" do
    sign_in_as(create(:user, admin: true))
    post path, params: { name: "Fresh chicken breast", unit: "kg" }
    member = "#{path}/#{json.dig("group", "id")}"
    data = { item_id: chicken.id, brand: "Rimi", review: "boneless, skinless, raw" }
    post "#{member}/add", params: data.merge(item_id: create(:item, package_volume_ml: 500).id)
    expect(response).to have_http_status(:bad_request)
    post "#{member}/add", params: data
    expect(response).to have_http_status(:created)
    get path, params: { item_id: chicken.id }
    expect(json["groups"].size).to eq(1)
    get member, params: { per_page: 1 }
    expect(json["members"].first).to include("brand" => "Rimi", "review" => data[:review])
    expect(json.dig("members", 0, "item", "package_weight_grams")).to eq(500)
    sign_in_as(create(:user))
    get member
    expect(response).to have_http_status(:forbidden)
    sign_in_as(create(:user, admin: true))
    delete "#{member}/items/#{chicken.id}"
    expect(Alternative.count).to eq(0)
    delete member
    expect(response).to have_http_status(:no_content)
    get path
    expect(json["groups"]).to be_empty
  end

  it "handles racing additions, and keeps edits admin-only" do
    sign_in_as(create(:user, admin: true))
    allow(AlternativeGroup).to receive(:create!).and_raise(ActiveRecord::RecordNotUnique)
    post path, params: { name: "Bread" }
    expect(response).to have_http_status(:bad_request)
    sign_in_as(create(:user))
    post path
    expect(response).to have_http_status(:forbidden)
  end
end
