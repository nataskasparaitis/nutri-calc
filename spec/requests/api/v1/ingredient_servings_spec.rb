require "rails_helper"

RSpec.describe "Diary ingredient servings" do
  let(:user) { create(:user) }
  let(:recipe) { create(:recipe, user: user) }
  let(:bread) do
    create(:item, serving_name: "Slice", serving_grams: 25, calories_per_100g: 200,
      additional_servings: [ { "name" => "Roll", "grams" => 40 } ])
  end
  let(:slices) { { "serving_name" => "Slice", "serving_grams" => 25, "servings" => 4 } }
  let!(:line) { create(:recipe_item, recipe: recipe, item: bread, grams: 100, measure: slices) }
  let(:logs) { "/api/v1/users/#{user.id}/food_log_entries" }
  let(:base) { { recipe_id: recipe.id, eaten_on: "2026-03-16" } }
  let(:batch) { Nutrition::RecipeBatch.capture(recipe).details }

  before { sign_in_as(user) }

  def adjust(count, name = "Slice", version = batch[:version])
    { batch_version: version, ingredient_servings: { bread.id => { serving_name: name, servings: count } } }
  end

  it "uses the recipe's original slice weight and preserves the log when the catalog changes" do
    bread.update!(serving_grams: 30)
    expect(batch[:ingredients].sole["serving_sizes"].pluck("grams")).to eq([ 25, 40 ])
    post logs, params: base.merge(adjust(3)), as: :json
    expect(response).to have_http_status(:created)
    entry = json.fetch("food_log_entry")
    expect(entry["grams"]).to eq(75)
    expect(entry.dig("nutrition", "calories")).to eq(150)
    expect(entry.dig("batch", "ingredients").sole["measure"]).to eq(slices.merge("servings" => 3))

    bread.update!(serving_grams: 35, additional_servings: nil)
    patch "#{logs}/#{entry["id"]}", params: adjust(1.5, "Roll", entry.dig("batch", "version")), as: :json
    expect(response).to have_http_status(:ok)
    updated = json.fetch("food_log_entry")
    expect(updated["grams"]).to eq(60)
    expect(updated.dig("batch", "ingredients").sole["measure"]).to include("serving_name" => "Roll", "servings" => 1.5)
    patch "#{logs}/#{entry["id"]}", params: { batch_version: updated.dig("batch", "version"),
      ingredient_grams: { bread.id => 60 } }, as: :json
    expect(json.dig("food_log_entry", "batch", "ingredients").sole).not_to have_key("measure")
    expect(line.reload.amount).to eq(grams: 100, measure: slices)
  end

  it "allows skipping a measured ingredient alongside a weighed ingredient" do
    create(:recipe_item, recipe: recipe, grams: 45)
    post logs, params: base.merge(adjust(0)), as: :json
    expect(json.dig("food_log_entry", "grams")).to eq(45)
    expect(json.dig("food_log_entry", "batch", "ingredients").first["measure"]["servings"]).to eq(0)
  end

  it "rejects a stale serving definition even when the recipe uses grams" do
    line.update!(measure: nil)
    params = base.merge(adjust(2))
    bread.update!(serving_grams: 30)
    post logs, params: params, as: :json
    expect(response).to have_http_status(:conflict)
  end

  it "rejects invalid counts, units, duplicate amounts, unknown items and fractional hundredths" do
    bread.update!(additional_servings: [ { "name" => "Crumb", "grams" => 0.01 } ])
    [
      adjust(0), adjust(-1), adjust(0.001), adjust(4000), adjust(0.5, "Crumb"), adjust(1, "Unknown"),
      adjust(1).merge(ingredient_grams: { bread.id => 25 }),
      { ingredient_servings: { bread.id => 4 } }, { ingredient_servings: { bread.id => { servings: 1 } } },
      { ingredient_servings: { bread.id + 1 => { serving_name: "Slice", servings: 1 } } }
    ].each do |bad|
      post logs, params: base.merge(batch_version: batch[:version]).merge(bad), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(user.food_log_entries).to be_empty
  end
end
