require "rails_helper"

RSpec.describe Catalog::VisualMatch do
  let(:store) { create(:store) }
  let(:run) { CatalogRun.new(store: store, dry_run: false, user: create(:user, admin: true)) }
  let(:source) { "https://cdn.barbora.lt/products/one.png" }
  let(:url) { "https://rimibaltic-res.cloudinary.com/image/upload/two" }
  let(:photo) { [ 90, 150 ].pack("CC") + "\x22\x44\xff".b * 256 }
  let(:similar) { [ 91, 150 ].pack("CC") + "\x20\x44\xfe".b * 256 }
  let(:different) { [ 150, 90 ].pack("CC") + "\xff\xee\x11".b * 256 }
  let!(:food) { create(:item, name: "KARUMS varškės sūrelis su avietėmis, 45 g", image_url: source, package_weight_grams: 45) }
  let(:product) do
    { external_id: "123", source_url: product_url(123), name: "KARUMS aviečių varškės sūrelis, 45g",
      image_url: url, package_weight_grams: 45, price: { price_cents: 65 } }.merge(food.attributes.symbolize_keys.slice(*Item::NUTRIENTS))
  end

  before do
    CatalogPhoto.create!(url_key: CatalogPhoto.key(source), fingerprint: photo)
  end

  def prepare(data)
    Catalog::Importer.new(run).prepare(url: data[:source_url], external_id: "123", offer: data)
  end

  it "uses a very close image with equivalent food terms and matching nutrition, even across domains" do
    allow_any_instance_of(Retail::Client).to receive(:download).with(url).and_return("raw")
    allow(Catalog::PhotoDecoder).to receive(:call).with("raw").and_return(similar)
    run.dry_run = true
    expect { expect(prepare(product).call).to eq("linked") }.not_to change(CatalogPhoto, :count)
    expect(food.store_items).to be_empty

    run.dry_run = false
    action = prepare(product)
    expect(CatalogPhoto.find_by!(url_key: CatalogPhoto.key(url)).fingerprint).to eq(similar)
    expect_any_instance_of(Retail::Client).not_to receive(:download)
    expect { expect(action.call).to eq("linked") }.not_to change(Item, :count)
    expect(food.store_items.sole.item_prices.sole.price_cents).to eq(65)
    expect(food.reload.image_url).to eq(source)
  end

  it "does not trust a changed URL, missing images, estimates or unsupported values" do
    food.update!(image_url: "https://cdn.barbora.lt/products/changed.png")
    expect(Catalog::Duplicates.compatible?(food, product.merge(fingerprint: similar))).to be(false)
    food.update!(image_url: nil)
    expect(described_class.distances(similar, [ food ])).to eq({})
    food.update!(image_url: source)
    expect(Catalog::Duplicates.compatible?(food, product.merge(fingerprint: similar, salt_per_100g: 1))).to be(false)
    expect(Catalog::Duplicates.compatible?(food, product.merge(fingerprint: nil))).to be(false)
    expect(Catalog::Duplicates.compatible?(food, product.except(*Item::NUTRIENTS).merge(fingerprint: photo))).to be(false)
  end

  it "uses a matching photo and distinctive word to hold a different description for review only" do
    food.update!(name: "Pieniškas batonėlis VILVI, 45 g")
    other = product.merge(name: "Desertas VILVI, 45 g")
    expect(Catalog::Duplicates.new.candidates(other)).to be_empty
    CatalogPhoto.create!(url_key: CatalogPhoto.key(url), fingerprint: similar)
    expect { expect(prepare(other).call).to eq("review") }.not_to change(Item, :count)
    expect(food.store_items).to be_empty
  end

  it "lets contradictory photos veto an otherwise exact name and label" do
    CatalogPhoto.create!(url_key: CatalogPhoto.key(url), fingerprint: different)
    expect(prepare(product.merge(name: food.name)).call).to eq("review")
    expect(food.store_items).to be_empty
  end

  it "keeps pack sizes, counts, percentages and flavors distinct even when stock photos repeat" do
    data = product.merge(fingerprint: photo)
    index = Catalog::Duplicates.new
    expect(index.candidates(data.merge(package_weight_grams: 50, name: "KARUMS aviečių varškės sūrelis 50g"))).to be_empty
    expect(index.candidates(data.merge(package_count: 2))).to be_empty
    expect(index.candidates(data.merge(name: "KARUMS braškių varškės sūrelis, 45 g"))).to be_empty
    food.update!(name: "Varškė KARUMS 9 %")
    expect(Catalog::Duplicates.new.candidates(data.merge(name: "KARUMS varškė 5 %"))).to be_empty
    first = Catalog::ProductName.new("KARUMS", data)
    expect(described_class.possible?(first, Catalog::ProductName.new("KARUMS", package_volume_ml: 45))).to be(false)
    expect(described_class.possible?(first, Catalog::ProductName.new("KARUMS", package_count: 1))).to be(false)
  end

  it "skips image work for unavailable listings and falls back when downloads fail" do
    expect(prepare(product.merge(price: { available: false })).call).to eq("unavailable")
    allow_any_instance_of(Retail::Client).to receive(:download).and_raise(Retail::Client::Failure)
    expect(prepare(product.merge(name: food.name)).call).to eq("linked")
  end
end
