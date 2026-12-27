require "rails_helper"

RSpec.describe "Sharing groceries" do
  let(:owner) { create(:user) }
  let(:shopper) { create(:user) }
  let(:list) { GroceryList.create!(user: owner, name: "Fruit") }
  let(:path) { "/api/v1/grocery_lists/#{list.id}" }
  let(:members) { "#{path}/members" }
  let(:inbox) { "/api/v1/grocery_invitations" }

  it "allows leaving but limits changes to the owner" do
    sign_in_as(owner)
    post members, params: { nickname: owner.nickname }
    expect(response).to have_http_status(:bad_request)
    post members, params: { nickname: shopper.nickname }
    id = json.dig("member", "id")
    membership = "#{members}/#{id}"
    expect(json.dig("member", "pending")).to be(true)
    post members, params: { nickname: shopper.nickname }
    expect(response).to have_http_status(:bad_request)
    other = list.grocery_members.create!(user: create(:user), accepted_at: Time.current)
    list.grocery_members.create!(user: create(:user))
    get members
    expect(json["members"].size).to eq(3)
    get inbox
    expect(json["invitations"]).to be_empty
    patch "#{inbox}/#{id}", params: { accept: true }, as: :json
    expect(response).to have_http_status(:not_found)
    sign_in_as(shopper)
    get inbox
    expect(json["invitations"].sole).to eq("id" => id, "name" => "Fruit", "owner" => owner.nickname)
    get "/api/v1/grocery_lists"
    expect(json["lists"]).to be_empty
    [ path, members, "#{path}/grocery_items", "#{path}/basket" ].each do |url|
      get url
      expect(response).to have_http_status(:not_found)
    end
    patch "#{inbox}/#{id}", params: { accept: "true" }, as: :json
    expect(response).to have_http_status(:bad_request)
    patch "#{inbox}/#{id}", params: { accept: true }, as: :json
    expect(json["list_id"]).to eq(list.id)
    delete "#{inbox}/#{id}"
    expect(response).to have_http_status(:not_found)
    get members
    expect(json["members"].size).to eq(2)
    expect(json["members"].pluck("pending")).to eq([ false, false ])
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

  it "lets the invitee decline and prevents acceptance after revocation" do
    invite = list.grocery_members.create!(user: shopper)
    sign_in_as(create(:user))
    delete "#{inbox}/#{invite.id}"
    expect(response).to have_http_status(:not_found)
    sign_in_as(shopper)
    delete "#{inbox}/#{invite.id}"
    expect(response).to have_http_status(:no_content)
    sign_in_as(owner)
    post members, params: { nickname: shopper.nickname }
    id = json.dig("member", "id")
    delete "#{members}/#{id}"
    expect(response).to have_http_status(:no_content)
    sign_in_as(shopper)
    patch "#{inbox}/#{id}", params: { accept: true }, as: :json
    expect(response).to have_http_status(:not_found)
    get path
    expect(response).to have_http_status(:not_found)
  end

  it "handles a simultaneous duplicate invite" do
    sign_in_as(owner)
    allow(User).to receive(:find_by!).and_raise(ActiveRecord::RecordNotUnique)
    post members, params: { nickname: shopper.nickname }
    expect(response).to have_http_status(:bad_request)
  end
end
