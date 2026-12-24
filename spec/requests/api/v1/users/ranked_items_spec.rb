require "rails_helper"

RSpec.describe "Api::V1::Users::RankedItems" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  it "searches for literal text in active item names" do
    match = create(:item, name: "Varškė 9%")
    create(:item, name: "Varškė 90")
    create(:item, :deleted, name: "Sūris 9%")
    get api_v1_items_path, params: { search: "  9% " }
    expect(response.parsed_body.fetch("items").pluck("id")).to eq([ match.id ])
    get api_v1_items_path, params: { search: "VARŠKĖ" }
    expect(response.parsed_body.dig("pagination", "total_entries")).to eq(2)
  end

  it "matches Lithuanian names with or without accents without treating punctuation as wildcards" do
    item = create(:item, name: "Varškė_9% su sūriu")
    create(:item, name: "VarskeX90")
    create(:item, :deleted, name: "Varškė_9% nebėra")
    [ "varske_9%", "VARŠKĖ_9%", "  SURIU  ", "Vars\u030cke\u0307_9%" ].each do |term|
      get api_v1_items_path, params: { search: term }
      expect(response.parsed_body.fetch("items").pluck("name")).to eq([ item.name ])
    end
    letters = create(:item, name: "ĄČĘĖĮŠŲŪŽ")
    get api_v1_items_path, params: { search: "aceeisuuz" }
    expect(response.parsed_body.fetch("items").pluck("id")).to eq([ letters.id ])
  end

  it "ranks active foods by the owner's dates or frequency before pagination" do
    log_in
    create_list(:food_log_entry, 2, user: user, item: item, eaten_on: Date.yesterday)
    newest = create(:food_log_entry, user: user)
    deleted = create(:food_log_entry, user: user)
    deleted.item.update!(deleted_at: Time.current)
    create(:food_log_entry, :for_recipe, user: user)
    create(:food_log_entry)
    get "#{root}/items/recent"
    expect(response.parsed_body.fetch("items").pluck("id")).to eq([ newest.item_id, item.id ])
    get "#{root}/items/frequent", params: { per_page: 1 }
    expect(response.parsed_body.fetch("items").sole.fetch("id")).to eq(item.id)
    expect(response.parsed_body.dig("pagination", "total_entries")).to eq(2)
    get "/api/v1/users/0/items/recent"
    expect(response).to have_http_status(:forbidden)
  end
end
