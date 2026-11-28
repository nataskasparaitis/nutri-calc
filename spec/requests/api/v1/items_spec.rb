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
      fiber_per_100g: 2.4,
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
    context "when logged in" do
      before { log_in }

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
              "creator_id" => user.id,
              "image_url" => "https://example.com/images/apple.png",
              "name" => "Apple",
              "calories_per_100g" => 52.0,
              "fat_per_100g" => 0.2,
              "carbohydrate_per_100g" => 14.0,
              "fiber_per_100g" => 2.4,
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
        "the image_url is not http or https" => [
          { image_url: "ftp://example.com/apple.png" }, { "image_url" => [ "must be an http or https URL" ] }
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

      %i[
        name calories_per_100g fat_per_100g carbohydrate_per_100g fiber_per_100g protein_per_100g salt_per_100g
      ].each do |field|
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
end
