require "rails_helper"

RSpec.describe Retail::Barbora do
  let(:page) { sample_page("barbora") }
  let(:url) { "https://barbora.lt/p/skrudinamoji-sumustiniu-duona-toste-500-g" }
  let(:offer) { page.at_css("[data-cnstrc-item-id]") }

  before { allow_any_instance_of(Retail::Client).to receive(:get).and_return(page) }

  it "reads online product IDs and distinguishes AČIŪ from unrestricted offers" do
    expect(described_class.read(url)).to include(external_id: "000000000000469323", package_weight_grams: 500, price: { price_cents: 155 })
    offer.add_child('<span aria-label="Įprasta kaina: 2,09€"></span><meta itemprop="priceValidUntil" content="2027-01-04T23:59:59+0200">')
    expect(described_class.read(url)[:price]).to include(discount_price_cents: 155, price_cents: 209)
    offer.add_child('<span aria-label="Kaina su AČIŪ kortele: 1,55€"></span>')
    expect(described_class.read(url)[:price][:loyalty]).to eq("aciu")
    offer.at_css("meta")["content"] = "1.22"
    expect(described_class.read(url)[:price]).to be_nil
    offer.at_css("meta")["content"] = "?"
    expect(described_class.read(url)[:price]).to be_nil
  end

  it "reports unavailable products and damaged markup" do
    indicator = offer.at_css('[itemprop="availability"]')
    indicator["content"] = "OutOfStock"
    expect(described_class.read(url)[:price]).to eq(available: false)
    indicator.remove
    expect(described_class.read(url)[:price]).to be_nil
    offer.remove
    expect { described_class.read(url) }.to raise_error(Retail::Client::Failure)
  end

  it "discovers only catalog links" do
    catalog = "https://barbora.lt/c/Z1ZC/duonos-gaminiai-ir-konditerija"
    expect(described_class.allowed?(catalog)).to be(true)
    expect(described_class.product?(catalog)).to be(false)
    expect(described_class.next_page(page)).to be_nil
    page.at_css("body").add_child('<a rel="next" href="/c/code/duona?page=2"></a><a href="/p/duona"></a>')
    expect(described_class.links(page)).to eq([ "https://barbora.lt/p/duona" ])
    expect(described_class.next_page(page)).to end_with("?page=2")
  end
end
