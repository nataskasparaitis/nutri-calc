require "rails_helper"

RSpec.describe "LastMile coverage" do
  it "keeps unverified marketplace sellers unavailable for all areas" do
    sign_in_as(create(:user, admin: true))
    area = create(:store, source: "lastmile", area: "Vilnius")
    create(:store, source: "lastmile", area: "Kaunas")
    get "/api/v1/stores"
    stores = json["stores"].select { |store| store["source"] == "lastmile" }
    expect(stores.pluck("area")).to include("Vilnius", "Kaunas")
    expect(stores.pluck("imports_available")).to all(be(false))
    post "/api/v1/retail_imports", params: { store_id: area.id, url: product_url }
    expect(response).to have_http_status(:bad_request)
    expect { Rails.application.routes.recognize_path("/api/v1/retail/lastmile", method: :post) }
      .to raise_error(ActionController::RoutingError)
  end
end
