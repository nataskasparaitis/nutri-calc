# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::MonAmi do
  it "reads a split panel, avoids ambiguous scaling and excludes birthday candles" do
    client = instance_double(Retail::Client)
    cake = <<~HTML
      <h1>Cake</h1><div class="entry-summary">
        <p>Energinė vertė (100g): 1200 kJ / 287 kcal</p> <p>Maistinė vertė:</p>
        <p>Riebalai: 15,81 g</p> <p>Angliavandeniai: 31,97 g</p>
        <p>Baltymai: 3,58 g</p> <p>Druska: 0,14 g</p> <p>Grynasis svoris: apie 0,520 kg</p></div>
    HTML
    pages = [ cake, cake.sub("Cake", "Asorti"), cake.sub("287 kcal", "287 kcal / 150 kcal"), "<h1>Gimtadienio žvakutės</h1>" ]
    links = pages.map.with_index do |body, i|
      url = "https://monami.lt/produktas/cake-#{i}/"
      allow(client).to receive(:get).with(url).and_return(Nokogiri::HTML(body))
      "<url><loc>#{url}</loc></url>"
    end
    allow(client).to receive(:download).and_return("<urlset>#{links.join}</urlset>")
    source = described_class.new(client)
    expect(source.read).to contain_exactly(
      include(package_weight_grams: 520, calories_per_portion: 1492.4, salt_per_portion: 0.73, nutrition_source: include("estimated" => true)),
      include(name: /Asorti/, calories_per_100g: 287, package_weight_grams: nil),
      include(menu_note: /No single/))
    expect(source.skipped.one?).to be(true)
  end

  it "distinguishes estimated weight, variable cake sizes, missing labels and decorations" do
    client = instance_double(Retail::Client)
    urls = %w[bun cake set decor blank].map { |id| "https://monami.lt/produktas/#{id}/" }
    map = urls.map { |u| "<url><loc>#{u}</loc></url>" }.join
    allow(client).to receive(:download).and_return("<urlset>#{map}</urlset>")
    html = <<~HTML
      <h1>Bun</h1><div class="entry-summary">∼ 0,2 kg Energinė vertė 100 g.: 836 kJ/200 kcal.
      <p>Maistinė vertė 100 g.: riebalai – 10 g, baltymai – 5 g, angliavandeniai – 22,5 (iš kurių cukrų 1 g), druska – 0,15 g</p></div>
    HTML
    pages = [ html, html.sub("Bun", "Cake").sub("</div>", " Pasirinkite savybę</div>"),
      "<h1>Set</h1>", "<h1>Torto puošimas</h1>", "" ]
    urls.zip(pages).each { |url, body| allow(client).to receive(:get).with(url).and_return(Nokogiri::HTML(body)) }
    source = described_class.new(client)
    expect(source.read).to contain_exactly(
      include(name: /Bun/, calories_per_portion: 400, carbohydrate_per_portion: 45, salt_per_portion: 0.3, nutrition_source: include("estimated" => true)),
      include(name: /Cake/, calories_per_100g: 200, package_weight_grams: nil),
      include(name: /Set/, menu_note: /No single/))
    expect(source.skipped.size).to eq(2)
  end
end
