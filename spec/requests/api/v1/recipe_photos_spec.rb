require "rails_helper"

RSpec.describe "Recipe photos" do
  let(:owner) { create(:user) }
  let(:root) { "/api/v1/users/#{owner.id}" }
  let(:base) { "#{root}/recipes" }
  let(:image) { "https://example.com/meal.jpg" }
  let(:recipe) { create(:recipe, user: owner) }
  let(:path) { "#{base}/#{recipe.id}" }

  def add_ingredient(url, grams)
    create(:recipe_item, recipe: recipe, item: create(:item, image_url: url), grams: grams)
  end

  it "creates, copies, replaces and clears a photo without modifying the ingredients" do
    sign_in_as(owner)
    post base, params: { name: "Apkepas", image_url: " #{image} " }, as: :json
    expect(response).to have_http_status(:created)
    expect(json.dig("recipe", "image_url")).to eq(image)
    original = "#{base}/#{json.dig('recipe', 'id')}"
    post "#{original}/duplicate", params: { name: "Copy" }, as: :json
    expect(json.dig("recipe", "image_url")).to eq(image)
    patch original, params: { image_url: "https://example.com/other.jpg" }, as: :json
    expect(json.dig("recipe", "image_url")).to end_with("other.jpg")
    patch original, params: { image_url: "  " }, as: :json
    expect(json.fetch("recipe")).not_to have_key("image_url")
    expect(json.fetch("recipe")).not_to have_key("ingredient_image_urls")
  end

  it "refuses invalid sources and changes to other accounts" do
    sign_in_as(owner)
    [ "invalid", "https://invalid host.com/a", "http://example.org/a", "https://user@example.com/a", "https://example.com:99999/b", "javascript:alert(0)", "https://example.org/" + "a" * 2048 ].each do |url|
      patch path, params: { image_url: url }, as: :json
      expect(response).to have_http_status(:bad_request)
      expect(json.fetch("errors")).to have_key("image_url")
    end
    patch path, params: { image_url: [ image ] }, as: :json
    expect(response).to have_http_status(:bad_request)
    sign_in_as(create(:user))
    patch path, params: { image_url: image }, as: :json
    expect(response).to have_http_status(:forbidden)
    expect(recipe.reload.image_url).to be_nil
  end

  it "returns distinct, usable ingredients by descending mass with stable ties, capped at four" do
    sign_in_as(owner)
    urls = (1..5).map { |i| "https://example.com/#{i}.jpg" }
    add_ingredient(nil, 900)
    # Legacy rows can still contain HTTP links.
    add_ingredient(nil, 800).item.update_column(:image_url, "http://example.com/old.jpg")
    add_ingredient(urls[0], 10)
    add_ingredient(urls[1], 70)
    add_ingredient(urls[2], 70)
    add_ingredient(urls[2], 60)
    add_ingredient(urls[3], 40)
    first = add_ingredient(urls[4], 100)
    get base
    expect(json.dig("recipes", 0, "ingredient_image_urls")).to eq(urls.values_at(4, 1, 2, 3))
    first.item.update!(image_url: nil)
    get path
    expect(json.dig("recipe", "ingredient_image_urls")).to eq(urls.values_at(1, 2, 3, 0))
    first.item.update!(image_url: urls[4], deleted_at: Time.current)
    get path
    expect(json.dig("recipe", "ingredient_image_urls")).not_to include(urls[4])
  end

  it "keeps the custom photo and its fallbacks consistent on public, favorite and diary views" do
    sign_in_as(owner)
    recipe.update!(visibility: "public", image_url: image)
    add_ingredient("https://example.com/one.jpg", 40)
    expected = { "image_url" => image, "ingredient_image_urls" => [ "https://example.com/one.jpg" ] }
    get "/api/v1/public_recipes"
    expect(json.fetch("recipes").first).to include(expected)
    get "/api/v1/public_recipes/#{recipe.id}"
    expect(json.fetch("recipe")).to include(expected)
    owner.favorite_recipes.create!(recipe: recipe)
    get "#{root}/favorite_recipes"
    expect(json.dig("favorite_recipes", 0, "recipe")).to include(expected)
    owner.food_log_entries.create!(recipe: recipe, grams: 30, eaten_on: Date.current)
    get "#{root}/food_log_entries"
    expect(json.dig("food_log_entries", 0, "recipe")).to include(expected)
    patch path, params: { image_url: nil }, as: :json
    expect(json.fetch("recipe")).not_to have_key("image_url")
    expect(json.dig("recipe", "ingredient_image_urls")).to eq(expected["ingredient_image_urls"])
  end
end
