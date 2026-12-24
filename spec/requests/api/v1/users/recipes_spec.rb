require "rails_helper"

RSpec.describe "Api::V1::Users::Recipes" do
  let!(:user) { create(:user, email: "natas@example.com", password: "top-secret-password") }

  def log_in
    post api_v1_session_path, params: { email: "natas@example.com", password: "top-secret-password" }, as: :json
  end

  def create_recipe(params = { name: "Pizza" }, user_id: user.id)
    post api_v1_user_recipes_path(user_id), params: params, as: :json
  end

  def validation_error(errors)
    { "code" => 99, "message" => "Validation failed", "errors" => errors }
  end

  it "keeps the same ID through edits and retires it when the name is reused" do
    log_in
    create_recipe
    id = response.parsed_body.fetch("recipe").fetch("id")
    path = api_v1_user_recipe_path(user, id)
    patch path, params: { name: "Pasta" }, as: :json
    expect(response).to have_http_status(:ok)
    get api_v1_user_recipes_path(user)
    expect(response.parsed_body.fetch("recipes").sole).to include("id" => id, "name" => "Pasta")

    delete path
    expect(response).to have_http_status(:no_content)
    create_recipe({ name: "Pasta" })
    expect(response).to have_http_status(:created)
    expect(response.parsed_body.dig("recipe", "id")).not_to eq(id)
    get path
    expect(response).to have_http_status(:not_found)
    get api_v1_user_recipes_path(user)
    expect(response.parsed_body.fetch("recipes").pluck("id")).not_to include(id)
  end

  describe "GET /api/v1/users/:user_id/recipes/:id" do
    let(:recipe) { create(:recipe, user: user) }

    it "requires a session" do
      get api_v1_user_recipe_path(user, recipe)
      expect(response).to have_http_status(:unauthorized)
    end

    it "returns the owner's recipe" do
      log_in
      get api_v1_user_recipe_path(user, recipe)
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body).to eq(
        "code" => 0, "recipe" => { "id" => recipe.id, "user_id" => user.id, "visibility" => "private", "name" => recipe.name }
      )
    end

    it "denies another user's path and hides inaccessible recipes under your own" do
      log_in
      other = create(:recipe)
      get api_v1_user_recipe_path(other.user, other)
      expect(response).to have_http_status(:forbidden)

      [ other, create(:recipe, :deleted, user: user), 0 ].each do |id|
        get api_v1_user_recipe_path(user, id)
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  describe "GET /api/v1/users/:user_id/recipes" do
    it "requires a session" do
      get api_v1_user_recipes_path(user)
      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects a different user path" do
      log_in
      get api_v1_user_recipes_path(create(:user))
      expect(response).to have_http_status(:forbidden)
    end

    it "lists your recipes with pagination" do
      log_in
      record = create(:recipe, user: user)
      create(:recipe)
      get api_v1_user_recipes_path(user), params: { per_page: 1 }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("recipes").pluck("id")).to eq([ record.id ])
      expect(response.parsed_body.fetch("pagination")).to include("total_entries" => 1, "per_page" => 1)
    end
  end

  describe "POST /api/v1/users/:user_id/recipes" do
    context "when logged in and the id is your own" do
      before { log_in }

      it "creates the recipe for you" do
        expect { create_recipe }.to change(user.recipes, :count).by(1)
      end

      it "returns the new recipe" do
        create_recipe
        expect(response).to have_http_status(:created)
        expect(response.parsed_body).to eq(
          "code" => 0,
          "recipe" => { "id" => Recipe.last.id, "user_id" => user.id, "visibility" => "private", "name" => "Pizza" }
        )
      end

      it "cleans up the name" do
        create_recipe({ name: "  Pizza​   night " })
        expect(Recipe.last.name).to eq("Pizza night")
      end

      it "uses the id from the URL, whatever user_id is sent in the body" do
        create_recipe({ name: "Pizza", user_id: create(:user).id })
        expect(Recipe.last.user).to eq(user)
      end

      it "allows a name someone else already uses" do
        create(:recipe, name: "Pizza")
        expect { create_recipe }.to change(Recipe, :count).by(1)
      end

      it "allows the name of one of your deleted recipes" do
        create(:recipe, :deleted, user: user, name: "Pizza")
        expect { create_recipe }.to change(Recipe, :count).by(1)
      end

      context "when you already have a recipe with that name" do
        before { create(:recipe, user: user, name: "Pizza") }

        it "rejects it and creates nothing" do
          expect { create_recipe }.not_to change(Recipe, :count)
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body).to eq(validation_error("name" => [ "has already been taken" ]))
        end
      end

      it "rejects a name that is too long" do
        expect { create_recipe({ name: "a" * (Recipe::NAME_MAX_LENGTH + 1) }) }.not_to change(Recipe, :count)
        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body)
          .to eq(validation_error("name" => [ "is too long (maximum is #{Recipe::NAME_MAX_LENGTH} characters)" ]))
      end

      it "rejects a name that is only invisible characters" do
        expect { create_recipe({ name: "​" }) }.not_to change(Recipe, :count)
        expect(response).to have_http_status(:bad_request)
        expect(response.parsed_body).to eq(validation_error("name" => [ "can't be blank" ]))
      end

      [
        [ "missing", {} ],
        [ "empty", { name: "" } ],
        [ "only spaces", { name: "   " } ],
        [ "an object", { name: { text: "Pizza" } } ],
        [ "a list", { name: [ "Pizza" ] } ]
      ].each do |description, params|
        it "rejects a name that is #{description}" do
          expect { create_recipe(params) }.not_to change(Recipe, :count)
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body)
            .to eq(validation_error("base" => "param is missing or the value is empty or invalid: name"))
        end
      end
    end

    context "when logged in but the id is someone else's" do
      before { log_in }

      it "says access denied and creates nothing" do
        other_user = create(:user)
        expect { create_recipe(user_id: other_user.id) }.not_to change(Recipe, :count)
        expect(response).to have_http_status(:forbidden)
        expect(response.parsed_body).to eq("code" => 106, "message" => "Access denied")
      end

      it "does not let the body's user_id change that" do
        create_recipe({ name: "Pizza", user_id: user.id }, user_id: create(:user).id)
        expect(response).to have_http_status(:forbidden)
      end

      it "says access denied for a user that does not exist" do
        create_recipe(user_id: 999_999_999)
        expect(response).to have_http_status(:forbidden)
        expect(response.parsed_body).to eq("code" => 106, "message" => "Access denied")
      end
    end

    context "when the user id is not a number" do
      before { log_in }

      it "does not find the route" do
        post "/api/v1/users/abc/recipes", params: { name: "Pizza" }, as: :json
        expect(response).to have_http_status(:not_found)
      end
    end

    context "when not logged in" do
      it "says you are unauthorized and creates nothing" do
        expect { create_recipe }.not_to change(Recipe, :count)
        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("code" => 100, "message" => "Unauthorized")
      end
    end
  end

  describe "PATCH /api/v1/users/:user_id/recipes/:id" do
    let!(:recipe) { create(:recipe, user: user, name: "Pizza") }
    let(:other_user) { create(:user) }

    def update_recipe(params = { name: "Pasta" }, user_id: user.id, id: recipe.id)
      patch api_v1_user_recipe_path(user_id, id), params: params, as: :json
    end

    def saved_values(recipe)
      recipe.reload.attributes
    end

    shared_examples "rejected update" do |status:, body:|
      it "responds with #{status} and changes nothing" do
        expect { request_update }.not_to change { saved_values(target) }
        expect(response).to have_http_status(status)
        expect(response.parsed_body).to eq(body)
      end
    end

    context "when logged in and it is your own recipe" do
      before { log_in }

      it "returns the updated recipe" do
        update_recipe
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "code" => 0,
          "recipe" => { "id" => recipe.id, "user_id" => user.id, "visibility" => "private", "name" => "Pasta" }
        )
      end

      it "changes only the name" do
        expect { update_recipe }
          .to change { saved_values(recipe).except("updated_at") }
          .to(saved_values(recipe).except("updated_at").merge("name" => "Pasta"))
      end

      it "cleans up the name" do
        update_recipe({ name: "  Pasta\u200B   night " })
        expect(recipe.reload.name).to eq("Pasta night")
      end

      it "ignores user_id and id sent in the body" do
        update_recipe({ name: "Pasta", user_id: other_user.id, id: create(:recipe).id })
        expect(response.parsed_body["recipe"]).to include("id" => recipe.id, "user_id" => user.id)
        expect(recipe.reload.name).to eq("Pasta")
      end

      it "allows keeping the same name" do
        update_recipe({ name: "Pizza" })
        expect(response).to have_http_status(:ok)
      end

      it "allows a name someone else already uses" do
        create(:recipe, user: other_user, name: "Pasta")
        update_recipe
        expect(response).to have_http_status(:ok)
      end

      it "allows the name of one of your deleted recipes" do
        create(:recipe, :deleted, user: user, name: "Pasta")
        update_recipe
        expect(response).to have_http_status(:ok)
      end

      it "frees the old name for a new recipe" do
        update_recipe
        create_recipe({ name: "Pizza" })
        expect(response).to have_http_status(:created)
      end

      it "leaves your other recipes alone" do
        other_recipe = create(:recipe, user: user, name: "Soup")
        expect { update_recipe }.not_to change { saved_values(other_recipe) }
      end

      context "with a name that is taken by another of your recipes" do
        before { create(:recipe, user: user, name: "Pasta") }

        let(:target) { recipe }
        let(:request_update) { update_recipe }

        it_behaves_like "rejected update",
          status: :bad_request,
          body: { "code" => 99, "message" => "Validation failed", "errors" => { "name" => [ "has already been taken" ] } }
      end

      context "with a name that is too long" do
        let(:target) { recipe }
        let(:request_update) { update_recipe({ name: "a" * (Recipe::NAME_MAX_LENGTH + 1) }) }

        it_behaves_like "rejected update",
          status: :bad_request,
          body: {
            "code" => 99,
            "message" => "Validation failed",
            "errors" => { "name" => [ "is too long (maximum is #{Recipe::NAME_MAX_LENGTH} characters)" ] }
          }
      end

      [
        [ "missing", {} ],
        [ "empty", { name: "" } ],
        [ "only spaces", { name: "   " } ],
        [ "an object", { name: { text: "Pasta" } } ],
        [ "a list", { name: [ "Pasta" ] } ]
      ].each do |description, params|
        context "with a name that is #{description}" do
          let(:target) { recipe }
          let(:request_update) { update_recipe(params) }

          it_behaves_like "rejected update",
            status: :bad_request,
            body: {
              "code" => 99,
              "message" => "Validation failed",
              "errors" => { "base" => "param is missing or the value is empty or invalid: name" }
            }
        end
      end
    end

    context "when logged in" do
      before { log_in }

      context "when the recipe belongs to someone else" do
        let(:target) { create(:recipe, user: other_user, name: "Their pizza") }
        let(:request_update) { update_recipe(id: target.id) }

        it_behaves_like "rejected update", status: :not_found, body: { "code" => 104, "message" => "Not found" }
      end

      context "when the URL has someone else's user id and your recipe" do
        let(:target) { recipe }
        let(:request_update) { update_recipe(user_id: other_user.id) }

        it_behaves_like "rejected update", status: :forbidden, body: { "code" => 106, "message" => "Access denied" }
      end

      context "when the URL has someone else's user id and their recipe" do
        let(:target) { create(:recipe, user: other_user, name: "Their pizza") }
        let(:request_update) { update_recipe(user_id: other_user.id, id: target.id) }

        it_behaves_like "rejected update", status: :forbidden, body: { "code" => 106, "message" => "Access denied" }
      end

      context "when the recipe is deleted" do
        let(:target) { create(:recipe, :deleted, user: user, name: "Old pizza") }
        let(:request_update) { update_recipe(id: target.id) }

        it_behaves_like "rejected update", status: :not_found, body: { "code" => 104, "message" => "Not found" }
      end

      context "when the recipe does not exist" do
        it "says it was not found" do
          update_recipe(id: 999_999_999)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when an id is not a number" do
        it "does not find the route" do
          patch "/api/v1/users/#{user.id}/recipes/abc", params: { name: "Pasta" }, as: :json
          expect(response).to have_http_status(:not_found)
          patch "/api/v1/users/abc/recipes/#{recipe.id}", params: { name: "Pasta" }, as: :json
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context "when not logged in" do
      let(:target) { recipe }
      let(:request_update) { update_recipe }

      it_behaves_like "rejected update", status: :unauthorized, body: { "code" => 100, "message" => "Unauthorized" }
    end
  end

  describe "DELETE /api/v1/users/:user_id/recipes/:id" do
    include ActiveSupport::Testing::TimeHelpers

    let!(:recipe) { create(:recipe, user: user, name: "Pizza") }
    let(:other_user) { create(:user) }

    def delete_recipe(user_id: user.id, id: recipe.id)
      delete api_v1_user_recipe_path(user_id, id)
    end

    def saved_state(recipe)
      [ recipe.reload.attributes, RecipeItem.count, FoodLogEntry.count ]
    end

    context "when logged in and it is your own recipe" do
      before { log_in }

      it "responds with no content" do
        delete_recipe
        expect(response).to have_http_status(:no_content)
        expect(response.body).to be_empty
      end

      it "keeps the row but marks it as deleted now" do
        freeze_time do
          expect { delete_recipe }.not_to change(Recipe, :count)
          expect(recipe.reload.deleted_at).to eq(Time.current)
        end
      end

      it "keeps its ingredients and the food log entries that use it" do
        create(:recipe_item, recipe: recipe)
        create(:food_log_entry, :for_recipe, user: user, recipe: recipe)
        expect { delete_recipe }.not_to change { [ RecipeItem.count, FoodLogEntry.count ] }
      end

      it "leaves your other recipes alone" do
        other_recipe = create(:recipe, user: user, name: "Soup")
        expect { delete_recipe }.not_to change { other_recipe.reload.attributes }
      end

      it "lets a new recipe use the same name" do
        delete_recipe
        create_recipe({ name: "Pizza" })
        expect(response).to have_http_status(:created)
      end

      it "can no longer be updated" do
        delete_recipe
        patch api_v1_user_recipe_path(user, recipe), params: { name: "Back again" }, as: :json
        expect(response).to have_http_status(:not_found)
      end

      it "says not found when deleted a second time" do
        delete_recipe
        delete_recipe
        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
      end
    end

    shared_examples "rejected deletion" do |status:, body:|
      it "responds with #{status} and changes nothing" do
        create(:recipe_item, recipe: target)
        create(:food_log_entry, :for_recipe, user: target.user, recipe: target)
        expect { request_delete }.not_to change { saved_state(target) }
        expect(response).to have_http_status(status)
        expect(response.parsed_body).to eq(body)
      end
    end

    context "when logged in" do
      before { log_in }

      context "when the recipe belongs to someone else" do
        let(:target) { create(:recipe, user: other_user) }
        let(:request_delete) { delete_recipe(id: target.id) }

        it_behaves_like "rejected deletion", status: :not_found, body: { "code" => 104, "message" => "Not found" }
      end

      context "when the URL has someone else's user id and their recipe" do
        let(:target) { create(:recipe, user: other_user) }
        let(:request_delete) { delete_recipe(user_id: other_user.id, id: target.id) }

        it_behaves_like "rejected deletion", status: :forbidden, body: { "code" => 106, "message" => "Access denied" }
      end

      context "when the URL has someone else's user id and your recipe" do
        let(:target) { recipe }
        let(:request_delete) { delete_recipe(user_id: other_user.id) }

        it_behaves_like "rejected deletion", status: :forbidden, body: { "code" => 106, "message" => "Access denied" }
      end

      context "when the recipe does not exist" do
        it "says it was not found" do
          delete_recipe(id: 999_999_999)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when an id is not a number" do
        it "does not find the route" do
          delete "/api/v1/users/#{user.id}/recipes/abc"
          expect(response).to have_http_status(:not_found)
          delete "/api/v1/users/abc/recipes/#{recipe.id}"
          expect(response).to have_http_status(:not_found)
          expect(recipe.reload.deleted_at).to be_nil
        end
      end
    end

    context "when not logged in" do
      let(:target) { recipe }
      let(:request_delete) { delete_recipe }

      it_behaves_like "rejected deletion", status: :unauthorized, body: { "code" => 100, "message" => "Unauthorized" }
    end
  end
end
