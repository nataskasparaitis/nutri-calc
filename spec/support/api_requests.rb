module ApiRequests
  def sign_in_as(user)
    post api_v1_session_path, params: { email: user.email, password: user.password }, as: :json
    expect(response).to have_http_status(:created)
  end

  def json
    response.parsed_body
  end
end

RSpec.configure { |config| config.include ApiRequests, type: :request }
