require "rails_helper"

RSpec.describe "Price refresh coordination" do
  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:store) { create(:store) }
  let!(:listing) { create(:store_item, store: store, source_url: product_url, external_id: "150511") }

  it "reserves a store before I/O, advances the cursor, and isolates disabled sources" do
    other = create(:store, enabled: false)
    allow(Retail::Rimi).to receive(:read).and_return({ name: listing.original_name, external_id: "150511", price: { price_cents: 150 } })
    allow_any_instance_of(Retail::RefreshPlan).to receive(:batch_size).and_return(1)
    create(:store_item, store: store)
    expect { perform_enqueued_jobs { SchedulePricesJob.perform_now } }.to change(ItemPrice, :count).by(1)
    expect { RefreshPricesJob.perform_now(store.id) }.not_to change(ItemPrice, :count)
    RefreshPricesJob.perform_now(other.id)
    expect(other.reload.last_attempt_at).to be_nil
    expect(store.reload.refresh_cursor).to eq(listing.id)
    store.update!(next_check_at: 1.second.ago)
    RefreshPricesJob.perform_now(store.id)
    expect(store.reload.refresh_cursor).to eq(0)
    expect(store.last_success_at).to be_present
  end

  it "paginates only this source with its latest observation or a missing price" do
    sign_in_as(create(:user, admin: true))
    create(:item_price, store_item: listing, price_cents: 150)
    create(:store_item, store: store)
    create(:store_item)
    get "/api/v1/stores/#{store.id}/refresh_status", params: { per_page: 1 }
    expect(json.dig("pagination", "total_entries")).to eq(2)
    expect(json.dig("listings", 0, "price", "price_cents")).to eq(150)
    get "/api/v1/stores/#{store.id}/refresh_status", params: { per_page: 1, page: 2 }
    expect(json.dig("listings", 0, "price")).to be_nil
  end

  it "shows a failed attempt without extending a discount" do
    sign_in_as(create(:user, admin: true))
    allow(Retail::Rimi).to receive(:read).and_raise(Retail::Client::Failure)
    RefreshPricesJob.perform_now(store.id)
    get "/api/v1/stores/#{store.id}/refresh_status"
    expect(json.dig("refresh", "last_failure_at")).to be_present
    expect(json.dig("refresh", "last_success_at")).to be_nil
    expect(json.dig("refresh", "next_check_at")).to be_present
  end

  it "targets a daily pass and reports volumes above the freshness budget" do
    expect(Retail::RefreshPlan.new(5000).batch_size).to eq(53)
    expect(Retail::RefreshPlan.new(20_000).details).to include(batch_size: 100, over_capacity: true)
    expect(Retail::RefreshPlan.new(100).details[:over_capacity]).to be(false)
  end

  it "shares a flyer download across listings and retries a failed page on the next run" do
    store.update!(source: "iki")
    base = "https://iki.lt/akcijos/duona/"
    listing.update!(source_url: "#{base}#a")
    second = create(:store_item, store: store, source_url: "#{base}#b")
    rows = [ listing, second ].map do |record|
      { source_url: record.source_url, name: record.original_name, external_id: record.external_id,
        price: { advertised_price_cents: 150, valid_until: 1.day.from_now } }
    end
    expect(Retail::Iki).to receive(:entries).with(base).once.and_return(rows + [ { excluded: :unpriced } ])
    expect { RefreshPricesJob.perform_now(store.id) }.to change(ItemPrice, :count).by(2)
    store.update!(next_check_at: 1.minute.ago)
    expect(Retail::Iki).to receive(:entries).with(base).once.and_raise(Retail::Client::Failure)
    expect { RefreshPricesJob.perform_now(store.id) }.not_to change(ItemPrice, :count)
    expect(store.reload.last_failure_at).to be_present
  end

  it "stops at the time budget and resumes with the unprocessed listing" do
    create(:store_item, store: store)
    allow(Retail::Rimi).to receive(:read) do
      travel 11.minutes
      { name: listing.original_name, external_id: "150511", price: { price_cents: 150 } }
    end
    RefreshPricesJob.perform_now(store.id)
    expect(store.reload.refresh_cursor).to eq(listing.id)
  ensure
    travel_back
  end
end
