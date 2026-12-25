require "rails_helper"

RSpec.describe "Offer eligibility" do
  let(:listing) { create(:store_item) }
  let(:path) { "/api/v1/store_items/#{listing.id}/quote" }

  before { sign_in_as(create(:user)) }

  it "applies a 2+1 only with both the card and the coupon within the pack limit" do
    get path
    expect(json["quote"]).to be_nil
    create(:item_price, store_item: listing, buy: 3, pay: 2, limit_packs: 4, loyalty: "card", coupon: "deal")
    get path, params: { packs: 3, cards: "card" }
    expect(json.dig("quote", "total_cents")).to eq(537)
    { 1 => 179, 3 => 358, 7 => 1074 }.each do |packs, amount|
      get path, params: { packs: packs, cards: "card", coupons: "deal" }
      expect(json.dig("quote", "total_cents")).to eq(amount)
    end
    get path, params: { packs: "2.5" }
    expect(response).to have_http_status(:bad_request)
  end

  it "honors an exclusive Vilnius midnight boundary and never invents a remainder price" do
    end_time = Time.find_zone!("Vilnius").local(2026, 3, 30)
    price = create(:item_price, store_item: listing, discount_price_cents: 111,
                   checked_at: end_time - 1.hour, valid_until: end_time, limit_packs: 1)
    options = { packs: 2, cards: [], coupons: [], price: price }
    expect(Pricing::Quote.for(**options, at: end_time - 1.second)[:total_cents]).to eq(290)
    expect(Pricing::Quote.for(**options, at: end_time)[:total_cents]).to eq(358)
    price.price_cents = nil
    expect(Pricing::Quote.for(**options, at: end_time - 1.second)).to be_nil
    price.discount_price_cents = nil
    price.limit_packs = nil
    expect(Pricing::Quote.for(**options, at: end_time - 1.second)).to be_nil
  end
end
