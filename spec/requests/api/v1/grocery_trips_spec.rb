require "rails_helper"

RSpec.describe "Shared grocery trips" do
  let(:owner) { create(:user) }
  let(:shopper) { create(:user) }
  let(:list) { GroceryList.create!(user: owner, name: "Home") }
  let!(:membership) { list.grocery_members.create!(user: shopper, accepted_at: Time.current) }
  let(:path) { "/api/v1/grocery_lists/#{list.id}" }
  let(:items) { "#{path}/grocery_items" }
  let(:trips) { "#{path}/trips" }
  let(:bread) { list.grocery_items.create!(name: "Bread", quantity: 2, unit: "packs") }

  def checkout
    get items, params: { per_page: 1 }
    json.fetch("checkout")
  end

  def finish(selection)
    post trips, params: { revision: selection.fetch("revision") }, as: :json
  end

  it "completes just this shopper's checked items across pages and keeps the group reusable" do
    sign_in_as(shopper)
    bread.grocery_comments.create!(user: shopper, body: "Wholegrain")
    patch "#{items}/#{bread.id}", params: { purchased: true }, as: :json
    expect(json["item"]["checked_by"]).to eq(shopper.nickname)
    expect(json["item"]).not_to have_key("checked_by_id")
    milk = list.grocery_items.create!(name: "Milk", purchased: true, checked_by: shopper)
    waiting = list.grocery_items.create!(name: "Tea")
    selected = checkout
    expect(selected["count"]).to eq(2)
    sign_in_as(owner)
    patch "#{items}/#{bread.id}", params: { purchased: true }, as: :json
    expect(bread.reload.checked_by).to eq(shopper)
    other = list.grocery_items.create!(name: "Pear", purchased: true, checked_by: owner)
    expect(checkout["count"]).to eq(1)
    sign_in_as(shopper)
    finish(selected)
    expect(response).to have_http_status(:created)
    trip = json.fetch("trip")
    expect(trip).to include("buyer" => shopper.nickname, "item_count" => 2)
    expect(trip["completed_at"]).to be_present
    expect(list.reload.grocery_items).to contain_exactly(waiting, other)
    expect(bread.reload.grocery_comments.sole.body).to eq("Wholegrain")
    expect(checkout["count"]).to eq(0)
    finish(selected)
    expect(response).to have_http_status(:conflict)
    expect(list.grocery_trips.count).to eq(1)
    get "/api/v1/users/#{shopper.id}/export"
    expect(json.dig("export", "grocery_trips").sole["items"].pluck("name")).to eq(%w[Bread Milk])
    sign_in_as(owner)
    get trips
    expect(json["trips"]).to eq([ trip ])
    get "#{trips}/#{trip["id"]}", params: { per_page: 1 }
    expect(json["items"].sole).to include("name" => "Bread", "quantity" => "2.0", "unit" => "packs")
    get "#{trips}/#{trip["id"]}", params: { per_page: 1, page: 2 }
    expect(json["items"].sole["id"]).to eq(milk.id)
    patch "#{items}/#{bread.id}", params: { purchased: false }, as: :json
    expect(response).to have_http_status(:not_found)
    post items, params: { name: "Bread" }
    expect(response).to have_http_status(:created)
    expect(list.reload.grocery_items.size).to eq(3)
    finish(checkout)
    get trips
    expect(json["trips"].pluck("buyer")).to eq([ owner.nickname, shopper.nickname ])
    shopper.destroy!
    get trips
    expect(json["trips"].last["buyer"]).to be_nil
    delete path
    expect(GroceryTrip.where(grocery_list_id: list.id)).to be_empty
  end

  it "rejects stale selections without touching new checks or old unattributed purchases" do
    sign_in_as(owner)
    old = list.grocery_items.create!(name: "Old", purchased: true)
    expect(checkout["count"]).to eq(0)
    finish(checkout)
    expect(response).to have_http_status(:conflict)
    post trips
    expect(response).to have_http_status(:bad_request)
    patch "#{items}/#{bread.id}", params: { purchased: true }, as: :json
    selected = checkout
    patch "#{items}/#{bread.id}", params: { purchased: false }, as: :json
    expect(bread.reload.checked_by).to be_nil
    patch "#{items}/#{old.id}", params: { purchased: false }, as: :json
    patch "#{items}/#{old.id}", params: { purchased: true }, as: :json
    finish(selected)
    expect(response).to have_http_status(:conflict)
    expect(old.reload.checked_by).to eq(owner)
    expect(list.grocery_trips).to be_empty
  end

  it "does not grant access through a trip id, pending invitation or revoked membership" do
    sign_in_as(owner)
    bread.update!(purchased: true, checked_by: owner)
    finish(checkout)
    id = json.dig("trip", "id")
    another = GroceryList.create!(user: owner, name: "Private")
    get "/api/v1/grocery_lists/#{another.id}/trips/#{id}"
    expect(response).to have_http_status(:not_found)
    sign_in_as(shopper)
    membership.update!(accepted_at: nil)
    get trips
    expect(response).to have_http_status(:not_found)
    membership.destroy!
    get "#{trips}/#{id}"
    expect(response).to have_http_status(:not_found)
    post trips, params: { revision: "bad" }
    expect(response).to have_http_status(:not_found)
  end
end
