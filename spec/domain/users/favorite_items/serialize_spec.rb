require "rails_helper"

RSpec.describe Users::FavoriteItems::Serialize do
  let(:user) { create(:user) }
  let(:item) { create(:item) }
  let(:favorite) { create(:favorite_item, user: user, item: item) }

  it "exposes the membership ID and catalog details" do
    expected = Items::Serialize.for(item: item).merge(favorite_count: 1, ingredient_version: item.ingredient_version)
    expect(described_class.for(favorite_item: favorite)).to eq(id: favorite.id, item: expected)
  end
end
