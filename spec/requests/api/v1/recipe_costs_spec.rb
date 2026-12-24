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
  end

  it "rounds only the final sum" do
    2.times { ingredient(2, 100) }
    get path, params: { store_id: store.id }
    expect(json["total_cents"]).to eq(1)
    sign_in_as(create(:user))
    get path, params: { store_id: store.id }
    expect(response).to have_http_status(:forbidden)
  end
end
