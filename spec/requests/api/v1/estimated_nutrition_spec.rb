require "rails_helper"

RSpec.describe "Estimate attribution" do
  it "returns the source alongside portions and public recipe ingredients" do
    source = { "name" => "Banana, raw (06.525)", "url" => "https://www.matvaretabellen.no/en/banana-raw/" }
    item = create(:item, nutrition_estimate: source)
    recipe = create(:recipe, visibility: "public")
    create(:recipe_item, recipe: recipe, item: item)
    get "/api/v1/items/#{item.id}/nutrition", params: { grams: 75 }
    expect(json["nutrition_estimate"]).to eq(source)
    get "/api/v1/public_recipes/#{recipe.id}"
    expect(json.dig("recipe", "ingredients", 0, "estimate")).to eq(source)
    expect(Catalog::Duplicates.compatible?(item, {})).to be(false)
  end
end
