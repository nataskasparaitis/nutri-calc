require "rails_helper"

RSpec.describe "Api::V1::Users::PasswordResets" do
  let(:user) { create(:user) }
  let(:item) { create(:item) }

  def log_in
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  include ActiveJob::TestHelper
  include ActiveSupport::Testing::TimeHelpers

  let(:path) { "/api/v1/password_resets" }
  let(:new_password) { "a-different-local-password" }

  it "queues the same response for both addresses and delivers only to a registered user" do
    log_in
    email = user.email
    expect do
      perform_enqueued_jobs do
        [ email.upcase, "unknown@example.com" ].each do |address|
          post path, params: { email: address }, as: :json
          expect(response).to have_http_status(:accepted)
          expect(response.body).to be_empty
        end
      end
    end.to change(ActionMailer::Base.deliveries, :size).by(1)

    mail = ActionMailer::Base.deliveries.last
    expect(mail.to).to eq([ email ])
    token = mail.body.decoded.lines.map(&:strip).reject(&:empty?).second
    patch path, params: { token: token, password: "short" }, as: :json
    expect(response).to have_http_status(:bad_request)
    expect(user.sessions.count).to eq(1)
    patch path, params: { token: token, password: new_password }, as: :json
    expect(response).to have_http_status(:no_content)
    expect(user.reload.authenticate(new_password)).to eq(user)
    expect(user.sessions.count).to eq(0)
    patch path, params: { token: token, password: "replayed-password" }, as: :json
    expect(response).to have_http_status(:bad_request)
    get api_v1_session_path
    expect(response).to have_http_status(:unauthorized)
  end

  it "rejects expired and malformed tokens without changing credentials" do
    token = user.password_reset_token
    travel 16.minutes do
      [ token, "invalid" ].each do |value|
        patch path, params: { token: value, password: new_password }, as: :json
        expect(response).to have_http_status(:bad_request)
      end
    end
    expect(user.reload.authenticate(new_password)).to be(false)
  end
end
