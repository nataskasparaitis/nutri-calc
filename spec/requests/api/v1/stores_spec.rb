require "rails_helper"

RSpec.describe "Store directory" do
  it "distinguishes channels and branches" do
    sign_in_as(create(:user))
    %w[Vilnius Kaunas].each { |area| Store.create!(source: "rimi", area: area) }
    %w[barbora maxima].each { |source| Store.find_or_create_by!(source: source) }
    get "/api/v1/stores"
    stores = json.fetch("stores")
    expect(stores.pluck("area")).to include("Kaunas", "Vilnius")
    expect(stores).to include(
      include("retailer" => "Barbora", "channel" => "online"),
      include("retailer" => "Maxima", "channel" => "in_store", "coverage" => "promotions")
    )
  end
end
