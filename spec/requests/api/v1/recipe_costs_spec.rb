require "rails_helper"

RSpec.describe "Cost of food used" do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let(:store) { create(:store) }
  let(:path) { "/api/v1/users/#{user.id}/recipes/#{recipe.id}/cost" }

  before { sign_in_as(user) }

  def ingredient(grams, cents, size = 500)
    listing = create(:store_item, store: store, package_weight_grams: size)
    create(:item_price, store_item: listing, price_cents: cents)
    create(:recipe_item, recipe: recipe, item: listing.item, grams: grams)
  end

  it "prorates the selected store without crossing stores or extrapolating bulk discounts" do
    ingredient(200, 399)
    get path, params: { store_id: store.id }
    expect(json["total_cents"]).to eq(160)
    ingredient(100, 99, nil)
    get path, params: { store_id: store.id }
    expect(json["total_cents"]).to be_nil
    expect(json["subtotal_cents"]).to eq(160)
    get path, params: { store_id: create(:store).id }
    expect(json["missing_item_ids"].size).to eq(2)
    expect(json["missing_names"].values).to match_array(recipe.items.pluck(:name))
  end

  it "keeps listings without a price in the missing ingredient breakdown" do
    listing = create(:store_item, store: store, package_weight_grams: 500)
    create(:recipe_item, recipe: recipe, item: listing.item, grams: 100)
    get path, params: { store_id: store.id }
    expect(json["missing_names"]).to eq(listing.item_id.to_s => listing.item.name)
  end

  it "loads ineligible offers in a bounded number of queries" do
    6.times { ingredient(100, 200) }
    ItemPrice.update_all(loyalty: "rimi", discount_price_cents: 150)
    stores = [ store, create(:store) ]
    meal = Pricing::RecipeAmounts.saved(Recipe.includes(recipe_items: :item).find(recipe.id))
    queries = []
    count = ->(event) { queries << event.payload[:sql] if event.payload[:sql].start_with?("SELECT") }
    ActiveRecord::Base.uncached do
      ActiveSupport::Notifications.subscribed(count, "sql.active_record") do
        costs = Pricing::RecipeCost.compare(meal, stores, { at: Time.current, cards: [], coupons: [] })
        expect(costs.map { |cost| cost.details[:total_cents] }).to eq([ 240, nil ])
      end
    end
    expect(queries.size).to be <= 4
  end

  it "uses cooked weight only for portions and falls back to ingredient weight" do
    get path, params: { store_id: store.id }
    expect(json.dig("portion_costs", "cents", "per_100g")).to be_nil
    ingredient(500, 600)
    get path, params: { store_id: store.id }
    expect(json.dig("portion_costs", "cents", "per_100g")).to eq(120)
    recipe.update!(cooked_weight_grams: 400, serving_grams: 150, serving_name: "bowl")
    get path, params: { store_id: store.id, grams: 150 }
    expect(json.dig("portion_costs", "cents")).to eq("per_100g" => 150, "serving" => 225, "requested" => 225)
    expect(json["total_cents"]).to eq(600)
  end

  it "ranks tied complete stores independently from cheaper partial coverage" do
    ingredient(200, 200)
    ingredient(50, 100)
    other = create(:store)
    partial = create(:store)
    StoreItem.where(store: store).each do |original|
      listing = create(:store_item, item: original.item, store: other, package_weight_grams: 500)
      create(:item_price, store_item: listing, price_cents: original.item_prices.first.price_cents)
    end
    get "#{path}s"
    expect(json["cheapest_store_ids"]).to contain_exactly(store.id, other.id)
    expect(json["ranked"].first["total_cents"]).to eq(90)
    expect(json["incomplete"].map { |row| row.dig("store", "id") }).to include(partial.id)
    sign_in_as(create(:user))
    get "#{path}s"
    expect(response).to have_http_status(:forbidden)
  end

  it "rounds only the final sum" do
    2.times { ingredient(2, 100) }
    get path, params: { store_id: store.id }
    expect(json["total_cents"]).to eq(1)
    sign_in_as(create(:user))
    get path, params: { store_id: store.id }
    expect(response).to have_http_status(:forbidden)
  end

  it "applies the limit once and prorates the cost of the packages needed" do
    ingredient(1000, 200)
    price = ItemPrice.joins(:store_item).find_by!(store_items: { store: store })
    price.update!(discount_price_cents: 100, limit_packs: 1)
    get path, params: { store_id: store.id }
    expect(json["total_cents"]).to eq(300)
    expect(json.dig("ingredients", 0, "quote", "packs")).to eq(2)
    recipe.recipe_items.first.update!(grams: 750)
    get path, params: { store_id: store.id }
    expect(json["total_cents"]).to eq(225)

    price.update!(discount_price_cents: nil, limit_packs: nil, buy: 2, pay: 1)
    get path, params: { store_id: store.id }
    expect(json["total_cents"]).to eq(150)
  end
end
