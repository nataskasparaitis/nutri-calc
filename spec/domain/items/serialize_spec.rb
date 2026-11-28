require "rails_helper"

RSpec.describe Items::Serialize do
  subject(:result) { described_class.for(item: item) }

  let(:creator) { build(:user, id: 3) }
  let(:item) do
    build(
      :item,
      id: 7,
      creator: creator,
      image_url: "https://example.com/images/apple.png",
      name: "Apple",
      calories_per_100g: 52,
      fat_per_100g: 0.2,
      carbohydrate_per_100g: 14,
      fiber_per_100g: 2.4,
      protein_per_100g: 0.3,
      salt_per_100g: 0
    )
  end

  it "returns the item's fields" do
    expect(result).to eq(
      id: 7,
      creator_id: 3,
      image_url: "https://example.com/images/apple.png",
      name: "Apple",
      calories_per_100g: 52.0,
      fat_per_100g: 0.2,
      carbohydrate_per_100g: 14.0,
      fiber_per_100g: 2.4,
      protein_per_100g: 0.3,
      salt_per_100g: 0.0
    )
  end

  it "returns the nutrients as numbers, so JSON doesn't turn them into text" do
    nutrients = result.slice(:calories_per_100g, *Item::GRAMS_PER_100G).values
    expect(nutrients).to all(be_a(Float))
  end

  context "when the item has no creator or image" do
    let(:item) { build(:item, creator: nil, image_url: nil) }

    it "returns nil for both" do
      expect(result).to include(creator_id: nil, image_url: nil)
    end
  end
end
