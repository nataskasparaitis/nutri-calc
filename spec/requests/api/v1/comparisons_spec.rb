require "rails_helper"

RSpec.describe "Exact grocery offers" do
  let(:item) { create(:item, name: "TOSTE", barcode: "4006381333931") }
  let(:first) { create(:store_item, item: item, package_weight_grams: 500) }
  let(:second) { create(:store_item, item: item, store: create(:store, source: "barbora")) }
  let(:path) { "/api/v1/items/#{item.id}/offers" }

  before { sign_in_as(create(:user)) }

  it "searches by barcode and ranks eligible pack prices with stable ties" do
    create(:item_price, store_item: first, discount_price_cents: 111)
    other = create(:item_price, store_item: second, price_cents: 155)
    get "/api/v1/items", params: { search: "04006381333931" }
    expect(json["items"].pluck("id")).to eq([ item.id ])
    get path
    expect(json["cheapest_store_ids"]).to eq([ first.store_id ])
    expect(json["offers"].first.dig("eur_per", "kg")).to eq(2.22)
    other.update!(price_cents: 111)
    get path
    expect(json["cheapest_store_ids"]).to eq([ first.store_id, second.store_id ])
    get path, params: { store_id: second.store_id, area: second.store.area, channel: "online" }
    expect(json["cheapest_store_ids"]).to eq([ second.store_id ])
  end

  it "reports gaps and never falls back to an older available price" do
    create(:item_price, store_item: first, checked_at: 3.days.ago, price_cents: 1)
    create(:item_price, store_item: second, checked_at: 1.hour.ago)
    create(:item_price, store_item: second, available: false)
    get path
    expect(json["cheapest_store_ids"]).to be_empty
    expect(json["missing_store_ids"]).to include(first.store_id, second.store_id)
  end
end
