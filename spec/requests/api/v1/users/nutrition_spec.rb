require "rails_helper"

RSpec.describe "Api::V1::Users::Nutrition" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  let(:date) { Date.new(2026, 3, 16) }

  it "sums unrounded portions only for the requested user and date" do
    user.update!(nutrition_goals: { calories: 100 })
    create_list(:food_log_entry, 2, grams: 50, user: user, eaten_on: date)
    create(:food_log_entry, :for_recipe, user: user, eaten_on: date)
    create(:food_log_entry, user: user, eaten_on: date + 1)
    create(:food_log_entry, eaten_on: date)
    log_in
    get "#{root}/nutrition/daily", params: { date: date }
    expect(response.parsed_body.fetch("unknown_entries")).to eq(1)
    values = response.parsed_body.fetch("nutrition")
    expect(values.fetch("calories")).to eq("consumed" => 123.45, "goal" => 100, "remaining" => -23.45)
    expect(values.fetch("protein")).to include("remaining" => nil, "goal" => nil)
  end

  it "returns zero consumption for an empty day and rejects invalid dates" do
    log_in
    get "#{root}/nutrition/daily", params: { date: date }
    expect(response.parsed_body.dig("nutrition", "calories", "consumed")).to eq(0)
    get "#{root}/nutrition/daily", params: { date: "2026-02-29" }
    expect(response).to have_http_status(:bad_request)
    get "/api/v1/users/0/nutrition/daily", params: { date: date }
    expect(response).to have_http_status(:forbidden)
  end
end
