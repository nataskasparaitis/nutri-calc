# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Hesekebab do
  it "distinguishes promotions, ignores the combo calculator and reports incomplete panels" do
    client = instance_double(Retail::Client)
    source = described_class.new(client)
    root = described_class::ROOT
    urls = %w[plates/a akcijos/a plates/b plates/c].map { |path| "#{root}/#{path}" }
    links = [ root, *urls, urls.first, "https://example.org/plates/a" ].map { |url| %(<a href="#{url}"></a>) }
    allow(client).to receive(:get).with(root).and_return(Nokogiri::HTML(links.join))
    panel = <<~HTML
      <section class="product-holder"><h2>Plate</h2></section>
      <div id="tuotteenravintoarvot">51 kcal</div>
      <div id="tuotteenravintoarvot">porcija 500 g
        <div><span class="foodstuff-value">1 025</span> energija/kcal</div>
        <div><span class="foodstuff-value">45</span> riebalai/g</div>
        <div><span class="foodstuff-value">73</span> angliavandeniai/g</div>
        <div><span class="foodstuff-value">28</span> baltymai/g</div>
        <div><span class="foodstuff-value">3,4</span> druska/g</div>
      </div>
    HTML
    expect(client).to receive(:get).with(urls.first).once.and_return(Nokogiri::HTML(panel))
    promo = panel.sub("1 025", "910") + '<div class="product-image"><img src="https://example.org/a.jpg"></div>'
    allow(client).to receive(:get).with(urls[1]).and_return(Nokogiri::HTML(promo))
    allow(client).to receive(:get).with(urls[2]).and_return(Nokogiri::HTML(""))
    allow(client).to receive(:get).with(urls[3]).and_return(Nokogiri::HTML(panel.sub("druska", "?")))
    expect(source.read).to contain_exactly(
      include(name: "Döner HeseKebab & Gyros · Plate", package_weight_grams: 500, calories_per_portion: 1025, salt_per_portion: 3.4),
      include(name: /Plate \(akcija\)/, calories_per_portion: 910, image_url: "https://example.org/a.jpg"))
    expect(source.skipped.pluck(:url)).to eq(urls.last(2))
  end
end
