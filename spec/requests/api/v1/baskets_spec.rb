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

  it "splits across stores only when cheaper and prefers fewer stops on ties" do
    other = create(:item, package_weight_grams: 500)
    line(item, 1, "packs")
    line(other, 1, "packs")
    price(first, item, 100)
    price(second, item, 300)
    second_choice = price(second, other, 100)
    get path, params: { split: true }
    expect(json["split"]).to include("total_cents" => 200, "savings_cents" => 200)
    price(first, other, 100)
    get path, params: { split: true }
    expect(json.dig("split", "stores").size).to eq(1)
    second_choice.update!(available: false)
    get path, params: { split: true }
    expect(json.dig("split", "savings_cents")).to eq(0)
  end

  it "combines partial stores and correctly handles one missing line" do
    other = create(:item, package_weight_grams: 200)
    line(item, 600)
    line(other, 200)
    price(first, item, 100)
    price(second, other, 200)
    get path, params: { split: true }
    expect(json["lines"].pluck("name")).to contain_exactly(item.name, other.name)
    expect(json.dig("split", "stores", first.id.to_s, 0, "pack", "package_weight_grams")).to eq(500)
    expect(json.dig("split", "stores", first.id.to_s, 0, "eur_per", "kg")).to eq(2)
    expect(json["split"]).to include("total_cents" => 400, "savings_cents" => nil)
    missing = list.grocery_items.create!(name: "Flowers")
    get path, params: { split: true }
    expect(json["split"]).to eq("total_cents" => nil, "missing_ids" => [ missing.id ])
  end

  it "compares quantities within a line with multibuys and rejects excessive combinations" do
    line(item, 3, "packs")
    price(first, item, 100, buy: 3, pay: 2)
    price(second, item, 90)
    get path, params: { split: true }
    expect(json.dig("split", "total_cents")).to eq(200)
    stub_const("Shopping::Allocation::MAX_STEPS", 2)
    get path, params: { split: true }
    expect(response).to have_http_status(:bad_request)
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
    get path, params: { split: true }
    expect(json["ranked"]).to be_empty
  end

  it "applies a shared purchase limit once across exact and substitute lines" do
    group = AlternativeGroup.create!(unit: "kg", name: "Bread")
    group.alternatives.create!(item: item, brand: "Farm", review: "plain")
    line(item, 1, "packs")
    extra = list.grocery_items.create!(alternative_group: group, name: "Bread", quantity: 1, unit: "packs")
    price(first, item, 200, discount_price_cents: 100, limit_packs: 1)
    get path, params: { split: true }
    expect(json.dig("ranked", 0, "total_cents")).to eq(300)
    expect(json.dig("split", "total_cents")).to eq(300)
    expect(json.dig("ranked", 0, "purchases").sole["packs"]).to eq(2)

    extra.update!(quantity: 2)
    other = create(:item, package_weight_grams: 500)
    group.alternatives.create!(item: other, brand: "Other", review: "similar")
    price(first, other, 200, discount_price_cents: 100, limit_packs: 1)
    list.grocery_items.where(item: item).update_all(purchased: true)
    get path, params: { split: true }
    expect(json.dig("ranked", 0, "total_cents")).to eq(200)
    expect(json["split"]).to include("total_cents" => 200, "savings_cents" => 0)
  end

  it "shares partly used packs before rounding" do
    group = AlternativeGroup.create!(unit: "kg", name: "Bread")
    group.alternatives.create!(item: item, brand: "Farm", review: "plain")
    line(item, 200)
    list.grocery_items.create!(alternative_group: group, name: "Bread", quantity: 300, unit: "grams")
    price(first, item, 150)
    get path, params: { split: true }
    expect(json.dig("split", "total_cents")).to eq(150)
  end

  it "uses all qualifying packs when an exact food overlaps a group across two stores" do
    group = AlternativeGroup.create!(unit: "kg", name: "Rye")
    group.alternatives.create!(item: item, brand: "Baker", review: "plain")
    line(item, 1, "packs")
    list.grocery_items.create!(alternative_group: group, name: "Bread", quantity: 2, unit: "packs")
    price(first, item, 150, buy: 3, pay: 2, loyalty: "rimi")
    price(second, item, 110, discount_price_cents: 90, limit_packs: 1)
    get path, params: { split: true, cards: "rimi" }
    expect(json["ranked"].pluck("total_cents")).to eq([ 300, 310 ])
    expect(json["split"]).to include("total_cents" => 300, "savings_cents" => 0)
    get path, params: { split: true }
    expect(json["split"]["total_cents"]).to eq(310)
  end
end
