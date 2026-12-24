require "rails_helper"

RSpec.describe "Diary meal assignment" do
  it "can clear the meal without changing a historical portion" do
    user = create(:user)
    sign_in_as(user)
    entry = create(:food_log_entry, user: user, meal: "lunch")
    snapshot = entry.nutrition_snapshot
    patch api_v1_user_food_log_entry_path(user, entry), params: { meal: nil }, as: :json
    expect(response).to have_http_status(:ok)
    expect(entry.reload.meal).to be_nil
    expect(entry.nutrition_snapshot).to eq(snapshot)
  end
end
