# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Ali do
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
