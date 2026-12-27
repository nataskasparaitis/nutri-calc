require "rails_helper"
require "rake"

RSpec.describe Catalog::Refresh do
  let(:store) { Store.find_or_create_by!(source: "rimi", area: "") }
  let(:user) { create(:user, admin: true) }
  let(:operation) { "refresh_prices" }
  let(:run) { CatalogRun.reserve!(store: store, user: user, operation: operation, dry_run: false) }
  let(:work) { described_class.new(run) }
  let(:item) { create(:item, name: "Bread", protein_per_100g: nil) }
  let(:url) { product_url("123") }
  let!(:listing) { create(:store_item, item: item, store: store, source_url: url, external_id: "123") }
  let(:data) { { name: item.name, external_id: "123", source_url: url, price: { price_cents: 320 },
    protein_per_100g: 10, fat_per_100g: 9 } }
  let(:input) { { url: url, external_id: "123", listing_id: listing.id, item_id: item.id } }

  before { allow(Retail::Rimi).to receive(:read).and_return(data) }

  it "appends prices without editing food or losing history" do
    create(:item_price, store_item: listing, checked_at: 1.day.ago)
    expect { Catalog::Launch.perform(run.id) }.to change(ItemPrice, :count).by(1)
    expect(listing.item_prices.count).to eq(2)
    expect(item.reload.protein_per_100g).to be_nil
    expect(run.reload.details["counts"]).to eq("verified" => 1)
  end

  it "checks listing identity without searching the catalog for alternative foods" do
    expect_any_instance_of(Retail::Match).not_to receive(:suggestions)
    expect_any_instance_of(Catalog::Photos).not_to receive(:fetch)
    expect(work.prepare(input).call).to eq("verified")
    data[:name] = "A different product"
    expect(work.prepare(input).call).to eq("review")
  end

  it "guards stale entries and unsupported offers" do
    expect(work.prepare(input.merge(item_id: -1)).call).to eq("review")
    data.delete(:price)
    expect(work.prepare(input).call).to eq("review")
    data[:price] = { price_cents: -1 }
    expect(work.prepare(input).call).to eq("review")
    data[:name] = "Other"
    expect(work.prepare(input).call).to eq("review")
  end

  it "does not write prices in a preview" do
    run.update!(dry_run: true)
    expect { expect(work.prepare(input).call).to eq("verified") }.not_to change(ItemPrice, :count)
  end

  it "will not start a scheduled price check during an active run" do
    run
    expect { RefreshPricesJob.perform_now(store.id) }.not_to change(ItemPrice, :count)
    expect(store.reload.last_attempt_at).to be_nil
  end

  it "exposes both refresh commands with and without a store" do
    Rails.application.load_tasks unless Rake::Task.task_defined?("catalog:refresh_prices")
    expect(Catalog::Command).to receive(:start).with("refresh_prices", "rimi")
    expect(Catalog::Command).to receive(:start).with("refresh_products", nil)
    Rake::Task["catalog:refresh_prices"].invoke("rimi")
    Rake::Task["catalog:refresh_products"].invoke
  end

  context "when refreshing metadata" do
    let(:operation) { "refresh_products" }

    it "recovers a new verified barcode alongside the label only on a product refresh" do
      item.update!(package_weight_grams: 500)
      listing.update!(package_weight_grams: 500)
      data.merge!(barcode: "4006381333931", package_weight_grams: 500, fat_per_100g: 0)
      run.update!(dry_run: true)
      expect(work.prepare(input).call).to eq("updated")
      expect(item.reload.barcode).to be_nil
      run.update!(dry_run: false)
      expect(described_class.new(run).prepare(input).call).to eq("updated")
      expect(item.reload.barcode).to eq("4006381333931")
      expect(listing.reload.barcode).to eq(item.barcode)
      expect(item.protein_per_100g).to eq(10)
      expect(described_class.new(run).prepare(input).call).to eq("unchanged")
    end

    it "holds mismatched packs, names, old codes, reused GTINs and panel conflicts for review" do
      data[:barcode] = "4006381333931"
      expect(work.prepare(input).call).to eq("review")
      data[:package_weight_grams] = 500
      expect(work.prepare(input).call).to eq("review")
      item.update!(package_weight_grams: 500)
      listing.update!(package_weight_grams: 500)
      expect(work.prepare(input).call).to eq("review")
      data[:fat_per_100g] = 0
      old = create(:store_item, item: item, barcode: "96385074")
      expect(work.prepare(input).call).to eq("review")
      old.update!(barcode: nil)
      data[:barcode] = "broken"
      expect(work.prepare(input).call).to eq("review")
      data[:barcode] = "4006381333931"
      allow(item).to receive(:save!).and_raise(ActiveRecord::RecordNotUnique)
      expect(Catalog::ProductUpdate.new(listing, data).call(dry_run: false)).to eq("review")
      create(:item, barcode: data[:barcode])
      expect(work.prepare(input).call).to eq("review")
      expect(item.reload.barcode).to be_nil
    end

    it "fills missing fields, updates its own values and preserves edits" do
      expect { expect(work.prepare(input).call).to eq("updated") }.not_to change(ItemPrice, :count)
      expect(item.reload.protein_per_100g).to eq(10)
      expect(item.fat_per_100g).to eq(0)
      data[:protein_per_100g] = 8
      expect(work.prepare(input).call).to eq("updated")
      expect(item.reload.protein_per_100g).to eq(8)
      item.update!(protein_per_100g: 7)
      expect(work.prepare(input).call).to eq("unchanged")
      expect(item.reload.protein_per_100g).to eq(7)
    end

    it "does not replace fields supplied by another store" do
      CatalogSnapshot.capture!(create(:store_item, item: item))
      expect(work.prepare(input).call).to eq("other_source")
    end

    it "validates changes and simulates updates without saving" do
      run.update!(dry_run: true)
      expect(work.prepare(input).call).to eq("updated")
      expect(item.reload.protein_per_100g).to be_nil
      data[:protein_per_100g] = -1
      expect(work.prepare(input).call).to eq("review")
    end

    it "updates an importer-owned photo and records missing pack sizes" do
      CatalogSnapshot.capture!(listing)
      data.merge!(image_url: "https://rimibaltic-res.cloudinary.com/image/upload/foo", package_weight_grams: 100)
      expect { expect(work.prepare(input).call).to eq("updated") }.to have_enqueued_job(CatalogPhotoJob).with(item.id)
      expect(item.reload.image_url).to eq(data[:image_url])
      expect(item.package_weight_grams).to eq(100)
    end
  end

  context "with a shared flyer" do
    let(:store) { Store.find_or_create_by!(source: "maxima", area: "") }
    let(:url) { "https://www.maxima.lt/pasiulymai#123" }

    it "keeps old prices when an offer disappears from a new flyer" do
      create(:item_price, store_item: listing, checked_at: 1.day.ago)
      allow(Retail::Maxima).to receive(:entries).and_return([])
      expect { Catalog::Launch.perform(run.id) }.not_to change(ItemPrice, :count)
      expect(run.reload.details).to include("state" => "completed", "counts" => { "unavailable" => 1 })
    end

    it "retries a failed download but caches a withdrawn flyer" do
      expect(Retail::Maxima).to receive(:entries).ordered.and_raise(Retail::Client::Failure)
      expect(Retail::Maxima).to receive(:entries).ordered.and_raise(Retail::Client::Missing)
      expect { work.prepare(input) }.to raise_error(Retail::Client::Failure)
      2.times { expect { work.prepare(input) }.to raise_error(Retail::Client::Missing) }
    end

    it "reuses a download and stops on a retailer refusal" do
      allow(Retail::Maxima).to receive(:entries).and_return([ data ])
      2.times { work.prepare(input) }
      expect(Retail::Maxima).to have_received(:entries).once
      allow(Retail::Maxima).to receive(:entries).and_raise(Retail::Client::Blocked)
      expect { described_class.new(run).prepare(input) }.to raise_error(Retail::Client::Blocked)
    end
  end

  context "with a Barbora price card" do
    let(:store) { Store.find_or_create_by!(source: "barbora", area: "") }
    let(:url) { "https://barbora.lt/p/bread" }
    let(:card) { input.merge(name: item.name, regular: 2.49) }

    it "keeps the original source and uses a recent regular price without a detail request" do
      expect(work.to_enum(:discover).to_a.flatten).to eq([ input ])
      stub_const("Catalog::PriceCards::MIN_LISTINGS", 1)
      allow_any_instance_of(Catalog::BarboraPages).to receive(:each_page).and_yield([ card, card.merge(regular: nil), card.merge(name: "Other") ])
      row = work.to_enum(:discover).to_a.flatten.first
      expect(row[:price_cents]).to eq(249)
      expect(work.prepare(row).call).to eq("verified")
      expect(listing.item_prices.first.price_cents).to eq(249)
      allow_any_instance_of(Catalog::Reader).to receive(:read).and_return(nil)
      expect(work.prepare(row.merge(checked_at: 1.hour.ago.iso8601)).call).to eq("review")
    end
  end
end
