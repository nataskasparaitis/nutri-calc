# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Ali do
  it "only accepts a missing basis for a single 100 g pack with one panel" do
    client = instance_double(Retail::Client)
    template = '<div class="accordion">Svoris, kg 0.100</div><div class="accordion">Energetinė vertė 1340 kJ / 320 kcal, riebalų 10 g</div>'
    pages = [ "<h1>Orange</h1>#{template}", "<h1>Box rinkinys</h1>#{template}",
      "<h1>Bar</h1>#{template.sub("0.100", "0.120")}", "<h1>Piece</h1>#{template.sub("1340", "Porcija 20 g 1340")}" ]
    links = pages.map.with_index do |html, i|
      url = "https://alisokoladine.lt/products/item-#{i}"
      allow(client).to receive(:get).with(url).and_return(Nokogiri::HTML(html))
      "<url><loc>#{url}</loc></url>"
    end
    map = "<sitemapindex><sitemap><loc>https://alisokoladine.lt/sitemap_products_1.xml</loc></sitemap></sitemapindex>"
    allow(client).to receive(:download).and_return(map, "<urlset>#{links.join}</urlset>")
    rows = described_class.new(client).read
    expect(rows.pluck(:calories_per_portion)).to eq([ 320, nil, nil, nil ])
    expect(rows.first[:salt_per_portion]).to be_nil
  end

  it "reads a product sitemap, scales a dessert and keeps assorted labels separate" do
    client = instance_double(Retail::Client)
    index = "https://alisokoladine.lt/sitemap_products_1.xml?from=1&to=2"
    map = "<sitemapindex><sitemap><loc>#{index.gsub("&", "&amp;")}</loc></sitemap></sitemapindex>"
    allow(client).to receive(:download).with(described_class::INDEX, remaining: 3).and_return(map)
    urls = %w[fruit tea gift mug].map { |id| "https://alisokoladine.lt/products/#{id}" }
    list = (urls + [ "https://other.invalid/products/fruit", urls.first ]).map { |u| "<url><loc>#{u}</loc></url>" }
    allow(client).to receive(:download).with(index, remaining: 3).and_return("<urlset>#{list.join}</urlset>")
    panel = "100 g 1255 kJ / 300 kcal, riebalų 16g, iš jų sočiųjų riebalų rūgščių 7g, angliavandenių 34g, baltymų 5g, druskos 0,17 g"
    dessert = %(<h1>Fruit</h1><meta property="og:image" content="http://alisokoladine.lt/fruit.png">
      <div class="accordion">Svoris, kg 0.125</div><div class="accordion">#{panel}</div>)
    html = [ dessert, "<h1>Tea</h1>", dessert.sub("Fruit", "Gift").sub(panel, panel * 2), "<h1>Puodelis</h1>" ]
    urls.zip(html).each { |url, body| expect(client).to receive(:get).with(url).once.and_return(Nokogiri::HTML(body)) }

    source = described_class.new(client)
    expect(source.read).to contain_exactly(
      include(package_weight_grams: 125, calories_per_portion: 375, salt_per_portion: 0.21, fat_per_portion: 20,
        image_url: "https://alisokoladine.lt/fruit.png"),
      include(name: /Tea/, package_weight_grams: nil, image_url: nil),
      include(name: /Gift/, menu_note: /single confirmed/))
    expect(source.skipped.one?).to be(true)
  end
end
