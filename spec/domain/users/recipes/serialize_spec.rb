require "rails_helper"

RSpec.describe Users::Recipes::Serialize do
  it "returns the recipe's id, user_id and name" do
    recipe = build(:recipe, id: 7, user: build(:user, id: 3), name: "Pizza")
    expect(described_class.for(recipe: recipe)).to eq(visibility: "private", id: 7, user_id: 3, name: "Pizza")
  end
end
