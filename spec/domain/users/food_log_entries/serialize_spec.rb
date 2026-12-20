require "rails_helper"

RSpec.describe Users::FoodLogEntries::Serialize do
  it "serializes an item with numeric grams and an ISO date" do
    entry = create(:food_log_entry, grams: 20.25)
    expect(described_class.for(entry: entry)).to eq(
      id: entry.id, meal: nil, user_id: entry.user_id, grams: 20.25, eaten_on: entry.eaten_on.iso8601,
      nutrition: { "calories" => 25.0, "carbohydrate" => 2.49, "fat" => 0.0, "fiber" => 0.25, "protein" => 0.0, "salt" => 0.0 },
      item: Items::Serialize.for(item: entry.item), recipe: nil
    )
  end

  it "serializes a recipe without an item" do
    entry = create(:food_log_entry, :for_recipe)
    expect(described_class.for(entry: entry)).to include(item: nil, recipe: Users::Recipes::Serialize.for(recipe: entry.recipe))
  end
end
