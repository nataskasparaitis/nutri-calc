require "rails_helper"

RSpec.describe "Retail sources" do
  it "validates the store and URL together" do
    sign_in_as(create(:user, admin: true))
    post "/api/v1/retail/validate", params: { store_id: create(:store).id, url: "https://www.rimi.lt/e-parduotuve/lt/produktai/duonos-gaminiai-/c/SH-3" }
    expect(json["supported"]).to be(true)
  end
end
