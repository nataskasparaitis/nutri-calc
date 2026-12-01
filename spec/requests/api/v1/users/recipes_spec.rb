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
          "recipe" => { "id" => Recipe.last.id, "user_id" => user.id, "name" => "Pizza" }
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
end
