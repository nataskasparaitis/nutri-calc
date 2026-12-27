require "rails_helper"

RSpec.describe "Volume labels in recipe nutrition" do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let(:sauce) do
    create(:item, **Item::NUTRIENTS.index_with(nil), package_volume_ml: 85,
      calories_per_100ml: 19, fat_per_100ml: 0.5, carbohydrate_per_100ml: 2.5, protein_per_100ml: 0.6, salt_per_100ml: 10)
  end
  let(:nutrition) { "/api/v1/users/#{user.id}/recipes/#{recipe.id}/nutrition" }
  let(:logs) { "/api/v1/users/#{user.id}/food_log_entries" }

  before do
    sign_in_as(user)
    create(:recipe_item, recipe: recipe, item: sauce, grams: 10)
  end

  it "distinguishes an unavailable conversion from nutrients that are actually missing" do
    get nutrition
    line = json.dig("batch", "ingredients").sole
    expect(line["volume_label"]).to eq("package_volume_ml" => 85,
      "per_100ml" => { "calories" => 19, "fat" => 0.5, "carbohydrate" => 2.5, "protein" => 0.6, "salt" => 10 })
    expect(line["per_100g"].values).to all(be_nil)
    expect(json["total"].values).to all(be_nil)
    version = json.dig("batch", "version")

    sauce.update!(salt_per_100ml: 0, fat_per_100ml: nil, package_volume_ml: nil, package_weight_grams: 100)
    get nutrition
    expect(json.dig("batch", "version")).not_to eq(version)
    label = json.dig("batch", "ingredients").sole.fetch("volume_label")
    expect(label).to include("package_weight_grams" => 100)
    expect(label.fetch("per_100ml")).to include("salt" => 0, "fat" => nil)
    sauce.update!(**Item::VOLUME_NUTRIENTS.index_with(nil), package_weight_grams: nil, package_volume_ml: 85)
    get nutrition
    expect(json.dig("batch", "ingredients").sole).not_to have_key("volume_label")
  end

  it "uses a corrected gram label on a bottle sold by volume without inventing a weight" do
    sauce.update!(**Item::VOLUME_NUTRIENTS.index_with(nil),
      calories_per_100g: 18, fat_per_100g: 0.5, carbohydrate_per_100g: 2.5, protein_per_100g: 0.6, salt_per_100g: 10)
    get nutrition
    expect(json.dig("batch", "ingredients").sole).not_to have_key("volume_label")
    expect(json["total"]).to eq("calories" => 1.8, "fat" => 0.05, "carbohydrate" => 0.25, "protein" => 0.06, "salt" => 1)
    post logs, params: { recipe_id: recipe.id, grams: 10, eaten_on: "2026-03-16" }, as: :json
    expect(json.dig("food_log_entry", "nutrition")).to include("calories" => 1.8, "salt" => 1)
  end

  it "keeps the original reason in saved entries and converts new portions with a verified pack weight" do
    post logs, params: { recipe_id: recipe.id, grams: 10, eaten_on: "2026-03-16" }, as: :json
    entry = json.fetch("food_log_entry")
    expect(entry["nutrition"].values).to all(be_nil)

    sauce.update!(package_weight_grams: 100)
    get nutrition
    expect(json.dig("batch", "ingredients").sole).not_to have_key("volume_label")
    expect(json.fetch("total")).to include("calories" => 1.62, "salt" => 0.85)
    get "#{logs}/#{entry.fetch("id")}"
    expect(json.dig("food_log_entry", "batch")).to eq(entry.fetch("batch"))
    expect(json.dig("food_log_entry", "batch", "ingredients", 0, "volume_label", "per_100ml", "calories")).to eq(19)
  end
end
