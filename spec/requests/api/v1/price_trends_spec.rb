require "rails_helper"

RSpec.describe "Vilnius price history" do
  it "retains gaps and excludes old sizes and observations before local midnight" do
    sign_in_as(create(:user))
    listing = create(:store_item, package_weight_grams: 400)
    first = (Time.current.in_time_zone("Vilnius").to_date - 30).in_time_zone("Vilnius")
    create(:item_price, store_item: listing, checked_at: first - 1.second, price_cents: 2)
    create(:item_price, store_item: listing, checked_at: first, price_cents: 3)
    listing.update!(package_weight_grams: 500)
    create(:item_price, store_item: listing, checked_at: first + 1.day, discount_price_cents: 99)
    create(:item_price, store_item: listing, discount_price_cents: 111)
    get "/api/v1/store_items/#{listing.id}/trend"
    expect(json["previous_low_cents"]).to eq(99)
    expect(json["history"].last["same_pack"]).to be(false)
    expect(json["missing_dates"].size).to eq(28)
    expect(json["sparse"]).to be(true)
  end
end
