require "rails_helper"
require "rake"

RSpec.describe Catalog::Importer do
  let!(:store) { Store.find_or_create_by!(source: "rimi", area: "") }
  let(:admin) { create(:user, admin: true) }
  let(:batch) { CatalogRun.reserve!(store: store, user: admin, operation: "import", dry_run: false) }
  let(:publisher) { Catalog::Publisher.new(batch) }
  let(:record) do
    { external_id: "123", source_url: product_url("123"), name: "Rugine duona 500 g", package_weight_grams: 500,
      price: { price_cents: 250 }, calories_per_100g: 200, fat_per_100g: 1, protein_per_100g: 4 }
  end

  def publish(data)
    publisher.call(data, Time.current)
  end

  it "saves one catalog item and one listing with price atomically" do
    expect { expect(publish(record)).to eq("created") }.to change(ItemPrice, :count).by(1)
    item = Item.find_by!(name: record[:name])
    expect(item.creator).to eq(admin)
    expect(item.store_items.first.item_prices.first.price_cents).to eq(250)
    expect(publish(record)).to eq("existing")
    expect(publish(record.merge(external_id: "another"))).to eq("review")
  end

  it "links only supported duplicates without creating new foods" do
    item = create(:item, **record.slice(*Retail::Publish::FIELDS), name: "Duona rugine, 0,5 kg")
    expect { expect(publish(record)).to eq("linked") }.not_to change(Item, :count)
    expect(item.store_items.count).to eq(1)
    expect(publish(record.merge(external_id: "2", fat_per_100g: 3))).to eq("review")
  end

  it "allows a previously unseen valid barcode" do
    expect(publish(record.merge(barcode: "4006381333931"))).to eq("created")
  end

  it "runs all national sources with bounded independent workers" do
    store
    Store.find_or_create_by!(source: "lastmile", area: "")
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("ADMIN_EMAIL").and_return(admin.email)
    allow(Catalog::Launch).to receive(:perform).and_return({ state: "completed" })
    expect { Catalog::Command.start("import", nil) }.to output(/completed/).to_stdout
    expect(Catalog::Launch).to have_received(:perform).at_least(:twice)
    checkpoint = CatalogRun.first
    checkpoint.update!(operation: "refresh_prices")
    token = checkpoint.claim!
    checkpoint.checkpoint!(token) { checkpoint.discovered = true }
    expect(checkpoint.discovered).to be(true)
  end

  it "accepts a verified barcode and rejects contradictory data" do
    item = create(:item, barcode: "4006381333931", package_weight_grams: 500)
    expect(publish(record.merge(barcode: "bad"))).to eq("review")
    expect(publish(record.merge(barcode: item.barcode, package_weight_grams: 10))).to eq("review")
    expect(publish(record.except(:package_weight_grams).merge(barcode: item.barcode, package_volume_ml: 500))).to eq("review")
    expect(publish(record.merge(barcode: item.barcode))).to eq("linked")
  end

  it "does not rescue an invalid price by publishing half a product" do
    expect(publish(nil)).to eq("excluded")
    expect(publish(record.merge(price: { available: false }))).to eq("unavailable")
    expect(publish(record.merge(price: { price_cents: -1 }))).to eq("review")
    expect(publish(record.merge(package_weight_grams: -1))).to eq("review")
    allow_any_instance_of(ItemPrice).to receive(:save!).and_raise(ActiveRecord::RecordNotUnique)
    expect { expect(publish(record)).to eq("review") }.not_to change(Item, :count)
    expect(publish(record.except(:price))).to eq("created")
  end

  it "honors prior listing decisions" do
    ListingReview.create!(store: store, external_id: "123", decision: "reject")
    expect(publish(record)).to eq("review")
  end

  it "keeps the shop name for uncertain sitemap matches across a resume" do
    create(:item, name: "Ruginė duona, 0,5 kg", package_weight_grams: 500)
    batch.update!(discovered: true)
    entry = batch.entries.create!(external_id: "123", payload: { external_id: "123", url: record[:source_url] })
    batch.pause!
    batch.resume!
    allow(Retail::Rimi).to receive(:read).and_return(record)
    expect { Catalog::Launch.perform(batch.id) }.not_to change(StoreItem, :count)
    expect(entry.reload.outcome).to eq("review")
    expect(entry.payload).to include("name" => record[:name], "url" => record[:source_url])
  end

  it "imports live flyer offers only, appending net weight and cleaning markers" do
    batch.update!(store: Store.find_or_create_by!(source: "iki", area: ""))
    row = record.merge(name: "Bread*", original_quantity: "500 g")
    expect(publish(row.except(:price))).to eq("excluded")
    expect(publish(row.merge(price: { price_cents: 250, valid_until: 1.day.ago }))).to eq("excluded")
    expect(publish(row)).to eq("created")
    expect(Item.last.name).to eq("Bread, 500 g")
  end

  it "holds unexpected seller, category and identity changes" do
    reader = Catalog::Reader.new(store)
    input = { url: record[:source_url], external_id: "123", offer: record }
    expect(reader.read(input.merge(url: "https://example.com"))).to be_nil
    expect(reader.read(input.merge(category: "a"))).to be_nil
    expect(reader.read(input.merge(name: "Other"))).to be_nil
    expect(reader.read(input.merge(external_id: "4"))).to be_nil
    expect(reader.read(input.merge(offer: record.merge(name: "Pašaras katėms")))).to be_nil
    expect(reader.read(input.merge(offer: record.merge(package_count: 2.0)))[:package_count]).to be_a(Integer)
    allow(Retail::Rimi).to receive(:read).and_raise(Retail::Lastmile::Unsupported)
    expect(reader.read(input.except(:offer))).to be_nil
  end

  it "skips stores with no support" do
    expect { Catalog::Launch.call(user: admin, source: "other", operation: "import", dry_run: true) }.to raise_error(CatalogRun::Conflict)
  end

  it "runs the real commands with a saved product and preserves preview mode on resume" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:import")
    allow(ENV).to receive(:fetch).and_call_original
    allow(ENV).to receive(:fetch).with("ADMIN_EMAIL").and_return(admin.email)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("APPLY").and_return(nil)
    allow_any_instance_of(Catalog::Sitemaps).to receive(:each_page).and_yield([ { external_id: "123", url: product_url("123") } ])
    allow(Retail::Rimi).to receive(:read).and_return(record)
    expect { Rake::Task["catalog:import"].invoke("rimi") }.to output(/completed/).to_stdout
    expect(StoreItem.where(store: store)).to be_empty
    run = CatalogRun.reserve!(store: store, user: admin, operation: "import")
    Rake::Task["catalog:pause"].invoke(run.id)
    expect { Rake::Task["catalog:resume"].invoke(run.id) }.to output(/completed/).to_stdout
    expect(run.reload.dry_run).to be(true)
    run = CatalogRun.reserve!(store: store, user: admin, operation: "import")
    run.pause!
    Rake::Task["catalog:cancel"].invoke(run.id)
    expect(run.reload.state).to eq("cancelled")
  end
end
