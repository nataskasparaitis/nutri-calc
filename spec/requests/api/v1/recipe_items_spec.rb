require "rails_helper"

RSpec.describe "Api::V1::RecipeItems" do
  let!(:user) { create(:user, email: "natas@example.com", password: "top-secret-password") }

  def log_in
    post api_v1_session_path, params: { email: "natas@example.com", password: "top-secret-password" }, as: :json
  end

  describe "GET /api/v1/recipe_items/:id" do
    let(:recipe) { create(:recipe, user: user) }
    let(:item) do
      create(
        :item,
        image_url: "https://example.com/images/apple.png",
        name: "Apple",
        calories_per_100g: 52,
        fat_per_100g: 0.2,
        carbohydrate_per_100g: 14,
        fiber_per_100g: 2.4,
        protein_per_100g: 0.3,
        salt_per_100g: 0
      )
    end
    let!(:recipe_item) { create(:recipe_item, recipe: recipe, item: item, grams: 150) }

    def show_recipe_item(id = recipe_item.id)
      get api_v1_recipe_item_path(id)
    end

    def not_found
      { "code" => 104, "message" => "Not found" }
    end

    context "when logged in" do
      before { log_in }

      it "returns the recipe item with its item, using numbers, not text" do
        show_recipe_item
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "code" => 0,
          "recipe_item" => {
            "id" => recipe_item.id,
            "recipe_id" => recipe.id,
            "grams" => 150.0,
            "item" => {
              "id" => item.id,
              "creator_id" => nil,
              "image_url" => "https://example.com/images/apple.png",
              "name" => "Apple",
              "calories_per_100g" => 52.0,
              "fat_per_100g" => 0.2,
              "carbohydrate_per_100g" => 14.0,
              "fiber_per_100g" => 2.4,
              "protein_per_100g" => 0.3,
              "salt_per_100g" => 0.0
            }
          }
        )
      end

      it "changes nothing" do
        expect { show_recipe_item }.not_to change { recipe_item.reload.attributes }
      end

      it "still returns it when its item has been deleted" do
        item.update!(deleted_at: Time.current)
        show_recipe_item
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["recipe_item"]["item"]).to include("id" => item.id)
      end

      context "when the recipe item is in someone else's recipe" do
        it "says it was not found" do
          show_recipe_item(create(:recipe_item).id)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq(not_found)
        end
      end

      context "when your recipe is deleted" do
        it "says it was not found" do
          recipe.update!(deleted_at: Time.current)
          show_recipe_item
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq(not_found)
        end
      end

      context "when the recipe item does not exist" do
        it "says it was not found" do
          show_recipe_item(999_999_999)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq(not_found)
        end
      end

      context "when the id is not a number" do
        it "does not find the route" do
          get "/api/v1/recipe_items/abc"
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context "when not logged in" do
      it "says you are unauthorized and shows nothing" do
        show_recipe_item
        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("code" => 100, "message" => "Unauthorized")
      end
    end
  end
end
