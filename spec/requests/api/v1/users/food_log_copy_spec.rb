require "rails_helper"

RSpec.describe "Api::V1::Users::FoodLogCopy" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  let(:path) { "#{root}/food_log_entries" }
  let(:day) { Date.new(2026, 3, 16) }
  let(:entry) { create(:food_log_entry, user: user, eaten_on: day, meal: "lunch") }
  let(:headers) { { "Idempotency-Key" => "test-copy" } }

  before { log_in }

  it "copies the saved nutrition and returns the same IDs on retries" do
    entry.item.update!(calories_per_100g: 200)
    url = "#{path}/#{entry.id}/duplicate"
    2.times do
      post url, params: { to: day + 1 }, headers: headers, as: :json
      expect(response).to have_http_status(:created)
      copy = user.food_log_entries.find(response.parsed_body.fetch("entry_ids").sole)
      expect(copy).to have_attributes(eaten_on: day + 1, meal: "lunch", nutrition_snapshot: entry.nutrition_snapshot)
    end
    expect(user.food_log_entries.count).to eq(2)
    post url, params: { to: day + 2 }, headers: headers, as: :json
    expect(response).to have_http_status(:bad_request)
  end

  it "inserts a whole day in batches, preserving source order and stable retry IDs" do
    create_list(:food_log_entry, 14, user: user, eaten_on: day, item: item)
    inserts = []
    count = ->(event) { inserts << event.payload[:sql] if event.payload[:sql].match?(/INSERT INTO .food_log_entries/i) }
    ActiveSupport::Notifications.subscribed(count, "sql.active_record") do
      2.times { post "#{path}/copy_day", params: { from: day, to: day + 1 }, headers: headers, as: :json }
    end
    expect(inserts.size).to eq(1)
    ids = user.food_log_entries.where(eaten_on: day + 1).order(:id).ids
    expect(ids.size).to eq(14)
    expect(json["entry_ids"]).to eq(ids)
  end

  it "copies just the requested day and rolls back if any source was retired" do
    entry
    another = create(:food_log_entry, user: user, eaten_on: day)
    create(:food_log_entry, eaten_on: day)
    create(:food_log_entry, user: user, eaten_on: day - 1)
    post "#{path}/copy_day", params: { from: day, to: day + 1 }, headers: headers, as: :json
    expect(response.parsed_body.fetch("entry_ids").size).to eq(2)
    another.item.update!(deleted_at: Time.current)
    post "#{path}/copy_day", params: { from: day, to: day + 2 }, headers: { "Idempotency-Key" => "again" }, as: :json
    expect(response).to have_http_status(:bad_request)
    expect(user.food_log_entries.where(eaten_on: day + 2)).to be_empty
  end

  it "requires a key and rejects same-day bulk copies and inaccessible paths" do
    post "#{path}/copy_day", params: { from: day, to: day + 1 }
    expect(response).to have_http_status(:bad_request)
    post "#{path}/copy_day", params: { from: day, to: day }, headers: headers
    expect(response).to have_http_status(:bad_request)
    post "#{path}/#{create(:food_log_entry).id}/duplicate", params: { to: day }, headers: headers
    expect(response).to have_http_status(:not_found)
    post "/api/v1/users/0/food_log_entries/copy_day", params: { from: day, to: day + 1 }, headers: headers
    expect(response).to have_http_status(:forbidden)
  end
end
