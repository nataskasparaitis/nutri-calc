require "rails_helper"

RSpec.describe "LastMile coverage" do
  it "offers the public IKI catalog without promising coverage for a delivery address" do
    store = Store.find_or_create_by!(source: "lastmile", area: "")
    sign_in_as(create(:user, admin: true))
    get "/api/v1/stores"
    expect(json["stores"]).to include(hash_including("id" => store.id, "imports_available" => true, "channel" => "online"))
    url = "https://www.lastmile.lt/chain/IKI/product/Vilki-200-g-123"
    post "/api/v1/retail_imports", params: { store_id: store.id, url: url }
    expect(response).to have_http_status(:accepted)
    post "/api/v1/retail_imports", params: { store_id: store.id, url: url.sub("IKI", "Unverified") }
    expect(response).to have_http_status(:bad_request)
  end

  it "keeps unverified marketplace sellers unavailable for all areas" do
    sign_in_as(create(:user, admin: true))
    area = create(:store, source: "lastmile", area: "Vilnius")
    create(:store, source: "lastmile", area: "Kaunas")
    get "/api/v1/stores"
    stores = json["stores"].select { |store| store["source"] == "lastmile" }
    expect(stores.pluck("area")).to include("Vilnius", "Kaunas")
    expect(stores.select { |s| s["area"].present? }.pluck("imports_available")).to all(be(false))
    post "/api/v1/retail_imports", params: { store_id: area.id, url: product_url }
    expect(response).to have_http_status(:bad_request)
    expect { Rails.application.routes.recognize_path("/api/v1/retail/lastmile", method: :post) }
      .to raise_error(ActionController::RoutingError)
  end
end
