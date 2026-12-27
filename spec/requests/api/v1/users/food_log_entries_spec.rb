require "rails_helper"

RSpec.describe "Api::V1::Users::FoodLogEntries" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  it "keeps a recipe portion editable after recipe deletion until the owner removes it" do
    log_in
    recipe = create(:recipe, user: user)
    create(:recipe_item, recipe: recipe)
    collection = api_v1_user_food_log_entries_path(user)
    post collection, params: { recipe_id: recipe.id, grams: 100, eaten_on: "2026-03-16" }, as: :json
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch("food_log_entry").fetch("id")
    path = api_v1_user_food_log_entry_path(user, id)

    delete api_v1_user_recipe_path(user, recipe)
    expect(response).to have_http_status(:no_content)
    patch path, params: { grams: 125.25 }, as: :json
    expect(response).to have_http_status(:ok)
    get collection, params: { eaten_on: "2026-03-16" }
    portion = response.parsed_body.fetch("food_log_entries").sole
    expect(portion).to include("id" => id, "grams" => 125.25)
    expect(portion.dig("recipe", "id")).to eq(recipe.id)

    delete path
    expect(response).to have_http_status(:no_content)
    get path
    expect(response).to have_http_status(:not_found)
    get collection
    expect(response.parsed_body.fetch("food_log_entries")).to be_empty
  end

  describe "PATCH /api/v1/users/:user_id/food_log_entries/:id" do
    let(:entry) { create(:food_log_entry, user: user) }

    it "requires a session" do
      patch api_v1_user_food_log_entry_path(user, entry), params: { grams: 25 }, as: :json
      expect(response).to have_http_status(:unauthorized)
    end

    it "checks the user path and hides other users' entries" do
      log_in
      other = create(:food_log_entry)
      patch api_v1_user_food_log_entry_path(other.user, other), params: { grams: 25 }, as: :json
      expect(response).to have_http_status(:forbidden)
      patch api_v1_user_food_log_entry_path(user, other), params: { grams: 25 }, as: :json
      expect(response).to have_http_status(:not_found)
      expect(other.reload.grams).to eq(500)
    end

    it "changes portions and dates without losing the source" do
      log_in
      patch api_v1_user_food_log_entry_path(user, entry), params: { grams: 10.25, eaten_on: "2025-01-01" }, as: :json
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("food_log_entry")).to include("grams" => 10.25, "eaten_on" => "2025-01-01")
      expect(entry.reload.item).to be_present
    end

    it "switches sources only when the old source is cleared" do
      log_in
      path = api_v1_user_food_log_entry_path(user, entry)
      recipe = create(:recipe, user: user)
      patch path, params: { recipe_id: recipe.id }, as: :json
      expect(response).to have_http_status(:bad_request)
      patch path, params: { item_id: nil, recipe_id: recipe.id }, as: :json
      expect(entry.reload.recipe).to eq(recipe)
      patch path, params: { recipe_id: nil, item_id: item.id }, as: :json
      expect(entry.reload.item).to eq(item)
    end

    it "preserves the original record when changes are invalid" do
      log_in
      path = api_v1_user_food_log_entry_path(user, entry)
      original = entry.attributes
      [ {}, { user_id: 123 }, { grams: 0 }, { eaten_on: "2026-04-31" }, { item_id: nil } ].each do |change|
        patch path, params: change, as: :json
        expect(response).to have_http_status(:bad_request)
      end
      patch path, params: { grams: 10, item_id: nil, recipe_id: create(:recipe).id }, as: :json
      expect(response).to have_http_status(:not_found)
      expect(entry.reload.attributes).to eq(original)
    end
  end

  describe "DELETE /api/v1/users/:user_id/food_log_entries/:id" do
    let(:entry) { create(:food_log_entry, user: user) }

    it "requires a session" do
      delete api_v1_user_food_log_entry_path(user, entry)
      expect(response).to have_http_status(:unauthorized)
    end

    it "checks the user path and hides other users' entries" do
      log_in
      other = create(:food_log_entry)
      delete api_v1_user_food_log_entry_path(other.user, other)
      expect(response).to have_http_status(:forbidden)
      delete api_v1_user_food_log_entry_path(user, other)
      expect(response).to have_http_status(:not_found)
      expect(other.reload.grams).to eq(500)
    end

    it "deletes only the requested portion and returns 404 on repeat" do
      log_in
      path = api_v1_user_food_log_entry_path(user, entry)
      other = create(:food_log_entry, user: user, item: entry.item)
      expect { delete path }.to change(user.food_log_entries, :count).by(-1)
      expect(response).to have_http_status(:no_content)
      expect(other.reload).to be_persisted
      delete path
      expect(response).to have_http_status(:not_found)
    end
  end

  describe "GET /api/v1/users/:user_id/food_log_entries/:id" do
    let(:entry) { create(:food_log_entry, user: user) }

    it "requires a session" do
      get api_v1_user_food_log_entry_path(user, entry)
      expect(response).to have_http_status(:unauthorized)
    end

    it "checks the user path and hides other users' entries" do
      log_in
      other = create(:food_log_entry)
      get api_v1_user_food_log_entry_path(other.user, other)
      expect(response).to have_http_status(:forbidden)
      get api_v1_user_food_log_entry_path(user, other)
      expect(response).to have_http_status(:not_found)
      expect(other.reload.grams).to eq(500)
    end

    it "shows the original portion even after the item is removed from the catalog" do
      log_in
      original = entry.item.calories_per_100g
      entry.item.update!(deleted_at: Time.current, calories_per_100g: 904)
      get api_v1_user_food_log_entry_path(user, entry)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig("food_log_entry", "item", "id")).to eq(entry.item_id)
      basis = response.parsed_body.dig("food_log_entry", "basis")
      expect(basis.fetch("weight")).to eq(100)
      expect(basis.dig("totals", "calories")).to eq(original)
    end

    it "keeps the recipe name available after soft deletion" do
      log_in
      portion = create(:food_log_entry, :for_recipe, user: user)
      portion.recipe.update!(deleted_at: Time.current)
      get api_v1_user_food_log_entry_path(user, portion)
      expect(response.parsed_body.dig("food_log_entry", "recipe", "name")).to eq(portion.recipe.name)
    end
  end

  describe "GET /api/v1/users/:user_id/food_log_entries" do
    it "requires a session" do
      get api_v1_user_food_log_entries_path(user)
      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects a different user path" do
      log_in
      get api_v1_user_food_log_entries_path(create(:user))
      expect(response).to have_http_status(:forbidden)
    end

    it "filters by date before pagination and sorts by most recent day first" do
      log_in
      recent = create(:food_log_entry, :for_recipe, user: user, eaten_on: "2026-03-16")
      earlier = create(:food_log_entry, user: user, eaten_on: "2026-03-14")
      path = api_v1_user_food_log_entries_path(user)
      get path
      expect(response.parsed_body.fetch("food_log_entries").pluck("id")).to eq([ recent.id, earlier.id ])
      get path, params: { eaten_on: "2026-03-14" }
      expect(response.parsed_body.fetch("food_log_entries").pluck("id")).to eq([ earlier.id ])
      expect(response.parsed_body.dig("pagination", "total_entries")).to eq(1)
      get path, params: { eaten_on: "2026-02-29" }
      expect(response).to have_http_status(:bad_request)
    end

    it "lists your food log entries with pagination" do
      log_in
      record = create(:food_log_entry, user: user)
      create(:food_log_entry)
      get api_v1_user_food_log_entries_path(user), params: { per_page: 1 }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("food_log_entries").pluck("id")).to eq([ record.id ])
      expect(response.parsed_body.fetch("pagination")).to include("total_entries" => 1, "per_page" => 1)
    end
  end

  describe "POST /api/v1/users/:user_id/food_log_entries" do
    let(:valid_params) { { item_id: item.id, grams: 125.25, eaten_on: "2024-02-29" } }

    def add(attributes = valid_params, owner: user)
      post api_v1_user_food_log_entries_path(owner), params: attributes, as: :json
    end

    it "requires a session and the correct user path" do
      expect { add }.not_to change(FoodLogEntry, :count)
      expect(response).to have_http_status(:unauthorized)
      log_in
      expect { add(owner: create(:user)) }.not_to change(FoodLogEntry, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "logs an item and permits repeated portions" do
      log_in
      expect { add(valid_params.merge(user_id: 0)) }.to change(user.food_log_entries, :count).by(1)
      expect(response).to have_http_status(:created)
      entry = response.parsed_body.fetch("food_log_entry")
      expect(entry).to include("user_id" => user.id, "grams" => 125.25, "eaten_on" => "2024-02-29", "recipe" => nil)
      expect(entry.dig("item", "id")).to eq(item.id)
      expect { add }.to change(user.food_log_entries, :count).by(1)
    end

    it "logs an owned recipe" do
      log_in
      recipe = create(:recipe, user: user)
      add(valid_params.merge(item_id: nil, recipe_id: recipe.id))
      expect(response).to have_http_status(:created)
      expect(response.parsed_body.dig("food_log_entry", "recipe", "id")).to eq(recipe.id)
    end

    it "hides foreign, missing and deleted recipes" do
      log_in
      [ create(:recipe).id, create(:recipe, :deleted, user: user).id, 999_999_999 ].each do |id|
        expect { add(valid_params.merge(item_id: nil, recipe_id: id)) }.not_to change(FoodLogEntry, :count)
        expect(response).to have_http_status(:not_found)
      end
    end

    it "rejects invalid portions, ambiguous sources and non-calendar dates" do
      log_in
      [
        { grams: 0 }, { grams: 1.234 }, { grams: 100_000 }, { grams: [] }, { item_id: "1abc" },
        { item_id: create(:item, :deleted).id }, { item_id: nil }, { recipe_id: create(:recipe, user: user).id },
        { eaten_on: "2025-02-29" }, { eaten_on: "2026-01-02T00:00:00Z" }, { eaten_on: "0000-01-01" }
      ].each do |change|
        expect { add(valid_params.merge(change)) }.not_to change(FoodLogEntry, :count)
        expect(response).to have_http_status(:bad_request)
      end
      add({})
      expect(response).to have_http_status(:bad_request)
    end
  end
end
