require "rails_helper"

RSpec.describe "LastMile coverage" do
  it "keeps unverified marketplace sellers out of IKI comparisons" do
    sign_in_as(create(:user, admin: true))
    area = create(:store, source: "lastmile", area: "Vilnius")
    other = create(:store, source: "lastmile", area: "Kaunas")
    row = { store_id: area.id, seller: "IKI", area: area.area, branch: "North", available: true, price_cents: 159 }
    {
      wrong_seller: { seller: "Other" }, unverified_area: { store_id: other.id },
      unavailable: { available: false }, missing_price: { price_cents: nil }, unverified_source: {}
    }.each do |reason, change|
      post "/api/v1/retail/lastmile", params: row.merge(change), as: :json
      expect(json["reason"]).to eq(reason.to_s)
    end
    expect(area.details[:imports_available]).to be(false)
    expect(ItemPrice.count).to eq(0)
  end
end
