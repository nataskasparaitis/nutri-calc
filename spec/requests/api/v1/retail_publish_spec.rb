require "rails_helper"

RSpec.describe "Reviewed publication" do
  let(:admin) { create(:user, admin: true) }
  let(:store) { create(:store) }
  let(:other) { create(:store, source: "barbora") }

  before { sign_in_as(admin) }

  def preview(source, **changes)
    batch = RetailImport.create!(user: admin, store: source, max_products: 1, url: product_url)
    data = { external_id: "1", name: "TOSTE", source_url: product_url, price: { price_cents: 179 } }
    batch.import_rows.create!(state: "preview", url: product_url, proposal: data.merge(changes))
  end

  it "lists recent previews for their owner only and keeps admin checks" do
    first = preview(store)
    second = preview(store)
    get "/api/v1/retail_imports"
    expect(json["imports"].pluck("id")).to eq([ second.retail_import_id, first.retail_import_id ])
    sign_in_as(create(:user, admin: true))
    get "/api/v1/retail_imports"
    expect(json["imports"]).to be_empty
    sign_in_as(create(:user))
    get "/api/v1/retail_imports"
    expect(response).to have_http_status(:forbidden)
  end

  it "batches new decisions and reuses an existing review without duplicating it" do
    row = preview(store)
    second = row.retail_import.import_rows.create!(state: "preview", url: product_url,
      proposal: row.proposal.merge("external_id" => "2", "name" => "Bread"))
    item = create(:item)
    saved = Retail::Review.new(row, admin).record("link", item, nil)
    path = "/api/v1/retail_imports/#{row.retail_import_id}/confirm"
    post path, params: { rows: [ { id: row.id, decision: "separate" }, { id: second.id, decision: "unknown" },
                                 { id: second.id, decision: "link", item_id: "1oops" } ] }, as: :json
    expect(json["counts"]).to eq("failed" => 3)
    rows = [ { id: row.id, revision: saved.id, decision: "link", item_id: item.id },
             { id: second.id, decision: "separate" } ]
    expect { post path, params: { rows: rows }, as: :json }.to change(ListingReview, :count).by(1)
    expect(json["results"].pluck("status")).to eq(%w[linked created])
  end

  it "returns review revisions and current linked identities on the preview page" do
    row = preview(store)
    path = "/api/v1/retail_imports/#{row.retail_import_id}"
    get path
    expect(json["rows"].sole).to include("revision" => nil, "linked_item_id" => nil)
    expect(confirm(row, "separate")).to eq("created")
    get path
    expect(json["rows"].sole).to include("revision" => ListingReview.for_row(row).first.id, "linked_item_id" => StoreItem.last.item_id)
  end

  def confirm(row, action, item = nil, **corrections)
    review = Retail::Review.new(row, admin).record(action, item, ListingReview.for_row(row).pick(:id))
    @path = "/api/v1/retail_imports/#{row.retail_import_id}/confirm"
    @body = { rows: [ { id: row.id, revision: review.id, corrections: corrections }, { id: 0 } ] }
    post @path, params: @body, as: :json
    json.dig("results", 0, "status")
  end

  it "applies approved corrections once, protects manual edits and keeps price histories separate" do
    row = preview(store)
    expect(confirm(row, "separate", nil, name: "TOSTE 500", salt_per_100g: 0.1)).to eq("created")
    bread = Item.find_by!(name: "TOSTE 500")
    expect(bread.nutrition_source).to include("status" => "manual", "unit" => "g")
    post @path, params: @body, as: :json
    expect(json["counts"]).to eq("skipped" => 1, "failed" => 1)
    expect(confirm(preview(store, price: nil), "link", bread)).to eq("updated")
    allow(Retail::Sources).to receive(:for).and_return(Retail::Rimi)
    expect(confirm(preview(other), "link", bread)).to eq("linked")
    expect(StoreItem.where(item: bread).count).to eq(2)
    expect(ItemPrice.count).to eq(2)
    expect(bread.reload.name).to eq("TOSTE 500")
    sign_in_as(create(:user, admin: true))
    post @path, params: @body, as: :json
    expect(response).to have_http_status(:not_found)
  end

  it "requires a current review and a bounded batch at an enabled source" do
    row = preview(store)
    path = "/api/v1/retail_imports/#{row.retail_import_id}/confirm"
    input = { id: row.id }
    post path, params: { rows: [ input ] * 101 }, as: :json
    expect(response).to have_http_status(:bad_request)
    post path, params: { rows: [ input ] }, as: :json
    expect(json["counts"]).to eq("failed" => 1)
    store.update!(enabled: false)
    expect(confirm(row, "separate")).to eq("failed")
  end

  it "checks both the barcode and any previously rejected pairing" do
    bread = create(:item, barcode: "4006381333931")
    row = preview(store, barcode: bread.barcode)
    expect(confirm(row, "link", bread)).to eq("linked")
    another = preview(store)
    expect(confirm(another, "reject", bread)).to eq("failed")
    expect(confirm(another, "link", bread)).to eq("failed")
  end

  it "refuses rejected or conflicting identities" do
    item = create(:item)
    expect(confirm(preview(store, barcode: "4006381333931"), "link", item)).to eq("failed")
    expect(confirm(preview(store), "reject", item)).to eq("failed")
    expect(ItemPrice.count).to eq(0)
  end
end
