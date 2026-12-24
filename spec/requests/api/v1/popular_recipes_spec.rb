require "rails_helper"

RSpec.describe "Recipe discovery" do
  let(:path) { "/api/v1/public_recipes" }
  let!(:a) { create(:recipe, visibility: "public") }
  let!(:b) { create(:recipe, visibility: "public") }

  it "searches public names and descriptions with literal, accent-insensitive text" do
    a.update!(name: "Sūris_9%", description: "Šviežia varškė")
    b.update!(name: "Surisx90")
    create(:recipe, name: "Sūris_9%", description: "Šviežia varškė")
    [ "SURIS_9%", "sviezia varske", "Varškė" ].each do |term|
      get path, params: { search: term }
      expect(json["recipes"].pluck("id")).to eq([ a.id ])
    end
  end

  it "combines Lithuanian text and all requested ingredients before paging" do
    a.update!(description: "Varškės apkepas")
    first = create(:recipe_item, recipe: a)
    second = create(:recipe_item, recipe: a)
    create(:recipe_item, recipe: b, item: first.item)
    ids = [ first.item_id, second.item_id ].join(",")
    get path, params: { search: "varškės", item_ids: ids, per_page: 1 }
    expect(json["recipes"].pluck("id")).to eq([ a.id ])
    get path, params: { item_ids: ids }
    expect(json["pagination"]["total_entries"]).to eq(1)
    get path, params: { search: "no such recipe" }
    expect(json["recipes"]).to be_empty
    get path, params: { item_ids: "1,x" }
    expect(response).to have_http_status(:bad_request)
  end

  it "checks inclusive whole-batch limits and excludes incomplete totals" do
    item = create(:item, protein_per_100g: 25, fiber_per_100g: nil)
    line = create(:recipe_item, recipe: a, item: item, grams: 200)
    create(:recipe_item, recipe: b, item: create(:item, protein_per_100g: 49.99), grams: 100)
    get path, params: { min_protein: 50, max_protein: 50, max_fat: 3 }
    expect(json["recipes"].pluck("id")).to eq([ a.id ])
    get path, params: { min_fiber: 0 }
    expect(json["recipes"].pluck("id")).to eq([ b.id ])
    line.update!(grams: 100)
    get path, params: { min_protein: 50 }
    expect(json["recipes"]).to be_empty
    [ { min_salt: -1 }, { max_fat: "xx" }, { min_calories: 100, max_calories: 50 } ].each do |params|
      get path, params: params
      expect(response).to have_http_status(:bad_request)
    end
  end

  it "counts distinct favorites, includes zeroes and keeps private recipes out" do
    private_recipe = create(:recipe)
    private_recipe.user.favorite_recipes.create!(recipe: private_recipe)
    vote = create(:user).favorite_recipes.create!(recipe: b)
    get path, params: { per_page: 1 }
    expect(json["pagination"]["total_entries"]).to eq(2)
    expect(json["recipes"].first).to include("id" => b.id, "favorite_count" => 1)
    vote.destroy!
    get path
    expect(json["recipes"].pluck("id")).to eq([ a.id, b.id ])
    b.update!(deleted_at: Time.current)
    get path
    expect(json["recipes"].pluck("id")).to eq([ a.id ])
  end
end
