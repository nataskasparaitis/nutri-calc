require "rails_helper"

RSpec.describe "Public recipe links" do
  let(:recipe) { create(:recipe, visibility: "public", description: "Simple") }
  let(:path) { "/api/v1/public_recipes/#{recipe.id}" }

  it "serializes favorite creation with visibility updates and removes other viewers on unpublish" do
    viewer = create(:user)
    sign_in_as(viewer)
    favorites = "/api/v1/users/#{viewer.id}/favorite_recipes"
    get "#{favorites}/membership", params: { recipe_id: recipe.id }
    expect(json["favorite_id"]).to be_nil
    post favorites, params: { recipe_id: recipe.id }
    id = json.dig("favorite_recipe", "id")
    post favorites, params: { recipe_id: recipe.id }
    expect(response).to have_http_status(:bad_request)
    get "#{favorites}/membership", params: { recipe_id: recipe.id }
    expect(json["favorite_id"]).to eq(id)
    owner = recipe.user
    owner.favorite_recipes.create!(recipe: recipe)
    Users::Recipes::Update.for(user: owner, user_id: owner.id, id: recipe.id, attributes: { visibility: "private" })
    expect(owner.favorite_recipes.count).to eq(1)
    expect(viewer.favorite_recipes.count).to eq(0)
    post favorites, params: { recipe_id: recipe.id }
    expect(response).to have_http_status(:not_found)
  end

  it "returns only public fields to anonymous and signed-in viewers" do
    create(:recipe_item, recipe: recipe, grams: 100)
    get path
    expect(json["recipe"].keys).to contain_exactly("id", "name", "description", "ingredient_image_urls", "ingredients", "total", "weight_grams")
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
