require "rails_helper"

RSpec.describe Catalog::NutritionFill do
  let(:food) { create(:item, name: "Rye bread", carbohydrate_per_100g: nil) }
  let(:store) { Store.find_or_create_by!(source: "rimi", area: "") }
  let(:url) { product_url("123") }
  let(:listing) { create(:store_item, item: food, store: store, source_url: url, external_id: "123") }

  def fill(values, preview: false)
    described_class.new(food, source: "rimi", name: food.name, url: url, nutrients: values).call(dry_run: preview)
  end

  it "skips complete labels on either basis and checks missing values even when other values are zero" do
    water = Item.create!(name: "Water", **Item::VOLUME_NUTRIENTS.index_with(0))
    drink = create(:store_item, item: water, store: store)
    bread = listing
    scope = StoreItem.confirmed.where(store: store)
    expect(Catalog::RecoverNutrition.scope(scope)).to contain_exactly(bread)

    food.update!(carbohydrate_per_100g: 0)
    water.update!(salt_per_100ml: nil)
    expect(Catalog::RecoverNutrition.scope(scope)).to contain_exactly(drink)
  end

  it "recovers only missing fields from an exact, linked label across stores" do
    CatalogSnapshot.capture!(create(:store_item, item: food))
    listing
    create(:store_item, store: store)
    data = { source_url: url, external_id: "123", name: food.name, carbohydrate_per_100g: 0, calories_per_100g: 123.45 }
    allow(Retail::Rimi).to receive(:read).with(url).and_return(data)
    run = CatalogRun.reserve!(user: create(:user, admin: true), store: store, operation: "recover_nutrition", dry_run: false)
    expect { Catalog::Launch.perform(run.id) }.not_to change(ItemPrice, :count)
    expect(run.entries.sole.outcome).to eq("filled")
    expect(food.reload.carbohydrate_per_100g).to eq(0)
    expect(NutritionMatch.sole).to have_attributes(source_url: url, state: "filled", additions: { "carbohydrate_per_100g" => 0 })
    expect(fill(data)).to eq("unchanged")
    expect(fill(data.merge(carbohydrate_per_100g: 7))).to eq("unchanged")
    food.update!(carbohydrate_per_100g: nil)
    expect(fill({ carbohydrate_per_100g: 3 })).to eq("review")
    expect(NutritionMatch.last.reason).to eq("previously_cleared")
  end

  it "previews without writing, validates label values and handles changed or retired items" do
    expect(fill({ carbohydrate_per_100g: 3 }, preview: true)).to eq("filled")
    expect(food.reload.carbohydrate_per_100g).to be_nil
    expect(fill({})).to eq("unchanged")
    [ -1, 200, "1.5", 1.234, Float::INFINITY ].each do |bad|
      expect(fill({ carbohydrate_per_100g: bad })).to eq("review")
    end
    expect(fill({ carbohydrate_per_100g: 1, calories_per_100ml: 100 })).to eq("review")
    expect(fill({ protein_per_100g: 80, fat_per_100g: 31 })).to eq("review")
    food.update!(deleted_at: Time.current)
    expect(fill({ carbohydrate_per_100g: 1 })).to eq("review")
    expect(NutritionMatch.count).to be_zero
  end

  it "records one proposal per conflict and preserves manual corrections and zeroes" do
    data = { fat_per_100g: 1, carbohydrate_per_100g: 2 }
    expect(fill(data)).to eq("review")
    expect(fill(data)).to eq("unchanged")
    expect(NutritionMatch.sole).to have_attributes(state: "pending", reason: "different_values")
    food.update!(carbohydrate_per_100g: 3)
    CatalogSnapshot.capture!(listing)
    food.update!(carbohydrate_per_100g: nil)
    expect(fill({ carbohydrate_per_100g: 4 })).to eq("review")
    expect(NutritionMatch.last.reason).to eq("previously_cleared")
    expect(food.reload.carbohydrate_per_100g).to be_nil
    expect(food.fat_per_100g).to eq(0)
  end

  it "never mixes labels across units" do
    expect(fill({ protein_per_100ml: 1 })).to eq("review")
    food.update!(Item::NUTRIENTS.index_with(nil))
    expect(fill({ calories_per_100ml: 190 })).to eq("filled")
    expect(fill({ protein_per_100g: 2 })).to eq("review")
    expect(NutritionMatch.where(reason: "different_units").count).to eq(2)
  end
end
