# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Hesburger do
  let(:client) { instance_double(Retail::Client) }
  let(:source) { described_class.new(client) }
  let(:url) { "https://www.hesburger.lt/gaminiai/pieno-kokteiliai/vanilinis" }
  let(:table) do
    <<~HTML
      <table>
        <tr><th>Gaminiai</th><th>kcal</th><th>riebalai</th><th>angliavandenių</th><th>cukrus</th><th>baltymai</th><th>druska</th></tr>
        <tr><td><a href="#{url}">Vanilinis 0,4 l</a></td><td>1 020</td><td>4,2</td><td>12</td><td>8</td><td>2</td><td>0</td></tr>
      </table>
    HTML
  end

  it "deduplicates across categories and uses the order, ignoring sugar and combo images" do
    detail = '<div class="product-image"><img src="https://example.org/a.jpg"></div><span><b id="annostxt">porcija</b> 390 g</span>'
    allow(client).to receive(:get).with(described_class::TABLE).and_return(Nokogiri::HTML(table * 2))
    expect(client).to receive(:get).with(url).once.and_return(Nokogiri::HTML(detail))
    expect(source.allowed?(url)).to be(true)
    expect(source.allowed?("https://www.hesburger.lt.example.org/gaminiai/a/b")).to be(false)
    expect(source.read).to contain_exactly(include(name: "Hesburger · Pieno kokteilis · Vanilinis 0,4 l",
      calories_per_portion: 1020, fat_per_portion: 4.2, protein_per_portion: 2, carbohydrate_per_portion: 12, menu_note: /calorie figure/,
      salt_per_portion: 0, package_weight_grams: 390, package_volume_ml: 400, image_url: "https://example.org/a.jpg"))
  end

  it "keeps per-order values even if no weight or image is available" do
    allow(client).to receive(:get).with(described_class::TABLE).and_return(Nokogiri::HTML(table.sub(" 0,4 l", "")))
    allow(client).to receive(:get).with(url).and_return(Nokogiri::HTML(""))
    expect(source.read.first).to include(package_weight_grams: nil, package_volume_ml: nil, image_url: nil)
  end

  it "reports changed headers, truncated rows and nonnumeric values without guessing" do
    damaged = table.sub("druska", "?").sub("4,2", "<1").sub("<td>2</td><td>0</td>", "").sub("/pieno-kokteiliai/", "/a/")
    allow(client).to receive(:get).with(described_class::TABLE).and_return(Nokogiri::HTML(damaged))
    allow(client).to receive(:get).with(url.sub("/pieno-kokteiliai/", "/a/")).and_return(Nokogiri::HTML(""))
    expect(source.read).to be_empty
    expect(source.skipped.first[:reason]).to include("Incomplete")
  end
end
