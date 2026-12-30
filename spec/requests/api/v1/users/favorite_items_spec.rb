require "rails_helper"

RSpec.describe "Api::V1::Users::FavoriteItems" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  describe "GET /api/v1/users/:user_id/favorite_items" do
    it "requires a session" do
      get api_v1_user_favorite_items_path(user)
      expect(response).to have_http_status(:unauthorized)
    end

    it "rejects a different user path" do
      log_in
      get api_v1_user_favorite_items_path(create(:user))
      expect(response).to have_http_status(:forbidden)
    end

    it "lists your favorite items with pagination" do
      log_in
      record = create(:favorite_item, user: user)
      create(:favorite_item)
      get api_v1_user_favorite_items_path(user), params: { per_page: 1 }
      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.fetch("favorite_items").pluck("id")).to eq([ record.id ])
      expect(response.parsed_body.fetch("pagination")).to include("total_entries" => 1, "per_page" => 1)
    end
  end

  describe "favorite membership for a page of foods" do
    def check(ids, owner: user)
      get "/api/v1/users/#{owner.id}/favorite_items/membership", params: { item_ids: ids }
    end

    it "only exposes the owner's requested memberships" do
      check(item.id)
      expect(response).to have_http_status(:unauthorized)
      log_in
      check(item.id, owner: create(:user))
      expect(response).to have_http_status(:forbidden)

      saved = create(:favorite_item, user: user)
      create(:favorite_item, user: user)
      create(:favorite_item, item: item)
      check("#{item.id},#{saved.item_id}")
      expect(response.parsed_body.fetch("memberships")).to eq(saved.item_id.to_s => saved.id)
      check(item.id)
      expect(response.parsed_body.fetch("memberships")).to eq({})
    end

    it "rejects malformed or oversized pages" do
      log_in
      [ "1,x", "0", "1,", Array.new(101, "1").join(",") ].each do |ids|
        check(ids)
        expect(response).to have_http_status(:bad_request)
      end
    end
  end

  describe "POST /api/v1/users/:user_id/favorite_items" do
    def add(id = item.id, owner: user)
      post api_v1_user_favorite_items_path(owner), params: { item_id: id }, as: :json
    end

    it "requires the owner to sign in" do
      expect { add }.not_to change(FavoriteItem, :count)
      expect(response).to have_http_status(:unauthorized)
      log_in
      expect { add(owner: create(:user)) }.not_to change(FavoriteItem, :count)
      expect(response).to have_http_status(:forbidden)
    end

    it "saves an active catalog item once per user" do
      create(:favorite_item, item: item)
      log_in
      expect { add }.to change(user.favorite_items, :count).by(1)
      expect(response).to have_http_status(:created)
      expect(response.parsed_body.dig("favorite_item", "item", "id")).to eq(item.id)
      expect { add }.not_to change(FavoriteItem, :count)
      expect(response).to have_http_status(:bad_request)
      expect(response.parsed_body.dig("errors", "item_id")).to eq([ "is already favorited" ])
    end

    it "rejects invalid IDs, deleted items and missing items" do
      log_in
      add("#{item.id}abc")
      expect(response).to have_http_status(:bad_request)
      [ create(:item, :deleted).id, 999_999_999 ].each do |id|
        expect { add(id) }.not_to change(FavoriteItem, :count)
        expect(response).to have_http_status(:not_found)
      end
    end
  end

  %i[get delete].each do |verb|
    describe "#{verb.upcase} /api/v1/users/:user_id/favorite_items/:id" do
      let(:favorite) { create(:favorite_item, user: user) }

      it "requires a session, checks the path and hides other users' favorites" do
        public_send(verb, api_v1_user_favorite_item_path(user, favorite))
        expect(response).to have_http_status(:unauthorized)
        log_in
        other = create(:favorite_item)
        public_send(verb, api_v1_user_favorite_item_path(other.user, other))
        expect(response).to have_http_status(:forbidden)
        public_send(verb, api_v1_user_favorite_item_path(user, other))
        expect(response).to have_http_status(:not_found)
        expect(other.reload).to be_persisted
      end
    end
  end

  it "shows the saved item and removes only the favorite" do
    log_in
    favorite = create(:favorite_item, user: user, item: item)
    path = api_v1_user_favorite_item_path(user, favorite)
    get path
    expect(response).to have_http_status(:ok)
    expect(response.parsed_body.fetch("favorite_item")).to eq(
      "id" => favorite.id, "item" => Items::Serialize.for(item: item).merge(favorite_count: 1, ingredient_version: item.ingredient_version).stringify_keys
    )
    expect { delete path }.to change(FavoriteItem, :count).by(-1)
    expect(response).to have_http_status(:no_content)
    expect(item.reload).to be_persisted
    delete path
    expect(response).to have_http_status(:not_found)
  end
end
