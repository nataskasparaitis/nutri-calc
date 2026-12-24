require "rails_helper"

RSpec.describe "Public recipe links" do
  let(:recipe) { create(:recipe, visibility: "public", description: "Simple") }
  let(:path) { "/api/v1/public_recipes/#{recipe.id}" }

  it "returns only public fields to anonymous and signed-in viewers" do
    create(:recipe_item, recipe: recipe, grams: 100)
    get path
    expect(json["recipe"].keys).to contain_exactly("id", "name", "description", "ingredients", "total", "weight_grams")
    expect(json.dig("recipe", "ingredients", 0, "grams")).to eq(100)
    sign_in_as(create(:user))
    get path
    expect(response).to have_http_status(:ok)
    recipe.update!(visibility: "private")
    get path
    expect(response).to have_http_status(:not_found)
    missing = json
    recipe.update!(visibility: "public", deleted_at: Time.current)
    get path
    expect(json).to eq(missing)
    get "/api/v1/public_recipes/999999999"
    expect(json).to eq(missing)
  end
end
