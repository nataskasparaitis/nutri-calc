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

  it "includes empty dates in chronological history and in the average" do
    create(:food_log_entry, user: user, eaten_on: date, grams: 100)
    create(:food_log_entry, :for_recipe, user: user, eaten_on: date + 2)
    create(:food_log_entry, user: user, eaten_on: date - 1)
    log_in
    range = { from: date, to: date + 2 }
    get "#{root}/nutrition/summary", params: range
    expect(response.parsed_body).to include("days" => 3, "unknown_entries" => 1)
    expect(response.parsed_body.dig("totals", "calories")).to eq(123.45)
    expect(response.parsed_body.dig("daily_averages", "calories")).to be_nil
    expect(Users::Nutrition::Report).to receive(:for).once.and_call_original
    get "#{root}/nutrition/history", params: range.merge(summary: true)
    expect(json.dig("summary", "days")).to eq(3)
    expect(json.dig("summary", "totals", "calories")).to eq(123.45)
    days = response.parsed_body.fetch("history")
    expect(days.pluck("entry_count")).to eq([ 1, 0, 1 ])
    expect(days.pluck("date")).to eq((date..date + 2).map(&:iso8601))
    expect(days.map { |day| day.dig("totals", "calories") }).to eq([ 123.45, 0, 0 ])
  end

  it "reports known subtotals without inventing goals or averages for a partial label" do
    user.update!(nutrition_goals: { carbohydrate: 20, calories: 100 })
    create(:food_log_entry, user: user, item: create(:item, carbohydrate_per_100g: nil), grams: 100, eaten_on: date)
    create(:food_log_entry, user: user, grams: 100, eaten_on: date)
    log_in
    get "#{root}/nutrition/daily", params: { date: date }
    expect(response.parsed_body["missing_counts"]).to include("carbohydrate" => 1, "calories" => 0)
    expect(response.parsed_body.dig("nutrition", "carbohydrate")).to include("consumed" => 12.3, "remaining" => nil)
    expect(response.parsed_body.dig("nutrition", "calories", "remaining")).to eq(-146.9)
    get "#{root}/nutrition/summary", params: { from: date, to: date + 1 }
    expect(response.parsed_body["daily_averages"]).to include("calories" => 123.45, "carbohydrate" => nil)
    get "#{root}/nutrition/history", params: { from: date, to: date + 1 }
    expect(response.parsed_body["history"].map { |day| day["missing_counts"]["carbohydrate"] }).to eq([ 1, 0 ])
  end

  it "limits reports to 366 consecutive dates" do
    log_in
    [ date - 1, date + 366 ].each do |last|
      get "#{root}/nutrition/history", params: { from: date, to: last }
      expect(response).to have_http_status(:bad_request)
    end
    get "#{root}/nutrition/summary", params: { from: date, to: date }
    expect(response.parsed_body.fetch("days")).to eq(1)
  end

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
    expect(values.fetch("calories")).to eq("consumed" => 123.45, "goal" => 100, "remaining" => nil)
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
