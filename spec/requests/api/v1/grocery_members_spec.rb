require "rails_helper"

RSpec.describe "Sharing groceries" do
  let(:owner) { create(:user) }
  let(:shopper) { create(:user) }
  let(:list) { GroceryList.create!(user: owner, name: "Fruit") }
  let(:path) { "/api/v1/grocery_lists/#{list.id}" }
  let(:members) { "#{path}/members" }

  it "allows leaving but limits changes to the owner" do
    sign_in_as(owner)
    post members, params: { nickname: owner.nickname }
    expect(response).to have_http_status(:bad_request)
    post members, params: { nickname: shopper.nickname }
    membership = "#{members}/#{json.dig("member", "id")}"
    post members, params: { nickname: shopper.nickname }
    expect(response).to have_http_status(:bad_request)
    other = list.grocery_members.create!(user: create(:user))
    sign_in_as(shopper)
    get members
    expect(json["members"].size).to eq(2)
    delete path
    expect(response).to have_http_status(:forbidden)
    delete "#{members}/#{other.id}"
    expect(response).to have_http_status(:forbidden)
    delete membership
    get path
    expect(response).to have_http_status(:not_found)
    sign_in_as(owner)
    delete "#{members}/#{other.id}"
    expect(response).to have_http_status(:no_content)
  end

  it "handles a simultaneous duplicate invite" do
    sign_in_as(owner)
    allow(User).to receive(:find_by!).and_raise(ActiveRecord::RecordNotUnique)
    post members, params: { nickname: shopper.nickname }
    expect(response).to have_http_status(:bad_request)
  end
end
