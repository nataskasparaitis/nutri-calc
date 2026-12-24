require "rails_helper"

RSpec.describe Retail::Maxima do
  let(:page) { sample_page("maxima") }
  let(:url) { "https://www.maxima.lt/pasiulymai" }
  let(:card) { page.at_css("div") }

  it "requires a final individual amount and never applies it to Barbora" do
    expect(described_class.allowed?(url)).to be(true)
    row, percent = described_class.new.parse(page, url)
    expect(row[:price]).to include(advertised_price_cents: 115, loyalty: "aciu")
    expect(percent[:excluded]).to eq(:no_individual_price)
    card.at_css("h4").content = "2 rūšių, 150 g"
    expect(described_class.new.parse(page, url).first[:excluded]).to eq(:ambiguous_variant)
  end

  it "keeps explicit store and app constraints" do
    card.at_css("img")["alt"] = "Tik su programėle"
    card.add_child('<span class="offer-price-tag__meta-icon" title="XXX"></span>')
    price = described_class.new.parse(page, url).first[:price]
    expect(price[:coupon]).to eq("maxima_app")
    store = create(:store, source: "maxima", area: "X")
    listing = create(:store_item, store: store)
    observation = listing.item_prices.create!(**price, checked_at: Time.current)
    expect(observation.current?(Time.current)).to be(false)
    card.at_css(".offer-price-tag__meta-date").content = "Iki 14.14"
    expect(described_class.new.parse(page, url).first[:excluded]).to eq(:invalid_period)
  end

  it "keeps the complete multipack quantity" do
    card.at_css("h4").content = "Jogurtas, 6 × 100 g"
    expect(described_class.new.parse(page, url).first).to include(package_weight_grams: 600, package_count: 6)
  end
end
