require "rails_helper"

RSpec.describe "Api::V1::Users::FavoriteRecipes" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  let(:path) { "#{root}/favorite_recipes" }
  let(:recipe) { create(:recipe, user: user, cooked_weight_grams: 100, serving_grams: 25, serving_name: "slice") }

  before { log_in }

  it "returns only visible memberships for the requested page" do
    other = create(:recipe, visibility: "public")
    saved = user.favorite_recipes.create!(recipe: recipe)
    user.favorite_recipes.create!(recipe: other)
    other.update!(visibility: "private")
    get "#{path}/membership", params: { recipe_ids: "#{recipe.id},#{other.id}" }
    expect(response.parsed_body.fetch("memberships")).to eq(recipe.id.to_s => saved.id)
    get "#{path}/membership", params: { recipe_ids: "1,x" }
    expect(response).to have_http_status(:bad_request)
  end

  it "saves an owned recipe once and removes the favorite independently" do
    post path, params: { recipe_id: recipe.id }
    expect(response).to have_http_status(:created)
    id = response.parsed_body.dig("favorite_recipe", "id")
    post path, params: { recipe_id: recipe.id }
    expect(response).to have_http_status(:bad_request)
    get path
    expect(response.parsed_body.fetch("favorite_recipes").sole.dig("recipe", "id")).to eq(recipe.id)
    delete "#{path}/#{id}"
    expect(response).to have_http_status(:no_content)
    expect(recipe.reload).to be_persisted
    post path, params: { recipe_id: recipe.id }
    delete "#{root}/recipes/#{recipe.id}"
    expect(user.favorite_recipes).to be_empty
  end

  it "rejects inaccessible recipes and memberships" do
    other = create(:recipe)
    expect(FavoriteRecipe.new(user: user, recipe: other)).not_to be_valid
    expect(FavoriteRecipe.new(user: user)).not_to be_valid
    post path, params: { recipe_id: other.id }
    expect(response).to have_http_status(:not_found)
    delete "#{path}/#{other.user.favorite_recipes.create!(recipe: other).id}"
    expect(response).to have_http_status(:not_found)
    get "/api/v1/users/0/favorite_recipes"
    expect(response).to have_http_status(:forbidden)
  end

  it "copies only a still-public, loggable recipe into the caller's private library" do
    source = create(:recipe, visibility: "public", cooked_weight_grams: 250)
    url = "#{root}/recipes/#{source.id}/duplicate"
    post url, params: { name: "Shared" }
    expect(response).to have_http_status(:not_found)
    source.recipe_items.create!(item: item, grams: 200)
    post url, params: { name: "Shared" }
    expect(response).to have_http_status(:created)
    copy = user.recipes.find(json.dig("recipe", "id"))
    expect(copy).to have_attributes(visibility: "private", cooked_weight_grams: 250)
    expect(copy.recipe_items.sole).to have_attributes(item: item, grams: 200)
    expect(source.reload.visibility).to eq("public")
    source.update!(visibility: "private")
    post url, params: { name: "Hidden" }
    expect(response).to have_http_status(:not_found)
  end

  it "duplicates serving data and independent ingredients, rolling back invalid copies" do
    original = create(:recipe_item, recipe: recipe, item: item)
    url = "#{root}/recipes/#{recipe.id}/duplicate"
    post url, params: { name: "New pie" }
    expect(response).to have_http_status(:created)
    copy = user.recipes.find(response.parsed_body.dig("recipe", "id"))
    expect(copy).to have_attributes(serving_grams: 25, cooked_weight_grams: 100)
    expect(copy.recipe_items.sole).to have_attributes(item: item, grams: original.grams)
    copy.recipe_items.sole.destroy!
    expect(original.reload).to be_persisted
    item.update!(deleted_at: Time.current)
    expect { post url, params: { name: "Invalid pie" } }.not_to change(Recipe, :count)
    expect(response).to have_http_status(:bad_request)
    post "/api/v1/users/0/recipes/#{recipe.id}/duplicate", params: { name: "Other" }
    expect(response).to have_http_status(:forbidden)
  end
end
