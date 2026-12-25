require "rails_helper"

RSpec.describe "Account store preferences" do
  let(:user) { create(:user) }
  let(:store) { create(:store) }
  let(:path) { "/api/v1/users/#{user.id}/store_preferences" }
  let(:choices) { { area: store.area, channel: "online", cards: [ "rimi" ], stores: [ store.id ] } }

  it "saves only durable settings, restores them on sign-in and lets the owner forget them" do
    sign_in_as(user)
    put path, params: choices.merge(coupons: "today", admin: true), as: :json
    expect(response).to have_http_status(:no_content)
    expect(user.reload).not_to be_admin
    get api_v1_session_path
    expect(json["user"]["store_preferences"]).to eq(choices.stringify_keys)
    delete path
    expect(response).to have_http_status(:no_content)
    get api_v1_session_path
    expect(json["user"]).not_to have_key("store_preferences")
  end

  it "requires the owner even when the caller is an admin" do
    put path, params: choices, as: :json
    expect(response).to have_http_status(:unauthorized)
    sign_in_as(create(:user, admin: true))
    put path, params: choices, as: :json
    expect(response).to have_http_status(:forbidden)
    delete path
    expect(response).to have_http_status(:forbidden)
  end

  it "accepts all stores and rejects invalid replacements without losing prior choices" do
    sign_in_as(user)
    all = { area: "", channel: "", cards: [ "iki" ], stores: [] }
    put path, params: choices.merge(stores: []), as: :json
    expect(response).to have_http_status(:no_content)
    put path, params: all, as: :json
    expect(response).to have_http_status(:no_content)
    [ { area: 5 }, { area: "missing", stores: [] }, { channel: "pickup" }, { channel: "in_store" },
      { cards: %w[secret] }, { cards: %w[iki iki] }, { stores: [ "1" ] }, { stores: [ 0 ] },
      { stores: [ store.id, store.id ] }, { stores: {} } ].each do |invalid|
      put path, params: choices.merge(invalid), as: :json
      expect(response).to have_http_status(:bad_request)
    end
    expect(user.reload.store_preferences).to eq(all.stringify_keys)
  end
end
