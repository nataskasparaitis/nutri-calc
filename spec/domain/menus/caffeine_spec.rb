# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Caffeine do
  let(:client) { instance_double(Retail::Client) }
  let(:source) { described_class.new(client) }
  let(:url) { "https://caffeine.lt/maistas/pita/" }
  let(:values) do
    { "Energinė vertė" => "997 kJ / 238 kcal", "Riebalai" => "10,8 g", "Iš jų cukrus" => "5",
      "Angliavandeniai" => "22.7", "Baltymai" => "12.1", "Druska" => "1.3" }
  end

  def stub_menu(food, coffee)
    index = %(<div class="food_single"><img data-src="https://caffeine.lt/wp-content/uploads/a.jpg"><a href="#{url}"></a></div>)
    allow(client).to receive(:get).with(described_class::FOODS).and_return(Nokogiri::HTML(index * 2))
    allow(client).to receive(:get).with(described_class::COFFEE).and_return(Nokogiri::HTML(coffee))
    expect(client).to receive(:get).with(url).once.and_return(Nokogiri::HTML(food))
  end

  it "scales the whole food and keeps a drink's reference values separate from the cup" do
    food = "<h4>Pita</h4><h5>(100 g/ml)</h5><p>Porcijos dydis / portion size: 280 g</p>"
    drink = '<div class="coffee_modal" id="latte"><h5>Latte</h5><h5>(100 g)</h5>'
    values.each do |label, value|
      food += %(<div class="modal_food_row"><span>#{label}</span><span class="food_table_right">#{value}</span></div>)
      drink += %(<div class="food_values">#{label}: #{value}</div>)
    end
    stub_menu(food, drink + "</div>")
    expect(source.read).to contain_exactly(
      include(name: "Caffeine · Pita", calories_per_portion: 666.4, salt_per_portion: 3.64,
        image_url: "https://caffeine.lt/wp-content/uploads/a.jpg"),
      include(name: "Caffeine · Latte", menu_url: "#{described_class::COFFEE}#latte", calories_per_100g: 238, menu_note: /Weigh/))
  end

  it "keeps known nutrients when salt is blank and escapes Unicode photo paths" do
    food = '<h4>Bun</h4><h5>100 g</h5><p>Porcijos dydis: 50 g</p>
      <div class="modal_food_row"><span>Baltymai</span><span class="food_table_right">7 g.</span></div>'
    coffee = '<section class="coffee_modal" id="coffee"><h5>Coffee</h5><h5>100 g</h5>
      <img data-src="https://caffeine.lt/wp-content/uploads/ė.jpg"></section>'
    stub_menu(food, coffee)
    expect(source.read).to contain_exactly(
      include(protein_per_portion: 3.5, salt_per_portion: nil, menu_note: /incomplete/),
      include(image_url: "https://caffeine.lt/wp-content/uploads/%C4%97.jpg", menu_note: /omits/))
  end

  it "reads net quantities in separate paragraphs and warns about conflicting energy" do
    food = '<h4>Pita</h4><h5>100 g</h5><p>Grynas kiekis: 210g</p><p>Gamintojas</p>'
    values.merge("Energinė vertė" => "610 kJ / 238 kcal").each do |label, value|
      food += %(<div class="modal_food_row"><span>#{label}</span><span class="food_table_right">#{value}</span></div>)
    end
    stub_menu(food, "")
    expect(source.read.first).to include(package_weight_grams: 210, calories_per_portion: 499.8, menu_note: /Check this label/)
  end

  it "skips a reference label with no food name" do
    stub_menu('<h5>100 g</h5><div class="modal_food_row"><span>Baltymai</span><span class="food_table_right">7 g</span></div>', "")
    expect(source.read).to be_empty
  end

  it "keeps the cafe portion on the bilingual cheesecake label" do
    food = '<h4>Pyragas</h4><h5>100 g</h5><p>Porcijos dydis kavinėje / portion size in a cafe: 170 g.</p>'
    food += '<div class="modal_food_row"><span>Energinė vertė</span><span class="food_table_right">345 kcal</span></div>'
    stub_menu(food, "")
    expect(source.read.first).to include(package_weight_grams: 170, calories_per_portion: 586.5)
  end

  it "rejects conflicting quantities" do
    stub_menu("<h4>Bun</h4><h5>100 g</h5><p>Grynasis kiekis: 120g.</p><p>Grynas svoris: 80 g</p>", "")
    expect(source.read.first[:package_weight_grams]).to be_nil
  end

  it "reports missing labels and unexpected units" do
    stub_menu("<h4>Test</h4>", '<div class="coffee_modal" id="a"><h5>100 ml</h5></div>
      <div class="coffee_modal" id="b"><h5>100 g</h5></div>')
    expect(source.read.first[:menu_note]).to include("omits")
    expect(source.skipped.size).to eq(2)
  end
end
