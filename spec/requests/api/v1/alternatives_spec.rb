require "rails_helper"

RSpec.describe "Unit price comparisons" do
  let(:group) { AlternativeGroup.create!(name: "Chicken", unit: "kg") }
  let(:path) { "/api/v1/alternative_groups/#{group.id}/offers" }

  before { sign_in_as(create(:user)) }

  def offer(grams, cents, protein, brand: "Farm", discount: nil)
    food = create(:item, package_weight_grams: grams, protein_per_100g: protein)
    group.alternatives.create!(item: food, brand: brand, review: "Fresh filet")
    listing = create(:store_item, item: food, package_weight_grams: grams)
    create(:item_price, store_item: listing, price_cents: cents, discount_price_cents: discount)
    food
  end

  it "applies multiple selected stores before paginating alternatives" do
    ids = [ offer(500, 399, 20), offer(400, 300, 10) ].map { |food| food.store_items.sole.store_id }
    offer(1000, 100, 25)
    get path, params: { store_ids: ids.join(","), per_page: 1 }
    expect(json.dig("pagination", "total_entries")).to eq(2)
    expect(ids).to include(json.dig("offers", 0, "store", "id"))
    get path, params: { store_ids: "1,,2" }
    expect(response).to have_http_status(:bad_request)
  end

  it "ranks by verified protein yield and excludes unknown or zero values" do
    offer(1000, 600, 20)
    offer(500, 200, 10)
    offer(500, 50, 0)
    offer(500, 40, nil)
    get path, params: { rank: "protein_cost" }
    expect(json["offers"].pluck("eur_per_100g_protein")).to eq([ 3, 4 ])
  end

  it "applies all filters before pagination and never ranks a pack without size" do
    first = offer(500, 399, 20, discount: 300)
    offer(1000, 900, 20, discount: 800)
    offer(100, 50, nil)
    offer(900, 399, 25, brand: "Other")
    offer(500, 300, 22)
    unknown = create(:store_item, item: first)
    unknown.update!(package_weight_grams: nil)
    create(:item_price, store_item: unknown)
    get path
    expect(json["pagination"]["total_entries"]).to eq(5)
    get path, params: { maximum_price: 7, minimum_protein: 18, brand: "Farm", discounts_only: true, per_page: 1 }
    expect(json["pagination"]["total_entries"]).to eq(1)
    expect(json["offers"].first["item_id"]).to eq(first.id)
    group.update!(unit: "piece")
    first.update!(package_count: 2)
    StoreItem.where(item: first).first.update!(package_count: 2)
    get path
    expect(json["offers"].first.dig("eur_per", "piece")).to eq(1.5)
  end

  it "filters by confirmed promotion even with no regular shelf price" do
    food = offer(500, 399, 20)
    listing = food.store_items.sole
    listing.store.update!(source: "iki")
    create(:item_price, store_item: listing, price_cents: nil, advertised_price_cents: 200, valid_until: 2.days.from_now)
    get path, params: { discounts_only: true }
    expect(json["offers"].sole.dig("quote", "savings_cents")).to be_nil
  end
end
