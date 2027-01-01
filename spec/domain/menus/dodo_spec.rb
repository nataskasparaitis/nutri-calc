# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Dodo do
  it "keeps one listing per dish, checks the basis and never uses an aggregate pizza deal as a label" do
    client = instance_double(Retail::Client)
    pizza = <<~HTML
      <button data-testid="dish-row"><h3>Margherita</h3>
      <span>Populiaru</span><span>Maistinė vertė 100 g: energinė vertė 221,7 kcal, baltymai 9,1 g, riebalai 7 g, angliavandeniai 29,1 g</span>
      <img src="https://images.bolt.eu/store/pizza.jpg"></button>
    HTML
    bundle = pizza.sub("Margherita", "XL").sub("221,7", "1840")
    html = pizza * 2 + "<section><h2>Kombo</h2>#{bundle}</section>" +
      '<button data-testid="dish-row"><h3>Drink</h3></button>' +
      "<section><h2>Kitos prekės</h2>#{pizza.sub("Margherita", "Fork")}</section>"
    allow(client).to receive(:get).with(described_class::INDEX).and_return(Nokogiri::HTML(html))
    expect(described_class.new(client).read).to contain_exactly(
      include(name: /Margherita/, calories_per_100g: 221.7, protein_per_100g: 9.1, salt_per_100g: nil, image_url: /pizza.jpg/),
      include(name: /XL/, nutrition_source: include("configurable" => true)),
      include(name: /Drink/, menu_note: /No confirmed/))
  end
end
