require "rails_helper"

RSpec.describe "Listing decisions" do
  let(:admin) { create(:user, admin: true) }
  let(:store) { create(:store) }
  let(:path) { "/api/v1/listing_reviews" }
  let(:bread) { create(:item, name: "TOSTE", barcode: "4006381333931") }
  let(:batch) { RetailImport.create!(user: admin, store: store, max_products: 1, url: product_url) }
  let!(:row) { batch.import_rows.create!(state: "preview", url: product_url, proposal: { external_id: "1", name: bread.name, barcode: bread.barcode }) }

  def decide(action, item = nil, revision = nil)
    post path, params: { row_id: row.id, item_id: item&.id, decision: action, revision: revision }, as: :json
    json["revision"]
  end

  it "audits corrections, detects a stale decision and keeps historical prices" do
    sign_in_as(admin)
    listing = create(:store_item, store: store, external_id: "1")
    price = create(:item_price, store_item: listing)
    get path
    expect(json["rows"].pluck("id")).to eq([ row.id ])
    row.update!(state: "published", proposal: row.proposal.except("barcode"))
    first = decide("reject", bread)
    expect(decide("reject", bread)).to eq(first)
    expect(Retail::Match.new(store, row.proposal.merge("barcode" => bread.barcode)).call[:conflicts]).to include(:rejected)
    decide("link", bread)
    expect(response).to have_http_status(:bad_request)
    decide("link", bread, first)
    expect(response).to have_http_status(:bad_request)
    other = create(:item)
    second = decide("link", other, first)
    expect(listing.reload.item).to eq(other)
    decide("separate", nil, second)
    expect(listing.reload.item).to be_nil
    expect(listing.item_prices).to include(price)
    expect(ListingReview.last.user).to eq(admin)
  end

  it "refuses to move published observations to a different barcode" do
    sign_in_as(admin)
    listing = create(:store_item, item: bread, store: store, external_id: "1", barcode: bread.barcode)
    row.update!(state: "published")
    decide("link", create(:item, barcode: "3017620422003"))
    expect(response).to have_http_status(:bad_request)
    expect(listing.reload.item).to eq(bread)
    expect(ListingReview.for_row(row)).to be_empty
  end

  it "allows a separate decision before a listing exists and rejects non-admins" do
    sign_in_as(admin)
    revision = decide("separate")
    expect(revision).to be_present
    row.update!(state: "published")
    expect(decide("reject", bread, revision)).to be_present
    sign_in_as(create(:user))
    get path
    expect(response).to have_http_status(:forbidden)
  end

  it "loads revisions in bounded queries even with repeated retailer IDs" do
    sign_in_as(admin)
    first = decide("link", bread)
    latest = decide("reject", bread, first)
    other = batch.dup
    other.update!(store: create(:store))
    other.import_rows.create!(state: "preview", url: product_url, proposal: row.proposal)
    18.times do |index|
      batch.import_rows.create!(state: "preview", url: product_url, proposal: { external_id: "new-#{index}" })
    end

    counts = [ 1, 20 ].map do |size|
      queries = []
      subscriber = lambda do |*args|
        payload = args.last
        queries << payload[:sql] if payload[:sql].match?(/SELECT .*FROM .(import_rows|retail_imports|listing_reviews|stores)./i)
      end
      ActiveRecord::Base.uncached do
        ActiveSupport::Notifications.subscribed(subscriber, "sql.active_record") do
          get path, params: { per_page: size }
        end
      end
      expect(json["rows"].size).to eq(size)
      queries.size
    end
    expect(counts.first).to be_between(1, 4)
    expect(counts.last).to eq(counts.first)
    expect(json["rows"].pluck("revision").compact).to eq([ latest ])
    get path, params: { page: 2 }
    expect(json["rows"]).to be_empty
  end
end
