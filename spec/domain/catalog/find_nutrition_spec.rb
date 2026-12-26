require "rails_helper"
require "tempfile"

RSpec.describe Catalog::FindNutrition do
  let(:store) { Store.find_or_create_by!(source: "rimi", area: "") }
  let(:food) { Item.create!(name: "PASAKA GELATO vasaros uogų, 67 g", package_weight_grams: 67) }
  let(:listing) { create(:store_item, item: food, store: store) }
  let(:input) { { listing_id: listing.id, item_id: food.id } }
  let(:run) { CatalogRun.reserve!(user: create(:user, admin: true), store: store, operation: "find_nutrition", dry_run: false) }
  let(:work) { described_class.new(run) }
  let(:code) { "0036000291452" }
  let(:suggestion) { { barcode: code, quantity: "67 g", nutrition_data_per: "100g", name: food.name,
    nutriments: { "energy-kcal_100g" => 190, "salt_100g" => 0 } } }

  before do
    allow(Catalog::FactsLabel).to receive(:sleep)
    allow(ENV).to receive(:[]).and_call_original
    allow(ENV).to receive(:[]).with("OFF_PRODUCTS_JSONL").and_return(nil)
  end

  it "indexes other stores once and routes name similarity to review, including partial overlaps" do
    other = create(:item, name: "Ledai PASAKA GELATO vasaros uogu", package_weight_grams: 67)
    create(:store_item, item: other)
    create(:store_item, item: create(:item, name: "PASAKA vanilla", package_weight_grams: 67))
    create(:store_item, item: create(:item, name: "PASAKA GELATO fruit cake", package_weight_grams: 67))
    create(:store_item, item: create(:item, name: "PASAKA GELATO vasaros uogu", package_weight_grams: 68))
    create(:store_item, item: food)
    listing
    expect(Items::OpenFoodFacts).not_to receive(:for)
    Catalog::Launch.perform(run.id)
    expect(run.entries.sole.outcome).to eq("review")
    expect(NutritionMatch.sole).to have_attributes(source_url: "/foods/#{other.id}", reason: "similar_product")
    expect(food.reload.calories_per_100g).to be_nil
    expect(work.prepare(input).call).to eq("unchanged")
    expect(work.prepare(input.merge(item_id: -1)).call).to eq("review")
  end

  it "only auto-fills a compatible barcode, with attribution, and rechecks after network IO" do
    food.update!(barcode: code)
    allow(Items::OpenFoodFacts).to receive(:for).with(barcode: code).and_return(status: "suggestion", suggestion: suggestion)
    expect(Catalog::FactsLabel).to receive(:sleep).with(5.seconds).twice
    action = work.prepare(input)
    food.update!(name: "Renamed")
    expect(action.call).to eq("review")
    expect(work.prepare(input).call).to eq("filled")
    expect(NutritionMatch.sole).to have_attributes(source: "Open Food Facts (ODbL)", reason: "barcode")
    expect(food.reload.salt_per_100g).to eq(0)
  end

  it "filters incompatible packs, barcode mismatches, missing sources and deleted results" do
    other = create(:item, package_weight_grams: 67, barcode: "96385074")
    create(:store_item, item: other)
    expect(work.send(:shop_candidate, food, -1)).to be_nil
    food.update!(barcode: code)
    expect(work.send(:shop_candidate, food.reload, other.id)).to be_nil
    other.update!(barcode: nil)
    food.update!(package_weight_grams: 68)
    expect(work.send(:shop_candidate, food, other.id)).to be_nil
    allow(Items::OpenFoodFacts).to receive(:for).and_return({ status: "unavailable", blocked: true },
      { status: "unavailable" }, { status: "not_found" })
    expect { work.prepare(input) }.to raise_error(Retail::Client::Blocked)
    expect { work.prepare(input) }.to raise_error(Retail::Client::Failure)
    expect(work.prepare(input).call).to eq("unchanged")
  end

  it "loads an optional regional extract for products without barcodes" do
    Tempfile.create("products") do |file|
      file.puts("bad line", "{}", { code: code, brands: "Pasaka", product_name_lt: "GELATO vasaros uogu",
        quantity: "67 g", nutrition_data_per: "100g", nutriments: { "fiber_100g" => 1 } }.to_json)
      file.flush
      allow(ENV).to receive(:[]).with("OFF_PRODUCTS_JSONL").and_return(file.path)
      expect(work.prepare(input).call).to eq("review")
      expect(NutritionMatch.sole.source_url).to eq("https://world.openfoodfacts.org/product/#{code}")
    end
  end

  it "checks the explicit reference unit rather than assuming all Open Food Facts keys mean grams" do
    milk = Item.new(package_volume_ml: 500)
    unsupported = Catalog::FactsLabel.new(suggestion.merge(quantity: "500 ml"))
    expect(unsupported.evidence(milk)).to be_nil
    label = Catalog::FactsLabel.new(suggestion.merge(quantity: "500 ml", nutrition_data_per: "100 ml"))
    expect(label.evidence(milk).fetch(:nutrients)).to include(calories_per_100ml: 190)
    expect(label.evidence(food)).to be_nil
    milk.package_count = 2
    expect(label.evidence(milk)).to be_nil
    milk.gtin = "00000096385074"
    expect(label.evidence(milk)).to be_nil
  end
end
