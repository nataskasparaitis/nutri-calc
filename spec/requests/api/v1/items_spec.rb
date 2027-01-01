require "rails_helper"

RSpec.describe "Api::V1::Items" do
  let!(:user) { create(:user, email: "natas@example.com", password: "top-secret-password") }
  let(:valid_params) do
    {
      image_url: "https://example.com/images/apple.png",
      name: "Apple",
      calories_per_100g: 52,
      fat_per_100g: 0.2,
      carbohydrate_per_100g: 14,
      protein_per_100g: 0.3,
      salt_per_100g: 0
    }
  end

  def log_in
    post api_v1_session_path, params: { email: "natas@example.com", password: "top-secret-password" }, as: :json
  end

  def create_item(params = valid_params)
    post api_v1_items_path, params: params, as: :json
  end

  describe "POST /api/v1/items" do
    context "when signed in without catalog access" do
      before { log_in }

      it "denies valid and malformed requests before validating the payload" do
        [ valid_params.merge(admin: true), {} ].each do |payload|
          expect { create_item(payload) }.not_to change(Item, :count)
          expect(response).to have_http_status(:forbidden)
          expect(response.parsed_body).to eq("code" => 106, "message" => "Access denied")
        end
      end
    end

    context "when signed in as an admin" do
      before do
        user.update!(admin: true)
        log_in
      end

      context "when everything is valid" do
        it "creates the item" do
          expect { create_item }.to change(Item, :count).by(1)
        end

        it "returns the new item with numbers, not text" do
          create_item
          expect(response).to have_http_status(:created)
          expect(response.parsed_body).to eq(
            "code" => 0,
            "item" => {
              "id" => Item.last.id,
              "ingredient_version" => Item.last.ingredient_version,
              "category" => "produce",
              "favorite_count" => 0,
              "creator_id" => user.id,
              "image_url" => "https://example.com/images/apple.png",
              "name" => "Apple",
              "calories_per_100g" => 52.0,
              "fat_per_100g" => 0.2,
              "carbohydrate_per_100g" => 14.0,
              "protein_per_100g" => 0.3,
              "salt_per_100g" => 0.0
            }
          )
        end

        it "makes the logged in user the creator, whatever creator_id is sent" do
          other_user = create(:user)
          create_item(valid_params.merge(creator_id: other_user.id))
          expect(Item.last.creator).to eq(user)
        end
      end

      context "when the image_url is missing" do
        it "creates the item without an image" do
          create_item(valid_params.except(:image_url))
          expect(response).to have_http_status(:created)
          expect(Item.last.image_url).to be_nil
        end
      end

      context "when the image_url is an object" do
        it "ignores it and creates the item without an image" do
          create_item(valid_params.merge(image_url: { url: "https://example.com/images/apple.png" }))
          expect(response).to have_http_status(:created)
          expect(Item.last.image_url).to be_nil
        end
      end

      context "when the name is a number" do
        it "saves it as text" do
          create_item(valid_params.merge(name: 123))
          expect(Item.last.name).to eq("123")
        end
      end

      context "when the name belongs to a deleted item" do
        it "creates the item" do
          create(:item, :deleted, name: "Apple")
          expect { create_item }.to change(Item, :count).by(1)
        end
      end

      context "when the name is taken by another item" do
        before { create(:item, name: "Apple") }

        it "says the name is taken and creates nothing" do
          expect { create_item }.not_to change(Item, :count)
          expect(response).to have_http_status(:bad_request)
          expect(response.parsed_body).to eq(
            "code" => 99, "message" => "Validation failed", "errors" => { "name" => [ "has already been taken" ] }
          )
        end
      end

      {
        "the calories are text" => [ { calories_per_100g: "lots" }, { "calories_per_100g" => [ "is not a number" ] } ],
        "the calories are too high" => [
          { calories_per_100g: 1000 }, { "calories_per_100g" => [ "must be less than or equal to 999.99" ] }
        ],
        "the fat is more than 100 grams" => [
          { fat_per_100g: 100.01 }, { "fat_per_100g" => [ "must be less than or equal to 100" ] }
        ],
        "the protein is negative" => [
          { protein_per_100g: -1 }, { "protein_per_100g" => [ "must be greater than or equal to 0" ] }
        ],
        "the image_url is not HTTPS" => [
          { image_url: "ftp://example.com/apple.png" }, { "image_url" => [ "must be an HTTPS URL without credentials" ] }
        ]
      }.each do |description, (changes, errors)|
        context "when #{description}" do
          it "says what is wrong and creates nothing" do
            expect { create_item(valid_params.merge(changes)) }.not_to change(Item, :count)
            expect(response).to have_http_status(:bad_request)
            expect(response.parsed_body).to eq("code" => 99, "message" => "Validation failed", "errors" => errors)
          end
        end
      end

      %i[name].each do |field|
        context "when #{field} is missing" do
          it "says which param is missing and creates nothing" do
            expect { create_item(valid_params.except(field)) }.not_to change(Item, :count)
            expect(response).to have_http_status(:bad_request)
            expect(response.parsed_body).to eq(
              "code" => 99,
              "message" => "Validation failed",
              "errors" => { "base" => "param is missing or the value is empty or invalid: #{field}" }
            )
          end
        end
      end
    end

    context "when not logged in" do
      it "says you must be logged in and creates nothing" do
        expect { create_item }.not_to change(Item, :count)
        expect(response).to have_http_status(:unauthorized)
        expect(response.parsed_body).to eq("code" => 100, "message" => "Unauthorized")
      end
    end
  end

  describe "PATCH /api/v1/items/:id" do
    before { user.update!(admin: true) }
    let!(:item) do
      create(
        :item,
        creator: user,
        image_url: "https://example.com/images/apple.png",
        name: "Apple",
        calories_per_100g: 52,
        fat_per_100g: 0.2,
        carbohydrate_per_100g: 14,
        protein_per_100g: 0.3,
        salt_per_100g: 0
      )
    end

    def update_item(params, id: item.id)
      patch api_v1_item_path(id), params: params, as: :json
    end

    def saved_values(item)
      item.reload.attributes.except("updated_at")
    end

    let(:target) { item }

    shared_examples "rejected update" do |status:, body:|
      it "responds with #{status} and changes nothing" do
        expect { update_item(params, id: target.id) }.not_to change { saved_values(target) }
        expect(response).to have_http_status(status)
        expect(response.parsed_body).to eq(body)
      end
    end

    context "when logged in" do
      before { log_in }

      context "when changing only the name" do
        it "returns the whole item with the new name" do
          update_item({ name: "Green apple" })
          expect(response).to have_http_status(:ok)
          expect(response.parsed_body).to eq(
            "code" => 0,
            "item" => {
              "id" => item.id,
              "ingredient_version" => item.reload.ingredient_version,
              "category" => "produce",
              "favorite_count" => 0,
              "creator_id" => user.id,
              "image_url" => "https://example.com/images/apple.png",
              "name" => "Green apple",
              "calories_per_100g" => 52.0,
              "fat_per_100g" => 0.2,
              "carbohydrate_per_100g" => 14.0,
              "protein_per_100g" => 0.3,
              "salt_per_100g" => 0.0
            }
          )
        end

        it "leaves every other field as it was" do
          expect { update_item({ name: "Green apple" }) }
            .to change { saved_values(item) }
            .to(saved_values(item).merge("name" => "Green apple"))
        end
      end

      context "when changing only a number" do
        it "leaves the name and other numbers as they were" do
          expect { update_item({ calories_per_100g: 60 }) }
            .to change { saved_values(item) }
            .to(saved_values(item).merge("calories_per_100g" => 60,
                "nutrition_source" => { "status" => "manual", "unit" => "g" }))
        end
      end

      context "when changing every field" do
        it "saves all of them" do
          update_item({
            image_url: "https://example.com/images/pear.png",
            name: "Pear",
            calories_per_100g: 57,
            fat_per_100g: 0.1,
            carbohydrate_per_100g: 15,
            protein_per_100g: 0.4,
            salt_per_100g: 0.01
          })
          expect(item.reload).to have_attributes(
            image_url: "https://example.com/images/pear.png",
            name: "Pear",
            calories_per_100g: 57,
            fat_per_100g: 0.1,
            carbohydrate_per_100g: 15,
            protein_per_100g: 0.4,
            salt_per_100g: 0.01
          )
        end
      end

      context "when the image_url is null" do
        it "removes the image" do
          update_item({ image_url: nil })
          expect(response).to have_http_status(:ok)
          expect(item.reload.image_url).to be_nil
        end
      end

      context "when using PUT instead of PATCH" do
        it "works the same" do
          put api_v1_item_path(item), params: { name: "Green apple" }, as: :json
          expect(response).to have_http_status(:ok)
          expect(item.reload.name).to eq("Green apple")
        end
      end

      context "when the name belongs to a deleted item" do
        it "can be reused" do
          create(:item, :deleted, name: "Banana")
          update_item({ name: "Banana" })
          expect(response).to have_http_status(:ok)
          expect(item.reload.name).to eq("Banana")
        end
      end

      {
        "the body is empty" => {},
        "the creator_id is changed" => { creator_id: 999_999 },
        "the item is marked as deleted" => { deleted_at: "2026-01-01T00:00:00Z" },
        "the id is changed" => { id: 999_999 },
        "a field is an object" => { name: { first: "Green" } }
      }.each do |description, params|
        context "when #{description}" do
          it "ignores it and changes nothing" do
            expect { update_item(params) }.not_to change { saved_values(item) }
            expect(response).to have_http_status(:ok)
          end
        end
      end

      {
        "the name is null" => [ { name: nil }, { "name" => [ "can't be blank" ] } ],
        "the calories are text" => [ { calories_per_100g: "lots" }, { "calories_per_100g" => [ "is not a number" ] } ],
        "the calories are too high" => [
          { calories_per_100g: 1000 }, { "calories_per_100g" => [ "must be less than or equal to 999.99" ] }
        ],
        "the fat is more than 100 grams" => [
          { fat_per_100g: 100.01 }, { "fat_per_100g" => [ "must be less than or equal to 100" ] }
        ],
        "the protein is negative" => [
          { protein_per_100g: -1 }, { "protein_per_100g" => [ "must be greater than or equal to 0" ] }
        ],
        "the image_url is not HTTPS" => [
          { image_url: "ftp://example.com/apple.png" }, { "image_url" => [ "must be an HTTPS URL without credentials" ] }
        ],
        "a valid field is sent with an invalid one" => [
          { name: "Green apple", calories_per_100g: -1 },
          { "calories_per_100g" => [ "must be greater than or equal to 0" ] }
        ]
      }.each do |description, (request_params, errors)|
        context "when #{description}" do
          let(:params) { request_params }

          it_behaves_like "rejected update",
            status: :bad_request, body: { "code" => 99, "message" => "Validation failed", "errors" => errors }
        end
      end

      context "when the name is taken by another item" do
        let(:params) { { name: "Banana" } }

        before { create(:item, name: "Banana") }

        it_behaves_like "rejected update",
          status: :bad_request,
          body: { "code" => 99, "message" => "Validation failed", "errors" => { "name" => [ "has already been taken" ] } }
      end

      context "when the item belongs to someone else" do
        before { user.update!(admin: false) }
        let(:target) { create(:item, creator: create(:user)) }

        let(:params) { { name: "Mine now" } }

        it_behaves_like "rejected update",
          status: :forbidden, body: { "code" => 106, "message" => "Access denied" }
      end

      context "when the item has no creator" do
        before { user.update!(admin: false) }
        let(:target) { create(:item, creator: nil) }

        let(:params) { { name: "Mine now" } }

        it_behaves_like "rejected update",
          status: :forbidden, body: { "code" => 106, "message" => "Access denied" }
      end

      context "when the item is deleted" do
        let(:target) { create(:item, :deleted, creator: user) }

        let(:params) { { name: "Back again" } }

        it_behaves_like "rejected update",
          status: :not_found, body: { "code" => 104, "message" => "Not found" }
      end

      context "when the item does not exist" do
        it "says it was not found" do
          update_item({ name: "Ghost" }, id: 999_999_999)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when the id is not a number" do
        it "does not find the route" do
          patch "/api/v1/items/abc", params: { name: "Ghost" }, as: :json
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context "when not logged in" do
      let(:params) { { name: "Green apple" } }

      it_behaves_like "rejected update",
        status: :unauthorized, body: { "code" => 100, "message" => "Unauthorized" }
    end
  end

  describe "DELETE /api/v1/items/:id" do
    include ActiveSupport::Testing::TimeHelpers

    let!(:item) { create(:item, creator: user, name: "Apple") }

    def delete_item(id = item.id)
      delete api_v1_item_path(id)
    end

    def saved_values(item)
      item.reload.attributes
    end

    it "allows cross-admin maintenance and revokes both actions after demotion" do
      user.update!(admin: true)
      log_in
      other = create(:item, creator: nil)
      patch api_v1_item_path(other), params: { name: "Rye" }
      expect(other.reload.name).to eq("Rye")
      delete_item(other.id)
      expect(response).to have_http_status(:no_content)
      user.update!(admin: false)
      patch api_v1_item_path(item), params: { name: "Pear" }
      expect(response).to have_http_status(:forbidden)
      delete_item
      expect(response).to have_http_status(:forbidden)
      expect(item.reload).to have_attributes(name: "Apple", deleted_at: nil)
    end

    context "when deleting your own item" do
      before { user.update!(admin: true) }
      before { log_in }

      it "responds with no content" do
        delete_item
        expect(response).to have_http_status(:no_content)
        expect(response.body).to be_empty
      end

      it "keeps the row but marks it as deleted now" do
        freeze_time do
          expect { delete_item }.not_to change(Item, :count)
          expect(item.reload.deleted_at).to eq(Time.current)
        end
      end

      it "removes it from everyone's favorites" do
        create(:favorite_item, item: item, user: user)
        create(:favorite_item, item: item)
        expect { delete_item }.to change(FavoriteItem, :count).by(-2)
      end

      it "keeps it in recipes and food logs" do
        create(:recipe_item, item: item)
        create(:food_log_entry, item: item, user: user)
        expect { delete_item }.not_to change { [ RecipeItem.count, FoodLogEntry.count ] }
      end

      it "lets an admin reuse the retired name" do
        user.update!(admin: true)
        delete_item
        post api_v1_items_path, params: valid_params.merge(name: "Apple"), as: :json
        expect(response).to have_http_status(:created)
      end

      it "can no longer be updated" do
        delete_item
        patch api_v1_item_path(item), params: { name: "Back again" }, as: :json
        expect(response).to have_http_status(:not_found)
      end

      it "says not found when deleted a second time" do
        delete_item
        delete_item
        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
      end
    end

    shared_examples "rejected deletion" do |status:, body:|
      it "responds with #{status} and changes nothing" do
        create(:favorite_item, item: target)
        expect { delete_item(target.id) }.not_to change { [ saved_values(target), FavoriteItem.count ] }
        expect(response).to have_http_status(status)
        expect(response.parsed_body).to eq(body)
      end
    end

    context "when logged in" do
      before { log_in }

      context "when the item belongs to someone else" do
        let(:target) { create(:item, creator: create(:user)) }

        it_behaves_like "rejected deletion", status: :forbidden, body: { "code" => 106, "message" => "Access denied" }
      end

      context "when the item has no creator" do
        let(:target) { create(:item, creator: nil) }

        it_behaves_like "rejected deletion", status: :forbidden, body: { "code" => 106, "message" => "Access denied" }
      end

      context "when the item does not exist" do
        it "says it was not found" do
          delete_item(999_999_999)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when the id is not a number" do
        it "does not find the route" do
          delete "/api/v1/items/abc"
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context "when not logged in" do
      let(:target) { item }

      it_behaves_like "rejected deletion", status: :unauthorized, body: { "code" => 100, "message" => "Unauthorized" }
    end
  end

  describe "GET /api/v1/items/:id" do
    let!(:item) do
      create(
        :item,
        creator: user,
        image_url: "https://example.com/images/apple.png",
        name: "Apple",
        calories_per_100g: 52,
        fat_per_100g: 0.2,
        carbohydrate_per_100g: 14,
        protein_per_100g: 0.3,
        salt_per_100g: 0
      )
    end

    def show_item(id = item.id)
      get api_v1_item_path(id)
    end

    context "when logged in" do
      before { log_in }

      it "returns the item with numbers, not text" do
        show_item
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to eq(
          "code" => 0,
          "item" => {
            "id" => item.id,
            "ingredient_version" => item.ingredient_version,
            "category" => "produce",
            "favorite_count" => 0,
            "creator_id" => user.id,
            "image_url" => "https://example.com/images/apple.png",
            "name" => "Apple",
            "calories_per_100g" => 52.0,
            "fat_per_100g" => 0.2,
            "carbohydrate_per_100g" => 14.0,
            "protein_per_100g" => 0.3,
            "salt_per_100g" => 0.0
          }
        )
      end

      it "returns someone else's item too" do
        other_user = create(:user)
        other_item = create(:item, creator: other_user)
        show_item(other_item.id)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["item"]).to include("id" => other_item.id, "creator_id" => other_user.id)
      end

      it "returns null creator_id for an item without a creator" do
        orphan = create(:item, creator: nil)
        show_item(orphan.id)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["item"]).to include("id" => orphan.id, "creator_id" => nil)
      end

      it "changes nothing" do
        expect { show_item }.not_to change { item.reload.attributes }
      end

      context "when the item is deleted" do
        it "says it was not found" do
          deleted = create(:item, :deleted, creator: user)
          show_item(deleted.id)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when the item does not exist" do
        it "says it was not found" do
          show_item(999_999_999)
          expect(response).to have_http_status(:not_found)
          expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
        end
      end

      context "when the id is not a number" do
        it "does not find the route" do
          get "/api/v1/items/abc"
          expect(response).to have_http_status(:not_found)
        end
      end
    end

    context "when not logged in" do
      it "still returns the item, because items are public" do
        show_item
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body).to include("code" => 0, "item" => include("id" => item.id, "name" => "Apple"))
      end

      it "still hides deleted items" do
        show_item(create(:item, :deleted).id)
        expect(response).to have_http_status(:not_found)
        expect(response.parsed_body).to eq("code" => 104, "message" => "Not found")
      end
    end
  end

  describe "GET /api/v1/items" do
    def index_items(params = {})
      get api_v1_items_path, params: params
    end

    def item_names
      response.parsed_body["items"].pluck("name")
    end

    it "returns active items, with the same fields as GET /api/v1/items/:id" do
      item = create(:item, name: "Apple")
      index_items
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["code"]).to eq(0)

      listed_item = response.parsed_body["items"].sole
      get api_v1_item_path(item)
      expect(listed_item).to eq(response.parsed_body["item"])
    end

    it "returns the nutrients as numbers, not text" do
      create(:item, calories_per_100g: 52)
      index_items
      expect(response.parsed_body["items"].sole["calories_per_100g"]).to eq(52.0)
    end

    it "sorts items by name" do
      %w[Cherry apple Banana].each { |name| create(:item, name: name) }
      index_items
      expect(item_names).to eq(%w[apple Banana Cherry])
    end

    it "leaves out deleted items, in the list and in the count" do
      create(:item, name: "Apple")
      create(:item, :deleted, name: "Old apple")
      index_items
      expect(item_names).to eq([ "Apple" ])
      expect(response.parsed_body["pagination"]["total_entries"]).to eq(1)
    end

    it "works without logging in, because items are public" do
      create(:item)
      index_items
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["items"].size).to eq(1)
    end

    it "works when logged in too" do
      create(:item)
      log_in
      index_items
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body["items"].size).to eq(1)
    end

    it "changes nothing" do
      create(:item)
      expect { index_items }.not_to change { Item.all.map(&:attributes) }
    end

    context "when there are more items than fit on one page" do
      before { %w[A B C D E].each { |name| create(:item, name: name) } }

      it "returns the requested page" do
        index_items(page: 2, per_page: 2)
        expect(item_names).to eq(%w[C D])
        expect(response.parsed_body["pagination"])
          .to eq("current_page" => 2, "total_pages" => 3, "total_entries" => 5, "per_page" => 2)
      end

      it "returns the leftover items on the last page" do
        index_items(page: 3, per_page: 2)
        expect(item_names).to eq(%w[E])
      end

      it "returns an empty list for a page past the end" do
        index_items(page: 9, per_page: 2)
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["items"]).to eq([])
      end

      it "uses the first page and default size when page and per_page are not given" do
        index_items
        expect(response.parsed_body["pagination"])
          .to eq("current_page" => 1, "total_pages" => 1, "total_entries" => 5, "per_page" => Paginate::DEFAULT_PER_PAGE)
      end

      it "treats page and per_page given as objects as not given" do
        index_items(page: { x: 2 }, per_page: { x: 2 })
        expect(response).to have_http_status(:ok)
        expect(response.parsed_body["pagination"]).to include("current_page" => 1, "per_page" => Paginate::DEFAULT_PER_PAGE)
      end
    end

    it "uses the default page size" do
      create_list(:item, Paginate::DEFAULT_PER_PAGE + 1)
      index_items
      expect(response.parsed_body["items"].size).to eq(Paginate::DEFAULT_PER_PAGE)
      expect(response.parsed_body["pagination"]).to include("total_pages" => 2, "total_entries" => 21)
    end

    it "returns an empty list and zero pages when there are no items" do
      index_items
      expect(response.parsed_body).to eq(
        "code" => 0,
        "items" => [],
        "has_other_foods" => false,
        "available_restaurants" => [],
        "pagination" => {
          "current_page" => 1, "total_pages" => 0, "total_entries" => 0, "per_page" => Paginate::DEFAULT_PER_PAGE
        }
      )
    end
  end
end
