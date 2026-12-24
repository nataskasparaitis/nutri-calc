require "rails_helper"

RSpec.describe "Whole pack shopping" do
  let(:user) { create(:user) }
  let(:list) { GroceryList.create!(user: user, name: "Home") }
  let(:path) { "/api/v1/grocery_lists/#{list.id}/basket" }
  let(:item) { create(:item, package_weight_grams: 500) }
  let(:first) { create(:store) }
  let(:second) { create(:store) }

  before { sign_in_as(user) }

  def line(food, quantity, unit = "grams")
    list.grocery_items.create!(item: food, name: food.name, quantity: quantity, unit: unit)
  end

  def price(store, food, cents, **offer)
    listing = create(:store_item, item: food, store: store, package_weight_grams: food.package_weight_grams)
    create(:item_price, store_item: listing, price_cents: cents, **offer)
  end

  it "combines matching quantities before rounding and applying 2+1" do
    price(first, item, 200, buy: 3, pay: 2)
    price(second, item, 150)
    line(item, 600)
    list.grocery_items.create!(name: "Already bought", purchased: true)
    get path, params: { store_ids: [ first.id, second.id ].join(",") }
    expect(json["ranked"].pluck("total_cents")).to eq([ 300, 400 ])
    line(item, 1, "packs")
    get path, params: { area: first.area }
    expect(json.dig("ranked", 0, "total_cents")).to eq(400)
    expect(json.dig("ranked", 0, "purchases", 0, "packs")).to eq(3)
    free = list.grocery_items.create!(name: "Ask at deli")
    get path, params: { area: first.area }
    expect(json.dig("incomplete", 0, "missing_ids")).to eq([ free.id ])
    get path, params: { store_ids: "not-an-id" }
    expect(response).to have_http_status(:bad_request)
  end

  it "requires opt-in alternatives and compatible, available listings" do
    group = AlternativeGroup.create!(unit: "kg", name: "Bread")
    group.alternatives.create!(item: item, brand: "Farm", review: "plain")
    list.grocery_items.create!(alternative_group: group, name: "Bread", quantity: 300, unit: "grams")
    price(first, item, 200, available: false)
    price(second, item, 150).store_item.update!(package_weight_grams: nil)
    get path
    expect(json["ranked"]).to be_empty
  end
end
