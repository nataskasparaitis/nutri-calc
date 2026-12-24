require "rails_helper"

RSpec.describe "Price refresh coordination" do
  include ActiveJob::TestHelper

  let(:store) { create(:store) }
  let!(:listing) { create(:store_item, store: store, source_url: product_url, external_id: "150511") }

  it "reserves a store before I/O, advances the cursor, and isolates disabled sources" do
    other = create(:store, enabled: false)
    allow(Retail::Rimi).to receive(:read).and_return({ name: listing.original_name, external_id: "150511", price: { price_cents: 150 } })
    stub_const("RefreshPricesJob::BATCH_SIZE", 1)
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

  it "shows a failed attempt without extending a discount" do
    sign_in_as(create(:user, admin: true))
    allow(Retail::Rimi).to receive(:read).and_raise(Retail::Client::Failure)
    RefreshPricesJob.perform_now(store.id)
    get "/api/v1/stores/#{store.id}/refresh_status"
    expect(json.dig("refresh", "last_failure_at")).to be_present
    expect(json.dig("refresh", "last_success_at")).to be_nil
    expect(json.dig("refresh", "next_check_at")).to be_present
  end
end
