# frozen_string_literal: true

require "rails_helper"

RSpec.describe Menus::ZenBowl do
  it "pairs each dish with its own image and preserves decimal commas and missing salt" do
    client = instance_double(Retail::Client)
    section = <<~HTML
      <div class="fluid-engine"><img src="https://images.squarespace-cdn.com/bowl.jpg">
      <div class="sqs-html-content"><h2>Žalias</h2>Maistinė vertė: 180 kcal 💪 Baltymai - 6 g 🥑 Riebalai - 1,5 g 🌾Angliavandeniai - 35 g</div></div>
    HTML
    other = section.sub("Žalias", "Soup").sub("180", "220").sub("https://", "http://")
    page = section * 2 + other + section.sub("180", "100 g 180") + '<div class="fluid-engine">Gallery</div>'
    allow(client).to receive(:get).with(described_class::INDEX).and_return(Nokogiri::HTML(page))
    source = described_class.new(client)
    expect(source.read).to contain_exactly(
      include(name: "ZenBowl · Žalias", calories_per_portion: 180, protein_per_portion: 6, fat_per_portion: 1.5,
        salt_per_portion: nil, image_url: /bowl.jpg/),
      include(name: /Soup/, calories_per_portion: 220, image_url: nil))
    expect(source.skipped.one?).to be(true)
  end
end
