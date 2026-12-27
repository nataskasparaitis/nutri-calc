require "rails_helper"

RSpec.describe Catalog::Publisher do
  let(:store) { create(:store) }
  let(:run) { build_run(false) }
  let(:publisher) { described_class.new(run) }
  let(:food) { create(:item, name: "Lydytas sūrelis VILVI, 100 g", package_weight_grams: 100) }
  let(:data) do
    { external_id: "11", source_url: "https://example.com/product/11", price: { price_cents: 159 },
      name: "VILVI lyd. surelis,100g", package_weight_grams: 100, calories_per_100g: 123.45,
      fat_per_100g: 0, protein_per_100g: 0, carbohydrate_per_100g: 12.3, salt_per_100g: 0.01 }
  end

  def build_run(preview)
    CatalogRun.new(store: store, user: create(:user, admin: true), dry_run: preview)
  end

  def publish(record)
    publisher.call(record, Time.current)
  end

  it "previews and links abbreviated names without overwriting the original food or its prices" do
    old = create(:store_item, item: food)
    price = create(:item_price, store_item: old)
    original = food.reload.attributes
    expect(described_class.new(build_run(true)).call(data, Time.current)).to eq("linked")
    expect(food.store_items.reload).to eq([ old ])
    expect { expect(publish(data)).to eq("linked") }.not_to change(Item, :count)
    expect(food.reload.attributes).to eq(original)
    expect(old.item_prices.reload).to eq([ price ])
    listing = food.store_items.find_by!(store: store)
    expect(listing.original_name).to eq(data[:name])
    expect(listing.item_prices.sole.price_cents).to eq(159)
    expect(described_class.new(run).call(data, Time.current)).to eq("existing")
    expect(publish(data.merge(external_id: "12"))).to eq("review")
    expect(listing.item_prices.reload.count).to eq(1)
  end

  it "recognizes 100 ml labels and refuses to replace a corrected carton value" do
    drink = data.except(*Item::NUTRIENTS, :package_weight_grams).merge(
      name: "Įv. vaisių sulčių gėrimas CIDO FRUTTO, 1,5 l", package_volume_ml: 1500,
      calories_per_100ml: 32, fat_per_100ml: 0, protein_per_100ml: 0, carbohydrate_per_100ml: 8)
    item = Item.create!(drink.slice(*Retail::Publish::FIELDS).merge(
      name: "Įvairių vaisių sulčių gėrimas CIDO FRUTTO, 1500 ml", calories_per_100ml: 20, carbohydrate_per_100ml: 5))
    expect(publish(drink)).to eq("review")
    expect(publish(drink.except(*Item::VOLUME_NUTRIENTS).merge(data.slice(*Item::NUTRIENTS)))).to eq("review")
    expect(publish(drink.merge(calories_per_100ml: 20, carbohydrate_per_100ml: 5))).to eq("linked")
    expect(item.store_items.sole.store).to eq(store)
  end

  it "picks up a confirmed name added by another worker and ignores detached aliases" do
    food.update!(name: "Tepamas VILVI sūris, 100 g")
    preview = described_class.new(build_run(true))
    expect(preview.call(data, Time.current)).to eq("created")
    listing = create(:store_item, item: food, original_name: data[:name])
    expect(preview.call(data, Time.current)).to eq("linked")
    listing.update!(item: nil)
    expect(preview.call(data, Time.current)).to eq("created")
    create(:item, :deleted, name: data[:name], package_weight_grams: 100)
    listing.update!(item: food)
    expect(described_class.new(run).call(data, Time.current)).to eq("linked")
    expect(food.store_items.reload.count).to eq(2)
  end

  it "holds multiple candidates and never recreates a retired food" do
    other = create(:item, name: "VILVI sūrelis lydytas 100g", package_weight_grams: 100)
    food
    expect(publish(data)).to eq("review")
    other.update!(deleted_at: Time.current)
    food.update!(deleted_at: Time.current)
    expect(publish(data)).to eq("review")
    expect(StoreItem.where(store: store)).to be_empty
  end

  it "requires a specific product name and checks aliases against variant changes" do
    food.update!(name: "Pienas 100 g")
    expect(publish(data.merge(name: "Pienas"))).to eq("review")
    food.update!(name: "VILVI sūrelis be laktozės")
    create(:store_item, item: food, original_name: data[:name])
    expect(publish(data)).to eq("review")
  end

  it "holds the same printed pack after a shop rounds the weight, without changing either value" do
    food.update!(name: "HALLS EXTRA STRONG, 33,5 g", package_weight_grams: 33.5)
    expect(publish(data.merge(name: food.name, package_weight_grams: 34))).to eq("review")
    expect(food.reload.package_weight_grams).to eq(33.5)
    expect(publish(data.merge(name: "HALLS EXTRA STRONG, 50 g", package_weight_grams: 50))).to eq("created")
  end

  it "keeps the multiplier in a store title while dropping a trailing footnote" do
    pack = data.except(:package_weight_grams).merge(
      name: "Alus ORIGINAL 4*0,5 l*", package_count: 4, package_volume_ml: 2000)
    expect(publish(pack)).to eq("created")
    listing = StoreItem.find_by!(store: store)
    expect(listing.item.name).to eq("Alus ORIGINAL 4 × 0,5 l")
    expect(listing.original_name).to eq(pack[:name])
    expect(publish(pack.merge(external_id: "other", name: "ORIGINAL alus 4 x 500 ml"))).to eq("review")
  end

  it "holds a shortened or inflected description, even with no label" do
    food.update!(name: "KARUMS varškės sūrelis su avietėmis, 100 g")
    expect(publish(data.except(*Item::NUTRIENTS).merge(name: "Glaistytas aviečių varškės sūrelis KARUMS"))).to eq("review")
    expect(publish(data.merge(name: "KARUMS varšk. sūrel. su avietėmis"))).to eq("review")
    expect(StoreItem.where(store: store)).to be_empty
  end

  it "holds a partial name only with supporting label values or the same photo" do
    food.update!(name: "Skrudinta malta kava PUPA CLASSIC, 100 g")
    short = data.merge(name: "Kava PUPA CLASSIC, 100g")
    expect(publish(short.merge(calories_per_100g: 125, salt_per_100g: nil))).to eq("review")
    expect(publish(short.except(*Item::NUTRIENTS).merge(image_url: food.image_url))).to eq("review")
    expect(publish(short.merge(calories_per_100g: 300))).to eq("created")
  end

  it "does not suppress another shop SKU based solely on a partial name and a similar panel" do
    create(:store_item, store: store, item: food)
    expect(publish(data.merge(name: "Lydytas sūrelis VILVI su grybais"))).to eq("created")
  end

  it "does not auto-link missing packs, estimates, unsupported codes or different nutrition bases" do
    food
    expect(publish(data.merge(barcode: "4006381333931"))).to eq("review")
    expect(publish(data.merge(calories_per_100ml: 123))).to eq("review")
    expect(publish(data.except(*Item::NUTRIENTS))).to eq("review")
    food.update_column(:nutrition_estimate, { source: "composition" })
    expect(publish(data)).to eq("review")
    food.update_column(:nutrition_estimate, nil)
    food.update!(package_weight_grams: nil, name: "VILVI lydytas sūrelis")
    expect(described_class.new(run).call(data.except(:package_weight_grams).merge(name: "Lyd. sūrelis VILVI"), Time.current)).to eq("review")
  end
end
