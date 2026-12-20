require "rails_helper"

RSpec.describe "Api::V1::Users::Sessions" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  let(:root) { "/api/v1/users/#{user.id}" }

  let(:path) { "#{root}/sessions" }

  it "lists only the owner's sessions and marks this device without leaking cookies" do
    other = create(:session)
    device = create(:session, user: user)
    log_in
    get path
    sessions = response.parsed_body.fetch("sessions")
    expect(sessions.pluck("current")).to eq([ true, false ])
    expect(sessions.last.keys).to match_array(%w[id current user_agent ip_address created_at])
    delete "#{path}/#{other.id}"
    expect(response).to have_http_status(:not_found)
    delete "#{path}/#{device.id}"
    expect(response).to have_http_status(:no_content)
    get api_v1_session_path
    expect(response).to have_http_status(:ok)
    delete "#{path}/#{sessions.first.fetch("id")}"
    get api_v1_session_path
    expect(response).to have_http_status(:unauthorized)
  end

  it "revokes all sessions only for the current account" do
    other = create(:session)
    create(:session, user: user)
    log_in
    delete "/api/v1/users/#{other.user_id}/sessions"
    expect(response).to have_http_status(:forbidden)
    delete path
    expect(response).to have_http_status(:no_content)
    expect(user.sessions.count).to eq(0)
    expect(other.reload).to be_persisted
    get path
    expect(response).to have_http_status(:unauthorized)
  end
end
