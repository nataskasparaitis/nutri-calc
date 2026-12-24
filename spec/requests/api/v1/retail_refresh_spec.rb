require "rails_helper"

RSpec.describe "Isolated retailer checks" do
  let(:store) { create(:store) }
  let(:listing) { create(:store_item, source_url: product_url, external_id: "150511", store: store) }
  let(:path) { "/api/v1/store_items/#{listing.id}/refresh" }

  def refresh
    post path, params: { store_id: store.id }
    json["outcome"]
  end

  it "replaces an expired offer on verification and preserves the last good observation on failure" do
    sign_in_as(create(:user, admin: true))
    other = create(:store_item, item: listing.item)
    previous = create(:item_price, store_item: listing, checked_at: 1.day.ago, discount_price_cents: 111)
    sample = { external_id: "150511", name: listing.original_name, price: { price_cents: 179 } }
    allow(Retail::Rimi).to receive(:read).and_return(sample, sample.except(:price), sample.merge(external_id: "2"))
    expect(refresh).to eq("verified")
    expect(listing.item_prices.order(:checked_at).last.discount_price_cents).to be_nil
    2.times { expect(refresh).to eq("ambiguous") }
    allow(Retail::Rimi).to receive(:read).and_raise(Retail::Client::Failure)
    expect(refresh).to eq("unavailable")
    expect(listing.reload.failed_at).to be_present
    expect(listing.item_prices.size).to eq(2)
    expect(previous.reload.discount_price_cents).to eq(111)
    expect(other.item_prices).to be_empty
    store.update!(enabled: false)
    expect(refresh).to eq("unsupported")
    post path, params: { store_id: other.store_id }
    expect(response).to have_http_status(:not_found)
  end

  it "requires an administrator" do
    sign_in_as(create(:user))
    post path
    expect(response).to have_http_status(:forbidden)
  end

  it "keeps history but quarantines identity conflicts through outages until verified" do
    sign_in_as(create(:user, admin: true))
    listing.update!(package_weight_grams: 500)
    price = create(:item_price, store_item: listing)
    sample = { external_id: "150511", name: listing.original_name, price: { price_cents: 150 } }
    allow(Retail::Rimi).to receive(:read).and_return(sample.merge(package_weight_grams: 400))
    expect(refresh).to eq("ambiguous")
    allow(Retail::Rimi).to receive(:read).and_raise(Retail::Client::Failure)
    expect(refresh).to eq("unavailable")
    get "/api/v1/items/#{listing.item_id}/offers"
    expect(json["offers"]).to be_empty
    get "/api/v1/store_items/#{listing.id}/trend"
    expect(json["current"]).to be_nil
    expect(json["history"].size).to eq(1)
    PriceWatch.create!(user: create(:user), item: listing.item, unit: "pack", target_cents: 500)
    expect { EvaluateWatchesJob.perform_now(price.id) }.not_to change(PriceNotification, :count)
    allow(Retail::Rimi).to receive(:read).and_return(sample.merge(package_weight_grams: 500))
    expect(refresh).to eq("verified")
    expect(StoreItem.quotable).to include(listing)
  end
end
