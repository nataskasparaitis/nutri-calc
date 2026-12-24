require "rails_helper"

RSpec.describe "Price observations" do
  let(:listing) { create(:store_item) }
  let(:path) { "/api/v1/store_items/#{listing.id}/prices" }

  it "keeps independent history and evaluates current, expired and missing offers" do
    sign_in_as(create(:user, :admin))
    other = create(:item_price)
    post path, params: { price_cents: 179, discount_price_cents: 111, valid_until: 1.day.from_now.iso8601 }, as: :json
    expect(json.dig("price", "effective_price_cents")).to eq(111)
    post path, params: { price_cents: 179 }, as: :json
    get path
    expect(json["prices"].pluck("effective_price_cents")).to eq([ 179, 111 ])
    expect(other.store_item.item_prices.count).to eq(1)
    now = Time.current
    [ [ { available: false }, nil ], [ { checked_at: 4.days.ago }, nil ],
      [ { price_cents: nil }, nil ], [ { price_cents: nil, advertised_price_cents: 145 }, 145 ],
      [ { discount_price_cents: 80, valid_until: now }, 179 ],
      [ { discount_price_cents: 80, loyalty: "card" }, 179 ] ].each do |values, result|
      expect(build(:item_price, **values).effective_price(Time.current)).to eq(result)
    end
  end

  it "rejects inconsistent values" do
    sign_in_as(create(:user, :admin))
    [ { available: "sometimes" }, { buy: 3, pay: 2, price_cents: 150, discount_price_cents: 100 },
      { price_cents: -1 }, { price_cents: 100, discount_price_cents: 101 },
      { price_cents: 100, advertised_price_cents: 90 }, { buy: 1 }, { valid_from: "yesterday" },
      { valid_from: 1.day.from_now.iso8601, valid_until: Time.now.iso8601 } ].each do |values|
      post path, params: values, as: :json
      expect(response).to have_http_status(:bad_request)
    end
  end
end
