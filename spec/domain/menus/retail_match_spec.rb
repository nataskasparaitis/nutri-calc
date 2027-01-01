# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::RetailMatch do
  let(:name) { described_class::LISTINGS.keys.first }
  let(:url) { described_class::LISTINGS.fetch(name).last }
  let(:row) do
    { name: name, restaurant: "Fresh Post", category: "restaurants", menu_url: "https://freshpost.lt/#test",
      nutrition_source: { "unit" => "portion", "status" => "imported" } }
  end

  it "publishes one scaled shop label, preserves manual changes and rejects competing matches" do
    expect(described_class.fill(row)).to eq(row)
    drink = create(:item, **Item::NUTRIENTS.index_with(nil), **Item::VOLUME_NUTRIENTS.index_with(0),
      package_volume_ml: 375, calories_per_100ml: 46, salt_per_100ml: 0.02)
    create(:store_item, item: drink, source_url: url)
    source = instance_double(Menus::FreshPost, read: [ row ], skipped: [])
    import = Menus::Import.new(source, apply: true)
    expect(import.call[:counts]).to eq(created: 1)
    item = Item.find_by!(menu_url: row[:menu_url])
    expect(item.calories_per_portion).to eq(172.5)
    expect(item.salt_per_portion).to eq(0.08)
    expect(item.nutrition_source).to include("grocery_id" => drink.id, "label_url" => url)
    expect(import.call[:counts]).to eq(unchanged: 1)
    item.mark_label_manual
    item.update!(calories_per_portion: 123)
    expect(import.call[:counts]).to eq(protected: 1)
    expect(item.reload.calories_per_portion).to eq(123)
    expect(described_class.fill(row.merge(package_volume_ml: 250))).not_to have_key(:calories_per_portion)
    expect(described_class.fill(row.merge(salt_per_portion: 0))).not_to have_key(:calories_per_portion)
    drink.update!(salt_per_100ml: nil)
    expect(described_class.fill(row)).to eq(row)
    create(:store_item, source_url: url)
    expect(described_class.fill(row)).to eq(row)
  end

  it "requires a single valid grocery barcode, matching weight and matching basis" do
    code = "4006381333931"
    bread = row.merge(nutrition_source: { "ean" => code }, package_weight_grams: 125)
    expect(described_class.fill(bread)).to eq(bread)
    item = create(:item, barcode: "0#{code}", package_weight_grams: 125, calories_per_100g: 200)
    expect(described_class.fill(bread)).to include(calories_per_portion: 250)
    expect(described_class.fill(bread.merge(package_weight_grams: 150))).not_to have_key(:calories_per_portion)
    item.update!(**Item::NUTRIENTS.index_with(nil), **Item::VOLUME_NUTRIENTS.index_with(1))
    expect(described_class.fill(bread)).to eq(bread)
    invalid = bread.merge(nutrition_source: { "ean" => "12345678" })
    expect(described_class.fill(invalid)).to eq(invalid)
  end

  it "uses published pack labels only at their original sizes" do
    jar = row.merge(package_weight_grams: 180, nutrition_source: { "ean" => "4779050812128" })
    expect(described_class.fill(jar)).to include(calories_per_portion: 1292.4)
    expect(described_class.fill(jar.merge(package_weight_grams: 90))).not_to have_key(:calories_per_portion)
    expect(described_class.fill(row.merge(name: described_class::BOTTLES.keys.first))).to include(calories_per_portion: 176.25)
    expect(described_class.fill(row.merge(name: "#{name} Zero"))).not_to have_key(:calories_per_portion)
  end
end
