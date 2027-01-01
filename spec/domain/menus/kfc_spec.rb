# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Kfc do
  let(:client) { instance_double(Retail::Client) }
  let(:source) { described_class.new(client) }
  let(:url) { "https://kfc.lt/produktai/test/" }

  def read(columns, basis: "100 g", notes: [], labels: true, description: "")
    index = '<a href="/produktai/test/"></a>' * 2
    allow(client).to receive(:get).with("https://kfc.lt/meniu/").and_return(Nokogiri::HTML(index))
    html = <<~HTML
      <h1 aria-label="Test"></h1><meta property="og:image" content="https://kfc.lt/test.jpg">
      <p class="pd4__sub">#{basis}</p>
      <p>#{description}</p>
      #{notes.map { |note| %(<input name="size" data-note="#{note}">) }.join}
      <table class="ntable"><thead><tr><th></th>#{columns.map { |c| "<th>#{c}</th>" }.join}</tr></thead>
      <tbody>#{labels ? described_class::LABELS.values.map { |label| "<tr><th>#{label}</th><td>12,5 g</td><td>80 g</td></tr>" }.join : ""}</tbody></table>
    HTML
    expect(client).to receive(:get).with(url).once.and_return(Nokogiri::HTML(html))
    source.read
  end

  it "uses the portion column directly" do
    expect(read([ "100 g", "Porcijoje (208 g)" ]).first).to include(package_weight_grams: 208, salt_per_portion: 80)
  end

  it "scales drink sizes separately and uses stable variant URLs" do
    rows = read([ "Fanta 250 ml", "Fanta 400 ml" ], basis: "100 ml")
    expect(rows.pluck(:calories_per_portion)).to eq([ 31.25, 320 ])
    expect(rows.pluck(:menu_url)).to eq([ "#{url}#fanta-250-ml", "#{url}#fanta-400-ml" ])
  end

  it "uses matched fries sizes and ignores truncated columns" do
    rows = read(%w[Small Large Jumbo], notes: [ "70g", "120gr", "170g" ])
    expect(rows.pluck(:package_weight_grams)).to eq([ 70, 120 ])
    expect(source.skipped.one?).to be(true)
  end

  it "does not assume 100 g is one burger or convert ml into grams" do
    rows = read([ "Burger", "Drink 200 ml" ])
    expect(rows.pluck(:calories_per_portion)).to eq([ nil, nil ])
  end

  it "keeps the name when the only column is a reference amount" do
    expect(read([ "100 g" ]).first).to include(name: "KFC · Test", calories_per_100g: 12.5, menu_note: /Weigh/)
  end

  it "uses a published strip weight for one piece" do
    expect(read([ "100 g" ], description: "23g per strip").first).to include(name: "KFC · Test · 1 vnt.", package_weight_grams: 23)
  end

  it "does not add ranges or component calories as a meal total" do
    row = read([ "Energinė vertė (kcal)" ], labels: false).first
    expect(row[:nutrition_source]).to include("configurable" => true)
    expect(row[:calories_per_portion]).to be_nil
  end

  it "fills a sealed drink only when there is no KFC label" do
    html = '<h1 aria-label="Coca-Cola PET"></h1><p>0,5 l</p>'
    allow(client).to receive(:get).and_return(Nokogiri::HTML('<a href="/produktai/test/"></a>'), Nokogiri::HTML(html))
    expect(source.read.first).to include(calories_per_portion: 210, package_volume_ml: 500,
      nutrition_source: include("label_url" => /coca-cola/))
  end

  it "retains unknown single items without turning them into meals" do
    expect(read([], labels: false).first[:menu_note]).to include("complete")
  end

  it "skips an unnamed combination" do
    html = '<table class="ntable"><thead><tr><th></th><th>Energinė vertė (kcal)</th></tr></thead></table>'
    allow(client).to receive(:get).and_return(Nokogiri::HTML('<a href="/produktai/test/"></a>'), Nokogiri::HTML(html))
    expect(source.read).to be_empty
  end

  it "reports a missing product page" do
    allow(client).to receive(:get).and_return(Nokogiri::HTML('<a href="/produktai/test/"></a>'), Nokogiri::HTML(""))
    expect(source.read).to be_empty
  end

  it "keeps variants without a basis unknown" do
    html = '<h1 aria-label="Food"></h1><table class="ntable"><thead><tr><th></th><th>Food</th></tr></thead></table>'
    allow(client).to receive(:get).and_return(Nokogiri::HTML('<a href="/produktai/test/"></a>'), Nokogiri::HTML(html))
    expect(source.read.first[:menu_note]).to include("order size")
  end
end
