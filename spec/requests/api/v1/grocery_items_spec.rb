require "rails_helper"

RSpec.describe "Independent grocery checkboxes" do
  let(:owner) { create(:user) }
  let(:member) { create(:user) }
  let(:list) { GroceryList.create!(user: owner, name: "Home") }
  let!(:share) { list.grocery_members.create!(user: member) }
  let(:path) { "/api/v1/grocery_lists/#{list.id}/grocery_items" }

  it "keeps comments in order within one item and rechecks access after removal" do
    apple = list.grocery_items.create!(name: "Apple")
    pear = list.grocery_items.create!(name: "Pear")
    url = "#{path}/#{apple.id}/comments"
    sign_in_as(owner)
    post url, params: { body: " " }
    expect(response).to have_http_status(:bad_request)
    post url, params: { body: "Buy two" }
    sign_in_as(member)
    post url, params: { body: "We have some" }
    patch "#{path}/#{apple.id}", params: { purchased: true }, as: :json
    get url
    expect(json["comments"].pluck("nickname")).to eq([ owner.nickname, member.nickname ])
    get "#{path}/#{pear.id}/comments"
    expect(json["comments"]).to be_empty
    share.destroy!
    get url
    expect(response).to have_http_status(:not_found)
  end

  it "preserves both contributions and assigns explicit purchase states" do
    sign_in_as(owner)
    post path, params: { name: "   " }
    expect(response).to have_http_status(:bad_request)
    post path, params: { name: "Kitchen towels" }
    url = "#{path}/#{json.dig("item", "id")}"
    sign_in_as(member)
    post path, params: { name: "Jam" }
    get path
    expect(json["items"].pluck("name")).to eq([ "Kitchen towels", "Jam" ])
    [ true, true, false ].each do |state|
      patch url, params: { purchased: state }, as: :json
      expect(json.dig("item", "purchased")).to be(state)
    end
    patch url, params: { purchased: "false" }, as: :json
    expect(response).to have_http_status(:bad_request)
    elsewhere = GroceryList.create!(user: member, name: "Garden").grocery_items.create!(name: "Tools")
    patch "#{path}/#{elsewhere.id}", params: { purchased: true }, as: :json
    expect(response).to have_http_status(:not_found)
    share.destroy!
    get path
    expect(response).to have_http_status(:not_found)
  end
end
