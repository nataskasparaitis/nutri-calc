require "rails_helper"

RSpec.describe "Api::V1::Users::Recipes::RecipeItems" do
  let!(:user) { create(:user, email: "natas@example.com", password: "top-secret-password") }

  def log_in
    post api_v1_session_path, params: { email: "natas@example.com", password: "top-secret-password" }, as: :json
  end

  def validation_error(errors)
    { "code" => 99, "message" => "Validation failed", "errors" => errors }
  end

  describe "GET /api/v1/users/:user_id/recipes/:recipe_id/recipe_items" do
    let(:recipe) { create(:recipe, user: user) }

    def index_recipe_items(params = {}, user_id: user.id, recipe_id: recipe.id)
      get api_v1_user_recipe_recipe_items_path(user_id, recipe_id), params: params
    end

    def serialized(recipe_item)
      Users::Recipes::RecipeItems::Serialize.for(recipe_item: recipe_item).deep_stringify_keys
    end

    context "when logged in" do
      before { log_in }

      it "finds a selected ingredient on any page without reading another recipe" do
        create(:recipe_item, recipe: recipe)
        selected = create(:recipe_item, recipe: recipe, grams: 80)
        create(:recipe_item, item: selected.item)
        index_recipe_items({ item_id: selected.item_id, per_page: 1 })
        expect(response.parsed_body.fetch("recipe_items")).to eq([ serialized(selected) ])
        expect(response.parsed_body.dig("pagination", "total_entries")).to eq(1)
        index_recipe_items({ item_id: "1abc" })
        expect(response).to have_http_status(:bad_request)
      end

      it "returns the recipe's items with pagination" do
        first = create(:recipe_item, recipe: recipe, grams: 150)
        second = create(:recipe_item, recipe: recipe, grams: 80)
        index_recipe_items
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "code" => 0,
          "recipe_items" => [ serialized(first), serialized(second) ],
          "pagination" => {
            "current_page" => 1, "total_pages" => 1, "total_entries" => 2, "per_page" => Paginate::DEFAULT_PER_PAGE
          }
        )
      end

      it "identifies each catalog item separately from its recipe membership" do
        entry = create(:recipe_item, recipe: recipe, item: create(:item))
        index_recipe_items
        row = response.parsed_body.fetch("recipe_items").sole
        expect(row.fetch("id")).to eq(entry.id)
        expect(row.dig("item", "id")).to eq(entry.item_id)
      end

      it "returns the grams and the item's nutrients as numbers, not text" do
        create(:recipe_item, recipe: recipe, grams: 150)
        index_recipe_items
        recipe_item = response.parsed_body["recipe_items"].first
        expect(recipe_item["grams"]).to eq(150.0)
        expect(recipe_item["item"]["calories_per_100g"]).to be_a(Float)
      end

      it "leaves out items from your other recipes" do
        mine = create(:recipe_item, recipe: recipe)
        create(:recipe_item, recipe: create(:recipe, user: user))
        index_recipe_items
        expect(response.parsed_body["recipe_items"].pluck("id")).to eq([ mine.id ])
      end

      it "returns an empty list for a recipe without items" do
        index_recipe_items
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["recipe_items"]).to eq([])
        expect(response.parsed_body["pagination"]).to include("total_entries" => 0, "total_pages" => 0)
      end

      context "when there are more items than fit on one page" do
        let!(:recipe_items) { create_list(:recipe_item, 5, recipe: recipe) }

        it "returns the requested page" do
          index_recipe_items({ page: 2, per_page: 2 })
          expect(response.parsed_body["recipe_items"].pluck("id")).to eq(recipe_items[2..3].map(&:id))
          expect(response.parsed_body["pagination"])
            .to eq("current_page" => 2, "total_pages" => 3, "total_entries" => 5, "per_page" => 2)
        end

        it "returns an empty list for a page past the end" do
          index_recipe_items({ page: 9, per_page: 2 })
          expect(response.parsed_body["recipe_items"]).to eq([])
        end

        it "treats page and per_page given as objects as not given" do
          index_recipe_items({ page: { x: 2 }, per_page: { x: 2 } })
          expect(response.parsed_body["pagination"]).to include("current_page" => 1, "per_page" => Paginate::DEFAULT_PER_PAGE)
        end
      end

      context "when the user id is someone else's" do
        it "says access is denied" do
          other_user = create(:user)
          index_recipe_items(user_id: other_user.id, recipe_id: create(:recipe, user: other_user).id)
          expect(response).to have_http_status(:forbidden)
          expect(response.parsed_body).to eq("code" => 106, "message" => "Access denied")
        end
      end

      context "when the recipe is someone else's" do
        it "says it was not found" do
          index_recipe_items(recipe_id: create(:recipe).id)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when your recipe is deleted" do
        it "says it was not found" do
          recipe.update!(deleted_at: Time.current)
          index_recipe_items
          expect(response).to have_http_status(:not_found)
        end
      end

      context "when the recipe id is not a number" do
        it "does not find the route" do
          get "/api/v1/users/#{user.id}/recipes/abc/recipe_items"
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context "when not logged in" do
      it "says you are unauthorized" do
        index_recipe_items
        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("code" => 100, "message" => "Unauthorized")
      end
    end
  end

  describe "POST /api/v1/users/:user_id/recipes/:recipe_id/recipe_items" do
    let(:recipe) { create(:recipe, user: user) }
    let(:item) { create(:item) }
    let(:valid_params) { { item_id: item.id, grams: 150 } }

    def create_recipe_item(params = valid_params, user_id: user.id, recipe_id: recipe.id)
      post api_v1_user_recipe_recipe_items_path(user_id, recipe_id), params: params, as: :json
    end

    context "when logged in" do
      before { log_in }

      it "rejects truncated ids and weights without adding an ingredient" do
        [ { item_id: "#{item.id}abc" }, { item_id: 1.5 }, { item_id: 2**63 }, { grams: 0.001 } ].each do |change|
          expect { create_recipe_item(valid_params.merge(change)) }.not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:bad_request)
        end
      end

      it "adds the item to the recipe" do
        expect { create_recipe_item }.to change(recipe.recipe_items, :count).by(1)
      end

      it "returns the new recipe item with its item, using numbers, not text" do
        create_recipe_item
        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to eq(
          "code" => 0,
          "recipe_item" => {
            "id" => RecipeItem.last.id,
            "recipe_id" => recipe.id,
            "grams" => 150.0,
            "item" => Items::Serialize.for(item: item).deep_stringify_keys
          }
        )
      end

      it "uses the recipe from the URL, whatever recipe_id is sent in the body" do
        other_recipe = create(:recipe, user: user)
        create_recipe_item(valid_params.merge(recipe_id: other_recipe.id))
        expect(RecipeItem.last.recipe).to eq(recipe)
      end

      context "when the user id is someone else's" do
        it "says access is denied and creates nothing" do
          other_user = create(:user)
          other_recipe = create(:recipe, user: other_user)
          expect { create_recipe_item(user_id: other_user.id, recipe_id: other_recipe.id) }
            .not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:forbidden)
          expect(response.parsed_body).to eq("code" => 106, "message" => "Access denied")
        end
      end

      context "when the recipe is someone else's" do
        it "says it was not found and creates nothing" do
          expect { create_recipe_item(recipe_id: create(:recipe).id) }.not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when the recipe is deleted" do
        it "says it was not found and creates nothing" do
          recipe.update!(deleted_at: Time.current)
          expect { create_recipe_item }.not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:not_found)
        end
      end

      context "when the item is deleted" do
        it "says the item has been deleted and creates nothing" do
          item.update!(deleted_at: Time.current)
          expect { create_recipe_item }.not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body).to eq(validation_error("item" => [ "has been deleted" ]))
        end
      end

      context "when the item does not exist" do
        it "says the item must exist and creates nothing" do
          expect { create_recipe_item(valid_params.merge(item_id: 999_999_999)) }.not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body).to eq(validation_error("item" => [ "must exist" ]))
        end
      end

      {
        "the item is already in the recipe" => [
          -> { create(:recipe_item, recipe: recipe, item: item) }, {}, { "item_id" => [ "is already in this recipe" ] }
        ],
        "the grams are zero" => [ -> { }, { grams: 0 }, { "grams" => [ "must be greater than 0" ] } ],
        "the grams are too high" => [
          -> { }, { grams: 100_000 }, { "grams" => [ "must be less than or equal to 99999.99" ] }
        ],
        "the grams are text" => [ -> { }, { grams: "lots" }, { "grams" => [ "is not a number" ] } ]
      }.each do |description, (setup, changes, errors)|
        context "when #{description}" do
          it "says what is wrong and creates nothing" do
            instance_exec(&setup)
            expect { create_recipe_item(valid_params.merge(changes)) }.not_to change(RecipeItem, :count)
            expect(response).to have_http_status(:bad_request)
            expect(response.parsed_body).to eq(validation_error(errors))
          end
        end
      end

      %i[item_id grams].each do |field|
        context "when #{field} is missing" do
          it "says which param is missing and creates nothing" do
            expect { create_recipe_item(valid_params.except(field)) }.not_to change(RecipeItem, :count)
            expect(response).to have_http_status(:bad_request)
            expect(response.parsed_body).to eq(
              validation_error("base" => "param is missing or the value is empty or invalid: #{field}")
            )
          end
        end
      end
    end

    context "when not logged in" do
      it "says you are unauthorized and creates nothing" do
        expect { create_recipe_item }.not_to change(RecipeItem, :count)
        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("code" => 100, "message" => "Unauthorized")
      end
    end
  end

  describe "PATCH /api/v1/users/:user_id/recipes/:recipe_id/recipe_items/:id" do
    let(:recipe) { create(:recipe, user: user) }
    let(:item) { create(:item) }
    let!(:recipe_item) { create(:recipe_item, recipe: recipe, item: item, grams: 150) }

    def update_recipe_item(params = { grams: 200 }, user_id: user.id, recipe_id: recipe.id, id: recipe_item.id)
      patch api_v1_user_recipe_recipe_item_path(user_id, recipe_id, id), params: params, as: :json
    end

    def saved_values(record)
      record.reload.attributes.except("updated_at")
    end

    context "when logged in" do
      before { log_in }

      it "returns the recipe item with the new grams" do
        update_recipe_item
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "code" => 0,
          "recipe_item" => {
            "id" => recipe_item.id,
            "recipe_id" => recipe.id,
            "grams" => 200.0,
            "item" => Items::Serialize.for(item: item).deep_stringify_keys
          }
        )
      end

      it "changes only the grams" do
        expect { update_recipe_item }
          .to change { saved_values(recipe_item) }
          .to(saved_values(recipe_item).merge("grams" => 200))
      end

      it "works the same with PUT" do
        put api_v1_user_recipe_recipe_item_path(user.id, recipe.id, recipe_item.id), params: { grams: 200 }, as: :json
        expect(response).to have_http_status(:ok)
        expect(recipe_item.reload.grams).to eq(200)
      end

      it "ignores item_id, recipe_id and id sent in the body" do
        other_recipe = create(:recipe, user: user)
        update_recipe_item({ grams: 200, item_id: create(:item).id, recipe_id: other_recipe.id, id: 999_999 })
        expect(recipe_item.reload).to have_attributes(item_id: item.id, recipe_id: recipe.id, grams: 200)
      end

      context "when the user id is someone else's" do
        it "says access is denied and changes nothing" do
          other_user = create(:user)
          other = create(:recipe_item, recipe: create(:recipe, user: other_user))
          expect { update_recipe_item(user_id: other_user.id, recipe_id: other.recipe_id, id: other.id) }
            .not_to change { saved_values(other) }
          expect(response).to have_http_status(:forbidden)
          expect(response.parsed_body).to eq("code" => 106, "message" => "Access denied")
        end
      end

      context "when the recipe is someone else's" do
        it "says it was not found and changes nothing" do
          other = create(:recipe_item)
          expect { update_recipe_item(recipe_id: other.recipe_id, id: other.id) }.not_to change { saved_values(other) }
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when your recipe is deleted" do
        it "says it was not found and changes nothing" do
          recipe.update!(deleted_at: Time.current)
          expect { update_recipe_item }.not_to change { saved_values(recipe_item) }
          expect(response).to have_http_status(:not_found)
        end
      end

      context "when the recipe item does not exist" do
        it "says it was not found" do
          update_recipe_item(id: 999_999_999)
          expect(response).to have_http_status(:not_found)
        end
      end

      {
        "the grams are zero" => [ { grams: 0 }, { "grams" => [ "must be greater than 0" ] } ],
        "the grams are too high" => [ { grams: 100_000 }, { "grams" => [ "must be less than or equal to 99999.99" ] } ],
        "the grams are text" => [ { grams: "lots" }, { "grams" => [ "is not a number" ] } ]
      }.each do |description, (params, errors)|
        context "when #{description}" do
          it "says what is wrong and changes nothing" do
            expect { update_recipe_item(params) }.not_to change { saved_values(recipe_item) }
            expect(response).to have_http_status(:bad_request)
            expect(response.parsed_body).to eq(validation_error(errors))
          end
        end
      end

      context "when grams is missing" do
        it "says the param is missing and changes nothing" do
          expect { update_recipe_item({}) }.not_to change { saved_values(recipe_item) }
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body).to eq(
            validation_error("base" => "param is missing or the value is empty or invalid: grams")
          )
        end
      end
    end

    context "when not logged in" do
      it "says you are unauthorized and changes nothing" do
        expect { update_recipe_item }.not_to change { saved_values(recipe_item) }
        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("code" => 100, "message" => "Unauthorized")
      end
    end
  end

  describe "DELETE /api/v1/users/:user_id/recipes/:recipe_id/recipe_items/:id" do
    let(:recipe) { create(:recipe, user: user) }
    let!(:recipe_item) { create(:recipe_item, recipe: recipe) }

    def destroy_recipe_item(user_id: user.id, recipe_id: recipe.id, id: recipe_item.id)
      delete api_v1_user_recipe_recipe_item_path(user_id, recipe_id, id)
    end

    context "when logged in" do
      before { log_in }

      it "responds with no content" do
        destroy_recipe_item
        expect(response).to have_http_status(:no_content)
        expect(response.body).to be_empty
      end

      it "removes the recipe item" do
        expect { destroy_recipe_item }.to change(RecipeItem, :count).by(-1)
      end

      it "keeps the recipe and the item" do
        expect { destroy_recipe_item }.not_to change { [ Recipe.count, Item.count ] }
      end

      it "lets the same item be added to the recipe again" do
        destroy_recipe_item
        post api_v1_user_recipe_recipe_items_path(user.id, recipe.id),
          params: { item_id: recipe_item.item_id, grams: 100 }, as: :json
        expect(response).to have_http_status(:created)
      end

      it "says not found when removed a second time" do
        destroy_recipe_item
        destroy_recipe_item
        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
      end

      context "when the user id is someone else's" do
        it "says access is denied and removes nothing" do
          other_user = create(:user)
          other = create(:recipe_item, recipe: create(:recipe, user: other_user))
          expect { destroy_recipe_item(user_id: other_user.id, recipe_id: other.recipe_id, id: other.id) }
            .not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:forbidden)
          expect(response.parsed_body).to eq("code" => 106, "message" => "Access denied")
        end
      end

      context "when the recipe is someone else's" do
        it "says it was not found and removes nothing" do
          other = create(:recipe_item)
          expect { destroy_recipe_item(recipe_id: other.recipe_id, id: other.id) }.not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when your recipe is deleted" do
        it "says it was not found and removes nothing" do
          recipe.update!(deleted_at: Time.current)
          expect { destroy_recipe_item }.not_to change(RecipeItem, :count)
          expect(response).to have_http_status(:not_found)
        end
      end

      context "when the recipe item does not exist" do
        it "says it was not found" do
          destroy_recipe_item(id: 999_999_999)
          expect(response).to have_http_status(:not_found)
        end
      end

      context "when an id is not a number" do
        it "does not find the route" do
          delete "/api/v1/users/#{user.id}/recipes/#{recipe.id}/recipe_items/abc"
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context "when not logged in" do
      it "says you are unauthorized and removes nothing" do
        expect { destroy_recipe_item }.not_to change(RecipeItem, :count)
        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("code" => 100, "message" => "Unauthorized")
      end
    end
  end

  describe "GET /api/v1/users/:user_id/recipes/:recipe_id/recipe_items/:id" do
    let(:recipe) { create(:recipe, user: user) }
    let(:item) do
      create(
        :item,
        image_url: "https://example.com/images/apple.png",
        name: "Apple",
        calories_per_100g: 52,
        fat_per_100g: 0.2,
        carbohydrate_per_100g: 14,
        protein_per_100g: 0.3,
        salt_per_100g: 0
      )
    end
    let!(:recipe_item) { create(:recipe_item, recipe: recipe, item: item, grams: 150) }

    def show_recipe_item(user_id: user.id, recipe_id: recipe.id, id: recipe_item.id)
      get api_v1_user_recipe_recipe_item_path(user_id, recipe_id, id)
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
              "category" => "produce",
              "creator_id" => nil,
              "image_url" => "https://example.com/images/apple.png",
              "name" => "Apple",
              "calories_per_100g" => 52.0,
              "fat_per_100g" => 0.2,
              "carbohydrate_per_100g" => 14.0,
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

      context "when the user id is someone else's" do
        it "says access is denied" do
          other_user = create(:user)
          other_recipe_item = create(:recipe_item, recipe: create(:recipe, user: other_user))
          show_recipe_item(user_id: other_user.id, recipe_id: other_recipe_item.recipe_id, id: other_recipe_item.id)
          expect(response).to have_http_status(:forbidden)
          expect(response.parsed_body).to eq("code" => 106, "message" => "Access denied")
        end
      end

      context "when the recipe is someone else's" do
        it "says it was not found" do
          other_recipe_item = create(:recipe_item)
          show_recipe_item(recipe_id: other_recipe_item.recipe_id, id: other_recipe_item.id)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq(not_found)
        end
      end

      context "when the recipe item belongs to another of your recipes" do
        it "says it was not found" do
          other_recipe_item = create(:recipe_item, recipe: create(:recipe, user: user))
          show_recipe_item(id: other_recipe_item.id)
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
          show_recipe_item(id: 999_999_999)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq(not_found)
        end
      end

      context "when an id is not a number" do
        it "does not find the route" do
          get "/api/v1/users/#{user.id}/recipes/#{recipe.id}/recipe_items/abc"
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
