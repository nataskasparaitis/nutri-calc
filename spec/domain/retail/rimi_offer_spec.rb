require "rails_helper"

RSpec.describe Retail::RimiOffer do
  let(:page) { sample_page }
  let(:card) { page.at_css(".product__main-info") }
  let(:offer) { JSON.parse(page.at_css("script").text).fetch("offers") }
  let(:reader) { described_class.new(card, offer) }

  it "flags conflicting regular prices on the same pack" do
    card.add_child('<span class="card__old-price">2,20€</span>')
    expect(reader.read).to be_nil
  end

  it "distinguishes the TOSTE discount from the unit price and a full-price check" do
    expect(reader.read).to include(price_cents: 179, discount_price_cents: 111, valid_until: Time.utc(2027, 1, 4, 22))
    full = Retail::RimiProduct.new(sample_page(285343), product_url(285343)).read
    expect(full[:price]).to eq(price_cents: 199)
    card.at_css(".price__old-price").remove
    expect(reader.read).to be_nil
    offer.delete("priceValidUntil")
    expect(reader.read).to eq(price_cents: 111)
  end

  it "keeps restrictions on category cards and rejects ambiguous or broken prices" do
    card.at_css(".price__old-price")["class"] = "card__old-price"
    card.add_child("<p>Mano Rimi, ne daugiau kaip 3 vnt</p>")
    expect(reader.read).to include(loyalty: "rimi", limit_packs: 3)
    card.add_child("<p>perkant 5</p>")
    expect(reader.read).to be_nil
    card.at_css(".card__old-price").content = "?"
    expect(reader.read).to be_nil
    offer["price"] = "1.20"
    expect(reader.read).to be_nil
    offer["price"] = "?"
    expect(reader.read).to be_nil
    offer["availability"] = "OutOfStock"
    expect(reader.read).to eq(available: false)
  end
end
