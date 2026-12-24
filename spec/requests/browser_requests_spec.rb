require "rails_helper"

RSpec.describe "Browser session boundary" do
  let(:user) { create(:user) }
  let(:credentials) { { email: user.email, password: user.password } }
  let(:headers) { { "Origin" => "http://www.example.com", "X-Nutri-Client" => "web", "Sec-Fetch-Site" => "same-origin" } }

  it "accepts same-origin browser writes and never caches private responses" do
    post api_v1_session_path, params: credentials, as: :json, headers: headers
    expect(response).to have_http_status(:created)
    get api_v1_session_path
    expect(response.headers["Cache-Control"]).to include("no-store")
    delete api_v1_session_path, headers: headers.except("Sec-Fetch-Site")
    expect(response).to have_http_status(:no_content)
  end

  it "rejects foreign, opaque and incomplete browser writes before sign-in or sign-out" do
    sign_in_as(user)
    attempts = [
      headers.merge("Origin" => "http://www.example.com:5555"),
      headers.merge("Origin" => "null"),
      headers.except("X-Nutri-Client"),
      headers.except("Origin"),
      headers.merge("Sec-Fetch-Site" => "same-site")
    ]

    attempts.each do |attempt|
      post api_v1_session_path, params: credentials, headers: attempt, as: :json
      expect(response).to have_http_status(:forbidden)
      delete api_v1_session_path, headers: attempt
      expect(response).to have_http_status(:forbidden)
    end
    expect(user.sessions.count).to eq(1)
  end
end
