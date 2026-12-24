require "rails_helper"

RSpec.describe "Recipe discovery" do
  let(:path) { "/api/v1/public_recipes" }
  let!(:a) { create(:recipe, visibility: "public") }
  let!(:b) { create(:recipe, visibility: "public") }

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
