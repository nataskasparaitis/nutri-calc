require "rails_helper"

RSpec.describe "Api::V1::Users::FoodLogEntries" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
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
