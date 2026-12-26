require "rails_helper"

RSpec.describe "Recipe categories" do
  let(:user) { create(:user) }
  let(:root) { "/api/v1/users/#{user.id}" }

  before { post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json }

  it "allows a category to be assigned and cleared without changing the recipe name" do
    post "#{root}/recipes", params: { name: "Stew", category: "soup" }, as: :json
    recipe = response.parsed_body.fetch("recipe")
    expect(recipe["category"]).to eq("soup")
    path = "#{root}/recipes/#{recipe['id']}"
    patch path, params: { category: "other" }, as: :json
    expect(response.status).to be_between(400, 499)
    patch path, params: { category: [ "main" ] }, as: :json
    expect(response).to have_http_status(:bad_request)
    patch path, params: { category: nil }, as: :json
    expect(response.parsed_body.fetch("recipe")).not_to have_key("category")
    expect(user.recipes.first).to have_attributes(name: "Stew", category: nil)
    expect(user.recipes.create!(name: "Eggs", category: "").category).to be_nil
  end

  it "filters before pagination without widening visibility or losing public search" do
    mine = user.recipes.create!(name: "Bean soup", category: "soup")
    public_soup = create(:recipe, name: "Onion soup", category: "soup", visibility: "public")
    create(:recipe, name: "Onion stew", category: "main", visibility: "public")
    create(:recipe, name: "Onion soup", category: "soup", visibility: "private")
    user.favorite_recipes.create!(recipe: public_soup)
    user.favorite_recipes.create!(recipe: user.recipes.create!(name: "Cake", category: "dessert"))

    get "#{root}/recipes", params: { category: "soup", per_page: 1 }
    expect(response.parsed_body.dig("pagination", "total_entries")).to eq(1)
    expect(response.parsed_body.dig("recipes", 0, "id")).to eq(mine.id)
    get "#{root}/favorite_recipes", params: { category: "soup" }
    expect(response.parsed_body["favorite_recipes"].size).to eq(1)
    expect(response.parsed_body.dig("favorite_recipes", 0, "recipe", "id")).to eq(public_soup.id)
    get "/api/v1/public_recipes", params: { category: "soup", search: "Onion" }
    expect(response.parsed_body.fetch("recipes")).to contain_exactly(include("id" => public_soup.id, "category" => "soup"))
  end
end
