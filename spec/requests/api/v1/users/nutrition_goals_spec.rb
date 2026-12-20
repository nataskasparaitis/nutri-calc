require "rails_helper"

RSpec.describe "Api::V1::Users::NutritionGoals" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  let(:path) { "#{root}/nutrition_goals" }

  it "requires a session and checks the owner on reads and writes" do
    get path
    expect(response).to have_http_status(:unauthorized)
    log_in
    put "/api/v1/users/0/nutrition_goals", params: { calories: 1 }, as: :json
    expect(response).to have_http_status(:forbidden)
    get "/api/v1/users/0/nutrition_goals"
    expect(response).to have_http_status(:forbidden)
  end

  it "returns an empty object until targets are set and replaces the whole set" do
    log_in
    get path
    expect(response.parsed_body.fetch("nutrition_goals")).to eq({})
    put path, params: { calories: 2100, protein: 123.45, admin: true }, as: :json
    expect(response.parsed_body.fetch("nutrition_goals")).to eq("calories" => 2100, "protein" => 123.45)
    put path, params: { salt: 0 }, as: :json
    expect(user.reload.nutrition_goals).to eq("salt" => 0)
    expect(user).not_to be_admin
  end

  it "rejects empty or invalid replacements atomically" do
    log_in
    [ {}, { protein: -5 }, { salt: "0.001" }, { fat: [] } ].each do |values|
      put path, params: values, as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(user.reload.nutrition_goals).to be_nil
  end
end
