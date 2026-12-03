require "rails_helper"

RSpec.describe Users::Recipes::RecipeItems::Serialize do
  subject(:result) { described_class.for(recipe_item: recipe_item) }

  let(:item) { build(:item, id: 3) }
  let(:recipe_item) { build(:recipe_item, id: 7, recipe: build(:recipe, id: 5), item: item, grams: 150) }

  it "returns the recipe item's fields with the item's details" do
    expect(result).to eq(
      id: 7,
      recipe_id: 5,
      grams: 150.0,
      item: Items::Serialize.for(item: item)
    )
  end

  it "returns the grams as a number, so JSON doesn't turn them into text" do
    expect(result[:grams]).to be_a(Float)
  end
end
