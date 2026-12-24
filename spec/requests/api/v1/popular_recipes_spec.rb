require "rails_helper"

RSpec.describe "Recipe discovery" do
  let(:path) { "/api/v1/public_recipes" }
  let!(:a) { create(:recipe, visibility: "public") }
  let!(:b) { create(:recipe, visibility: "public") }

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
