# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::Subway do
  let(:client) { instance_double(Retail::Client) }
  let(:source) { described_class.new(client) }
  let(:sheet) do
    <<~TEXT
      Subway Nutrition Information   March 2025
      Lithuania Value Per Serving Size Value Per 100 Gram
      Serving Size Energy Salt
      Sumuštiniai
      Kumpis 209 1135 271 4 2 42 4 8 15 2 100 544 130 2 1 20 2 4 7 1
      Kalakutiena 177 969 232 3 1 42 3 7 10 1 100 546 131 2 0 23 2 4 5 1
      Užkandžiai
      Waffle Fries (80g) 80 616 147 6.6 0.9 18 0.2 3.2 2.2 0.68 100 770 184 8.2 1.1 23 0.3 4 2.8 0.9
      Sausainiai
      Šokolado gabaliukai 45 897 216 10 5 28 1 17 2 0 100 1993 480 22 12 63 2 37 5 1
      Avietės ir sūrio pyragas 45 872 208 10 5 27 1 16 2 0 100 1937 463 21 12 61 2 36 6 1
      Veganiškas šokoladinis su šokolado 45 920 220 11 5.7 27 17 2.2 2 0.28 100 2022 483 25 13 59 37 4.9 4.4 0.63
      Sauce
      Cezario 14 226 54 5 1 1 0 1 0 0 100 1611 385 37 4 9 1 6 3 2
    TEXT
  end

  def extract(text, git: false, success: true)
    allow(File).to receive(:file?).and_call_original
    allow(File).to receive(:file?).with(Menus::SubwaySheet::GIT_READER).and_return(git)
    allow(Open3).to receive(:capture3).and_return([ text.b, "", instance_double(Process::Status, success?: success) ])
  end

  it "matches only current products and doubles standard sandwiches, never sides or cookies" do
    extract(sheet, git: true)
    cards = [ "Kalakutienos sumuštinis", "New", "Waffle Fries", "Sausainiai" ].map do |name|
      <<~HTML
        <div class="jet-smart-listing__post">
          <div class="jet-smart-listing__post-title"><a href="https://mysubway.lt/menu-item/#{name.parameterize}">#{name}</a></div>
          <img src="https://mysubway.lt/wp-content/a.png">
        </div>
      HTML
    end
    allow(client).to receive(:download).with(described_class::PDF).and_return("%PDF-stub")
    allow(client).to receive(:get).with(described_class::MENU).and_return(Nokogiri::HTML(cards.join + '<div class="jet-smart-listing__post"></div>'))
    rows = source.read
    expect(rows.size).to eq(7)
    expect(rows.first).to include(name: "Subway · Kalakutienos sumuštinis · 15 cm", calories_per_portion: 232,
      package_weight_grams: 177, protein_per_portion: 10, fat_per_portion: 3, carbohydrate_per_portion: 42, salt_per_portion: 1)
    expect(rows.second).to include(calories_per_portion: 464, salt_per_portion: 2, package_weight_grams: 354)
    expect(rows.third[:menu_note]).to include("March 2025")
    expect(rows.fourth).to include(calories_per_portion: 147, salt_per_portion: 0.68)
    expect(rows.last[:name]).to include("Veganiškas")
    expect(rows.pluck(:menu_url).uniq.size).to eq(7)
  end

  it "keeps a current unmatched card without a photo and rejects a different market or a shifted table" do
    extract(sheet)
    allow(client).to receive(:download).and_return("%PDF-stub")
    html = '<article class="jet-smart-listing__post"><div class="jet-smart-listing__post-title">
      <a href="https://mysubway.lt/menu-item/new">New</a></div></article>'
    allow(client).to receive(:get).and_return(Nokogiri::HTML(html))
    expect(source.read.first[:image_url]).to be_nil
    expect { Menus::SubwaySheet.new(sheet.sub("Lithuania", "Latvia")) }.to raise_error(/Unexpected/)
    broken = sheet.sub("271", "2710").sub("100 546", "10 546")
    expect { Menus::SubwaySheet.new(broken) }.to raise_error(/Missing Subway sandwich/)
  end

  it "fails closed on an HTML response or unreadable PDF" do
    expect { Menus::SubwaySheet.read("<html>") }.to raise_error(/Missing Subway nutrition/)
    extract("", success: false)
    expect { Menus::SubwaySheet.read("%PDF-test") }.to raise_error(/Cannot read/)
  end
end
