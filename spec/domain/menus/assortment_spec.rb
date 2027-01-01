require "rails_helper"

RSpec.describe Menus::Assortment do
  let(:box) { { name: "Mon Ami · Šventinis desertų asorti nr. 1", nutrition_source: { "unit" => "portion" } } }

  it "offers measured selections for known boxes without changing the source record" do
    [ box[:name], "ALI šokoladinė · Dovanų rinkinys nr. R1", "Crustum · MACARONS 16 vnt. dėžutė" ].each do |name|
      row = described_class.fill(box.merge(name: name))
      expect(row[:nutrition_source]).to include("unit" => "portion", "configurable" => true, "assortment" => true)
    end
    expect(box[:nutrition_source]).to eq("unit" => "portion")
  end

  it "keeps standard meal portions for combined orders and leaves unrelated or labelled items alone" do
    meal = described_class.fill(box.merge(name: "KFC · KFC Nuggets + padažai"))
    expect(meal[:nutrition_source]).to include("configurable" => true, "assortment" => false)
    [ { name: "Café · Desertų asorti" }, { salt_per_portion: 0 }, { protein_per_100g: 1 } ].each do |fields|
      original = box.merge(fields)
      expect(described_class.fill(original)).to equal(original)
    end
  end
end
