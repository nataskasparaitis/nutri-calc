require "rails_helper"

RSpec.describe Retail::Iki do
  include ActiveSupport::Testing::TimeHelpers

  let(:page) { sample_page("iki") }
  let(:url) { "https://iki.lt/akcijos/duona-ir-jos-gaminiai/" }
  let(:store) { create(:store, source: "iki") }

  before do
    travel_to(Time.utc(2026, 12, 24))
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(page)
    allow_any_instance_of(Retail::Client).to receive(:download).and_raise(Retail::Client::Missing)
  end

  it "previews a card offer with explicit coverage and excludes incomplete rows" do
    batch = RetailImport.create!(store: store, user: create(:user, admin: true), url: url, max_products: 5)
    RetailPreviewJob.perform_now(batch.id)
    expect(batch.import_rows.pluck(:state)).to contain_exactly("preview", "excluded")
    data = described_class.read("#{url}#kibinas")
    expect(data[:price][:store_terms]).to eq("IKI + Express")
    expect(data[:price]).to include(advertised_price_cents: 129, loyalty: "iki")
    expect { described_class.read("#{url}#missing") }.to raise_error(Retail::Client::Failure)
    allow_any_instance_of(Retail::Client).to receive(:get).and_raise(Retail::Client::Failure)
    retry_batch = batch.dup
    retry_batch.save!
    RetailPreviewJob.perform_now(retry_batch.id)
    expect(retry_batch.reload.complete).to be(false)
  end

  it "expires restricted 1+1 offers without inferring shelf prices" do
    page.at_css("p").content = "120 g, 1+1 su programėle"
    data = described_class.entries(url).first
    expect(data[:price][:store_terms]).to eq("IKI")
    listing = create(:store_item, store: store)
    observation = listing.item_prices.create!(**data[:price], checked_at: Time.current)
    expect(observation.effective_price(Time.current)).to be_nil
    options = { price: observation, packs: 2, cards: [], coupons: [], at: Time.current }
    expect(Pricing::Quote.for(**options)).to be_nil
    expect(Pricing::Quote.for(**options.merge(cards: [ "iki" ], coupons: [ "iki_app" ]))[:total_cents]).to eq(129)
    observation.valid_until = 1.hour.ago
    expect(observation.current?(Time.current)).to be(false)
  end

  it "requires a clear quantity, price and date" do
    page.at_css(".price_block_wrapper")["class"] = "regular"
    expect(described_class.entries(url).first[:excluded]).to eq(:unverified_price)
    page.at_css("p").content = "Tik IKI EXPRESS"
    expect(described_class.entries(url).first[:excluded]).to eq(:unclear_terms)
    page.at_css("p").content = "?"
    expect(described_class.entries(url).first[:excluded]).to eq(:ambiguous_pack)
    page.css("p").last.content = "Galioja: 12.21 - 13.42"
    expect(described_class.entries(url).first[:excluded]).to eq(:invalid_period)
  end

  it "keeps 2+1 terms and excludes unsupported deals" do
    page.at_css("p").content = "120 g, 2 + 1"
    expect(described_class.entries(url).first[:price]).to include(buy: 3, pay: 2, price_cents: 129)
    [ "3+2", "perkant 5", "2+1+1" ].each do |term|
      page.at_css("p").content = "120 g, #{term}"
      expect(described_class.entries(url).first[:excluded]).to eq(:unclear_terms)
    end
  end
end
