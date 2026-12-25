require "rails_helper"

RSpec.describe "Private grocery lists" do
  let(:path) { "/api/v1/grocery_lists" }
  let(:owner) { create(:user) }
  let(:other) { create(:user) }

  it "changes the list revision for edits on any page" do
    sign_in_as(owner)
    list = GroceryList.create!(user: owner, name: "Shared")
    line = list.grocery_items.create!(name: "Coffee")
    get "#{path}/#{list.id}"
    revision = json.fetch("revision")
    line.update!(purchased: true)
    get "#{path}/#{list.id}"
    expect(json["revision"]).not_to eq(revision)
  end

  it "requires ownership for writes even if the read scope includes another list" do
    record = GroceryList.create!(user: owner, name: "Original")
    sign_in_as(other)
    allow(GroceryList).to receive(:accessible).with(other).and_return(GroceryList.all)
    patch "#{path}/#{record.id}", params: { name: "Unwanted" }
    expect(response).to have_http_status(:forbidden)
    expect(record.reload.name).to eq("Original")
  end

  it "scopes direct access, edits and deletion to the signed-in owner" do
    sign_in_as(owner)
    post path, params: { name: " " }
    expect(response).to have_http_status(:bad_request)
    post path, params: { name: "Weekend" }
    url = "#{path}/#{json.dig("list", "id")}"
    patch url, params: { name: "Sunday" }
    expect(json.dig("list", "name")).to eq("Sunday")
    sign_in_as(other)
    get path
    expect(json["lists"]).to be_empty
    get url
    expect(response).to have_http_status(:not_found)
    delete url
    expect(response).to have_http_status(:not_found)
    sign_in_as(owner)
    delete url
    expect(response).to have_http_status(:no_content)
  end
end
