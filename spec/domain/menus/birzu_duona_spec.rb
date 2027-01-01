# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::BirzuDuona do
  it "keeps the weighed label independent of packs and collapses identical weighed products" do
    client = instance_double(Retail::Client)
    panel = [ [ "Energinė vertė", "1603 kJ / 381 kca" ], [ "Riebalai", "11 g" ], [ "Angliavandeniai", "60 g" ],
      [ "Cukrūs", "0,6 g" ], [ "Baltymai", "10 g" ], [ "Druska", "1,0 g" ] ].map do |label, value|
      %(<div class="composition-row"><div class="composition-col">#{label}</div><div class="composition-col">#{value}</div></div>)
    end.join
    bread = %(<h1>Duona</h1><main>Fasavimas: 0,4 kg.</main><h5>Maistinė vertė 100g.</h5><div class="composition-table">#{panel}</div>)
    pages = [ bread, bread.sub("0,4 kg", "70 g x 3 vnt"), bread.sub("0,4 kg", "70 g ir 500 g"),
      "<h1>Honey</h1><main>EAN: 12345678</main>",
      bread.sub("0,4 kg", "550 kg").sub("Duona", "Pyragas"),
      bread.sub("100g", "1 vnt").sub("Duona", "Medus").sub("</main>", " EAN kodas: 4006381333931</main>"), "<h1></h1>", bread.sub(panel, "").sub("Duona", "Kremas") ]
    index = pages.each_with_index.map do |body, i|
      url = "https://www.birzuduona.lt/gaminame/item-#{i}/"
      expect(client).to receive(:get).with(url).and_return(Nokogiri::HTML(body))
      "<url><loc>#{url}</loc></url>"
    end
    allow(client).to receive(:download).with(described_class::INDEX, remaining: 3).and_return("<urlset>#{index.join}</urlset>")

    source = described_class.new(client)
    expect(source.read).to contain_exactly(
      include(name: /Duona/, package_weight_grams: 400, calories_per_100g: 381, carbohydrate_per_100g: 60, salt_per_100g: 1),
      include(name: /Duona/, package_weight_grams: nil, calories_per_100g: 381),
      include(name: /Pyragas/, package_weight_grams: nil, calories_per_100g: 381),
      include(name: /Honey/, nutrition_source: satisfy { |meta| !meta.key?("ean") }),
      include(name: /Medus/, menu_note: /No confirmed/, nutrition_source: include("ean" => "4006381333931")),
      include(name: /Kremas/, menu_note: /omits/))
    expect(source.skipped.one?).to be(true)
  end
end
