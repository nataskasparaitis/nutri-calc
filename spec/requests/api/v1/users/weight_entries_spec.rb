require "rails_helper"

RSpec.describe "Api::V1::Users::WeightEntries" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  let(:path) { "#{root}/weight_entries" }
  let(:values) { { measured_on: "2026-03-16", kilograms: 72.55 } }

  it "creates, corrects and removes a measurement and orders by date" do
    log_in
    post path, params: values, as: :json
    expect(response).to have_http_status(:created)
    id = response.parsed_body.fetch("weight_entry").fetch("id")
    post path, params: values.merge(measured_on: "2026-03-15"), as: :json
    patch "#{path}/#{id}", params: { kilograms: 72.65 }, as: :json
    expect(response).to have_http_status(:ok)
    get path
    expect(response.parsed_body.fetch("weight_entries").pluck("kilograms")).to eq([ 72.55, 72.65 ])
    delete "#{path}/#{id}"
    expect(response).to have_http_status(:no_content)
    expect(user.weight_entries.count).to eq(1)
  end

  it "finds a measurement by date only within the current account" do
    log_in
    mine = user.weight_entries.create!(values)
    user.weight_entries.create!(values.merge(measured_on: "2026-03-15"))
    create(:user).weight_entries.create!(values)
    get path, params: { measured_on: values[:measured_on] }
    expect(json["weight_entries"].pluck("id")).to eq([ mine.id ])
    get path, params: { measured_on: "not-a-date" }
    expect(response).to have_http_status(:bad_request)
  end

  it "rejects duplicate dates and malformed measurements" do
    log_in
    user.weight_entries.create!(values)
    [ values, {}, { kilograms: 5 }, values.merge(kilograms: 0), values.merge(measured_on: "2026-02-29") ].each do |change|
      post path, params: change, as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(user.weight_entries.count).to eq(1)
  end

  it "keeps measurements private" do
    get path
    expect(response).to have_http_status(:unauthorized)
    log_in
    other = create(:user).weight_entries.create!(values)
    get "/api/v1/users/#{other.user_id}/weight_entries"
    expect(response).to have_http_status(:forbidden)
    patch "#{path}/#{other.id}", params: values
    expect(response).to have_http_status(:not_found)
    delete "#{path}/#{other.id}"
    expect(response).to have_http_status(:not_found)
  end
end
