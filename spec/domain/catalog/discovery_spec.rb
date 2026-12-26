require "rails_helper"

RSpec.describe Catalog::Discovery do
  def map(*urls)
    Nokogiri::HTML(urls.map { |url| "<loc>#{url}</loc>" }.join)
  end

  def catalog(source)
    store = Store.find_or_create_by!(source: source, area: "")
    described_class.new(store).to_enum(:discover).to_a.flatten
  end

  def category(page, row)
    table = []
    [ { count: 61, limit: 60, offset: (page - 1) * 60 }, row ].each do |data|
      pairs = data.map do |key, value|
        table.push(key.to_s, value)
        [ "_#{table.size - 2}", table.size - 1 ]
      end
      table << pairs.to_h
    end
    table << { "_1" => 1, "bad" => -1 }
    Nokogiri::HTML("<script>#{Retail::BarboraData::PREFIX}#{table.to_json.to_json});</script>")
  end

  it "limits Rimi to groceries and discards known or repeated ids before detail requests" do
    store = Store.find_or_create_by!(source: "rimi", area: "")
    create(:store_item, store: store, external_id: "1")
    root = "https://www.rimi.lt/e-parduotuve/"
    part = root + "sitemaps/products/siteMap_rimiLtSite_Product_lt_1.xml"
    urls = %w[duonos-gaminiai-/bread vaiku-ir-kudikiu-prekes/kudikiu-koses vaisiai-darzoves-ir-geles/geles
      vaisiai-darzoves-ir-geles/vaisiai alkoholiniai-ir-nealkoholiniai-gerimai/nealkoholiniai-gerimai
      alkoholiniai-ir-nealkoholiniai-gerimai/alus].each_with_index.map do |path, i|
      "#{root}lt/produktai/#{path}/p/#{i + 1}"
    end
    urls << urls.last
    urls << "https://unrelated.invalid/"
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(map(part), map(*urls))
    expect(catalog("rimi").pluck(:external_id)).to eq(%w[2 4 5 6])
    provider = Catalog::Sitemaps.new("rimi")
    expect(provider.allowed?(part)).to be(true)
    expect(provider.allowed?("https://other.invalid/site.xml")).to be(false)
  end

  it "selects only IKI product codes from the marketplace sitemap" do
    root = "https://www.lastmile.lt/"
    part = root + "sitemap-1.xml"
    entries = %w[Bananas-33 Knyga-44 Nealkoholinis-alus-55 Alus-66 Invalid].map { |slug| root + "chain/IKI/product/" + slug }
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(map(part), map(*entries, root + "chain/Other/product/Food-11"))
    expect(catalog("lastmile").pluck(:external_id)).to eq(%w[33 55 66])
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(map)
    expect { catalog("lastmile") }.to raise_error(Retail::Client::Failure)
  end

  it "checks category membership, pagination and conditional prices" do
    url = "https://barbora.lt/c/3MVR/gerimai/vanduo"
    row = { id: "00023", url: "water", categoryPathUrl: "c/XYZ/gerimai/vanduo/abc", title: "Water",
      status: "active", isAlcohol: false, price: 2.5 }
    provider = Catalog::BarboraPages.new
    expect(provider.allowed?(url)).to be(true)
    expect(provider.allowed?("https://barbora.lt/c/XXXX/other")).to be(false)
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(map(url), category(1, row), category(2, row.merge(id: "24", promotion: true)))
    expect(catalog("barbora").pluck(:regular)).to eq([ 2.5, nil ])
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(map)
    expect { catalog("barbora") }.to raise_error(Retail::Client::Failure)
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(map(url), category(2, row))
    expect { catalog("barbora") }.to raise_error(Retail::Client::Failure)
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(map(url), category(1, row.merge(url: "../")), category(2, row.merge(categoryPathUrl: "c/X/other")))
    expect(catalog("barbora")).to be_empty
  end

  it "requires a verified drinks category for alcoholic listings" do
    url = "https://barbora.lt/c/PKOV/gerimai/alus"
    row = { id: "00023", url: "beer", categoryPathUrl: "c/XYZ/gerimai/alus/ipa", title: "Beer",
      status: "active", isAlcohol: true }
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(map(url), category(1, row), category(2, row.merge(categoryPathUrl: nil)))
    expect(catalog("barbora").pluck(:name)).to eq([ "Beer" ])
    expect(Catalog::BarboraPages.grocery?({})).to be(false)
  end

  it "fails closed on missing or broken storefront data" do
    [ "", "oops", "{}".to_json ].each do |body|
      html = Nokogiri::HTML("<script>#{Retail::BarboraData::PREFIX}#{body});</script>")
      expect { Retail::BarboraData.new(html) }.to raise_error(Retail::Client::Failure)
    end
    expect { Retail::BarboraData.new(map) }.to raise_error(Retail::Client::Failure)
  end

  it "reads each shared flyer once and excludes non-grocery categories and invalid offers" do
    page = sample_page("maxima")
    page.css("[data-offercard-offer-id]").each { |node| node["data-categories-multiple"] = "SG_CATEGORY_2" }
    page.at_css("body").add_child('<div data-offercard-offer-id="pet"></div>')
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(page)
    expect(catalog("maxima").size).to eq(1)
    allow_any_instance_of(Retail::Client).to receive(:get).and_return(sample_page("lidl"))
    expect(catalog("lidl")).not_to be_empty
  end
end
