require "rails_helper"

RSpec.describe Catalog::PackRepair do
  let(:store) { create(:store, source: "lastmile") }
  let(:food) { create(:item, name: "PASAKA, 67 g", package_volume_ml: 90) }
  let!(:listing) { create(:store_item, item: food, store: store) }

  it "previews, then repairs both records exactly once" do
    create(:store_item, store: store, item: create(:item, name: "Juice", package_volume_ml: 250))
    listing.update!(original_name: "PASAKA,\u00a067 g")
    preview = described_class.call
    expect(preview).to contain_exactly(hash_including(id: food.id, package_weight_grams: 67))
    expect(food.reload.package_weight_grams).to be_nil
    expect(described_class.call(apply: true)).to eq(preview)
    expect(food.reload.package_weight_grams).to eq(67)
    expect(listing.reload.package_weight_grams).to eq(67)
    expect(described_class.call(apply: true)).to be_empty
  end

  it "respects manual names, incompatible listings and unconfirmed volumes" do
    food.update!(name: "Renamed")
    expect(described_class.call).to be_empty
    food.update!(name: listing.original_name, package_volume_ml: nil)
    expect(described_class.call).to be_empty
    food.update!(package_volume_ml: 90)
    create(:store_item, item: food, package_weight_grams: 72)
    expect(described_class.call).to be_empty
  end
end
