# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Import do
  let(:url) { "https://www.hesburger.lt/gaminiai/test/a" }
  let(:row) do
    Item::PORTION_NUTRIENTS.index_with(1).merge(name: "Hesburger · Test", menu_url: url, restaurant: "Hesburger",
      category: "restaurants", nutrition_source: { "status" => "imported" }, image_url: "https://example.org/item.jpg")
  end
  let(:source) { instance_double(Menus::Hesburger, read: [ row ], skipped: []) }

  def publish
    described_class.new(source, apply: true).call.fetch(:counts)
  end

  it "previews without writes and refreshes the same item only when changed" do
    expect { described_class.new(source).call }.not_to change(Item, :count)
    expect(publish).to eq(created: 1)
    item = Item.find_by!(menu_url: url)
    expect(publish).to eq(unchanged: 1)
    row.merge!(image_url: nil, calories_per_portion: 7)
    expect(publish).to eq(updated: 1)
    expect(item.reload.calories_per_portion).to eq(7)
    expect(item.image_url).to eq("https://example.org/item.jpg")
    row.delete(:protein_per_portion)
    expect(publish).to eq(protected: 1)
    row[:protein_per_portion] = 2
    item.update!(nutrition_source: { status: "manual" })
    expect(publish).to eq(protected: 1)
    item.update!(nutrition_source: nil, deleted_at: Time.current)
    expect(publish).to eq(protected: 1)
  end

  it "reports conflicting names without taking over an unrelated row" do
    Item.create!(row.merge(menu_url: nil))
    expect(publish).to eq(conflict: 1)
    expect(source.skipped.first[:url]).to eq(url)
  end

  it "keeps the previous weighed panel if an import loses its reference" do
    item = Item.create!(row.except(*Item::PORTION_NUTRIENTS).merge(nutrition_source: { "unit" => "g" }, calories_per_100g: 140))
    expect(publish).to eq(protected: 1)
    expect(item.reload.calories_per_100g).to eq(140)
  end

  it "fails on an empty menu" do
    allow(source).to receive(:read).and_return([])
    expect { publish }.to raise_error("No usable menu items found")
  end
end
