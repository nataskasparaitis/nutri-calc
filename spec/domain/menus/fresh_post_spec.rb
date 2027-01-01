# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::FreshPost do
  let(:source) { described_class.new }
  let(:macros) { "riebalai ~4 g, angliavandeniai ~10 g, baltymai 6 g, druska 0,1 g" }

  def product(id, name, description, photo = nil)
    { "id" => id, "title" => name, "venue" => "city", "description" => description, "photo" => photo }
  end

  it "deduplicates branches and keeps exclusions, per-serving panels and missing labels distinct" do
    salad = product("a", "Salotos", "Maistinė vertė 100 g (be padažo): ~100 kcal, #{macros}", "salad.jpg")
    products = [ salad, salad, product("b", "Bowl", "🔥 500 kcal Baltymai 25 g"), product("c", "Hot meal", nil),
      product("d", "Šakutė", nil), product("e", "Soup", "100 g 100 kcal") ]
    expect(Open3).to receive(:capture3).with("node", described_class::SCRIPT).and_return([ products.to_json, "", double(success?: true) ])
    expect(source.read).to contain_exactly(
      include(name: /Salotos/, calories_per_100g: 100, fat_per_100g: 4, menu_note: /be padažo/, image_url: /salad.jpg/),
      include(name: /Bowl/, protein_per_portion: 25, nutrition_source: include("estimated" => true)),
      include(name: /Hot meal/, menu_note: /No single/),
      include(name: /Soup/, menu_note: /Weigh/))
  end

  it "keeps exclusions alongside consistency warnings and skips comparisons with missing data" do
    products = [ product("a", "Salotos", "100 g (be padažo) 500 kcal #{macros}"),
      product("b", "Bowl", "100 g 610 kcal riebalai 40 g angliavandeniai 52 g baltymai 12 g"),
      product("c", "Soup", "100 g 120 kcal riebalai 2 g") ]
    salad, bowl, soup = source.parse(products)
    expect(salad).to include(menu_note: /be padažo.*Check this label/, calories_per_100g: 500)
    expect(bowl[:menu_note]).to match(/more protein, carbs and fat/)
    expect(soup[:menu_note]).not_to include("Check this label")
  end

  it "refreshes an existing dish when a different location stocks it first" do
    salad = product("salad", "Salotos", "100 g 100 kcal")
    other = salad.merge("venue" => "other")
    allow(source).to receive(:read).and_return(source.parse([ salad, other ]), source.parse([ other, salad ]))
    importer = Menus::Import.new(source, apply: true)
    expect(importer.call[:counts]).to eq(created: 1)
    expect(importer.call[:counts]).to eq(unchanged: 1)
    expect(Item.find_by!(menu_url: "https://freshpost.lt/#product-salad").calories_per_100g).to eq(100)
  end

  it "only scales a volume when both units are explicit" do
    products = [ product("a", "Juice 0,25 l", "100 ml 418 kJ / 100 kcal #{macros}"),
      product("b", "Sauce", "100 ml 50 kcal"), product("c", "Soda 250ml", "100 ml 16 kcal"),
      product("d", "Drink 200 ml", "100 ml 80 kJ / 100 kcal #{macros}") ]
    expect(source.parse(products)).to contain_exactly(
      include(calories_per_portion: 250, salt_per_portion: 0.25),
      include(menu_note: /No confirmed volume/),
      include(calories_per_portion: 40, salt_per_portion: nil),
      include(calories_per_portion: nil, menu_note: /Check this label/))
  end

  it "fails before writing when the public menu reader fails" do
    allow(Open3).to receive(:capture3).and_return([ "", "", double(success?: false) ])
    expect { source.read }.to raise_error(/Fresh Post menu unavailable/)
  end
end
