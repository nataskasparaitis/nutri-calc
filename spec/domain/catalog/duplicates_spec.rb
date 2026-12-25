require "rails_helper"

RSpec.describe Catalog::Duplicates do
  subject(:index) { described_class.new }

  let!(:food) { create(:item, name: "Rasa limonadas 500 g", package_weight_grams: 500) }
  let(:data) { food.attributes.symbolize_keys.merge(name: "Limonadas Rasa, 0,5 kg") }

  it "reports candidate groups, their differences and no retired pairs" do
    other = create(:item, name: data[:name], package_weight_grams: 500, salt_per_100g: 2)
    create(:item, name: "Rasa limonadas 300 g", package_weight_grams: 300)
    expect(index.report).to eq([ { items: [ food, other ].map { |i| { id: i.id, name: i.name } }, differences: [ :salt_per_100g ] } ])
    other.update!(deleted_at: Time.current)
    expect(index.report).to be_empty
  end

  it "recognizes new arrivals and ignores stale names" do
    expect(index.candidates(data)).to eq([ food ])
    food.update!(name: "Different")
    fresh = create(:item, name: data[:name], package_weight_grams: 500)
    expect(index.candidates(data)).to eq([ fresh ])
  end

  it "requires a known pack and corroborating nutrients with no contradictory evidence" do
    expect(described_class.compatible?(food, data)).to be(true)
    expect(described_class.compatible?(food, data.merge(package_weight_grams: 50))).to be(false)
    expect(described_class.compatible?(food, data.merge(barcode: "4006381333931"))).to be(false)
    expect(described_class.compatible?(food, data.merge(salt_per_100g: 2))).to be(false)
    expect(described_class.compatible?(food, data.slice(:name, :package_weight_grams))).to be(false)
    food.deleted_at = Time.current
    expect(described_class.compatible?(food, data)).to be(false)
  end
end
