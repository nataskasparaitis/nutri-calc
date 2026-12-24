require "rails_helper"

RSpec.describe "Recipe metadata" do
  let(:owner) { create(:user) }
  let(:path) { "/api/v1/users/#{owner.id}/recipes" }

  before { sign_in_as(owner) }

  it "requires a valid owner decision and keeps all copies private" do
    post path, params: { name: "Rice", visibility: "public" }
    url = "#{path}/#{json.dig("recipe", "id")}"
    expect(json.dig("recipe", "visibility")).to eq("public")
    post "#{url}/duplicate", params: { name: "Copy" }
    expect(json.dig("recipe", "visibility")).to eq("private")
    patch url, params: { visibility: "friends" }
    expect(response).to have_http_status(:bad_request)
    patch url, params: { visibility: "private" }
    expect(json.dig("recipe", "visibility")).to eq("private")
    sign_in_as(create(:user))
    patch url, params: { visibility: "public" }
    expect(response).to have_http_status(:forbidden)
  end

  it "keeps optional multiline plain text through copies and export, then clears it" do
    notes = "Wash\nBoil for ten minutes."
    post path, params: { name: "Rice", description: notes }, as: :json
    url = "#{path}/#{json.dig("recipe", "id")}"
    post "#{url}/duplicate", params: { name: "Second" }
    expect(json.dig("recipe", "description")).to eq(notes)
    get "/api/v1/users/#{owner.id}/export"
    expect(response.body).to include("Boil for ten minutes.")
    patch url, params: { description: "New" }
    expect(json.dig("recipe", "description")).to eq("New")
    patch url, params: { description: " " }
    expect(json["recipe"]).not_to have_key("description")
    patch url, params: { description: nil }, as: :json
    expect(response).to have_http_status(:ok)
  end
end
