require "rails_helper"

RSpec.describe Retail::Lidl do
  let(:page) { sample_page("lidl") }
  let(:url) { "https://www.lidl.lt/c/store/svarbiausios-sios-savaites-akcijos/a10023711" }

  it "uses store dates and actual packaging for Lidl Plus" do
    expect(described_class.allowed?(url)).to be(true)
    row, nonfood, broken = described_class.new.parse(page, url)
    expect(row[:package_weight_grams]).to eq(150)
    expect(row[:price]).to include(advertised_price_cents: 125, loyalty: "lidl_plus", limit_packs: 2)
    expect(nonfood[:excluded]).to eq(:nonfood)
    expect(broken[:excluded]).to eq(:unclear_offer)
  end

  it "distinguishes plain advertised prices from conflicting variants and image-only leaflets" do
    node = page.at_css("div")
    data = JSON.parse(node["data-grid-data"])
    prices = data["regionsPrices"]["1"]
    prices["currentPrice"] = prices.delete("currentLidlPlusPrice")["price"]
    node["data-grid-data"] = data.to_json
    expect(described_class.new.parse(page, url).first[:price]).not_to have_key(:loyalty)
    prices["currentPrice"]["variantsHaveDifferentPrices"] = true
    node["data-grid-data"] = data.to_json
    expect(described_class.new.parse(page, url).first[:excluded]).to eq(:ambiguous_variant)
    expect(described_class.new.parse(Nokogiri::HTML("<img>"), url).first[:excluded]).to eq(:unsupported_leaflet)
  end
end
